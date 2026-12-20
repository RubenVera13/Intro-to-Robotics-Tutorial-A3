"""Stand-in for the Epson controller running the Task 3C tower program.

It listens like port #201 of the controller (HmiServer task in
task3-tower-build-disassembly/Tower/Main.prg) and reproduces the job logic:
recipe (SEQ), BUILD -> BUILT -> DISASM -> DONE, AUTO / MANUAL step mode,
cycle STOP, RESET (new job / acknowledge), CLEARCOUNT, and the
"Global Preserve" status memory, which is kept in mock_state.json so that
a power cut can be rehearsed:

    python tower_mock.py                         # 127.0.0.1:2001
    python tower_mock.py --power-cut-at 4        # process dies during part 4
    python tower_mock.py                         # restart: STATE=RECOVER

Stdlib only. Press Ctrl+C to quit.
"""

import argparse
import json
import os
import socket
import threading
import time

from tower_protocol import (N_BLOCKS, N_TOKENS, TRAY_SLOTS, build_panel, build_status,
                            check_seq)

HERE = os.path.dirname(os.path.abspath(__file__))
PRESERVED = ("seq", "phase", "layers", "tok_left", "blk_left", "tray_t", "tray_b",
             "busy", "step_phase", "step_layer", "cycles", "parts", "err")


class Cell:
    def __init__(self, state_file, part_time, power_cut_at):
        self.state_file = state_file
        self.part_time = part_time
        self.power_cut_at = power_cut_at
        self.lock = threading.Lock()
        self.state = "IDLE"
        self.auto = True
        self.req_start = self.req_stop = self.req_reset = False
        self.steps_this_boot = 0
        # preserved status (Global Preserve in Main.prg)
        self.seq = "BTBTBT"
        self.cycles = self.parts = 0
        self.reset_job()
        self.load()

    # ---- preserved memory
    def reset_job(self):
        self.phase = "EMPTY"
        self.layers = 0
        self.tok_left, self.blk_left = N_TOKENS, N_BLOCKS
        self.tray_t = [0] * TRAY_SLOTS
        self.tray_b = [0] * TRAY_SLOTS
        self.busy = 0
        self.step_phase = ""
        self.step_layer = 0
        self.err = 0

    def load(self):
        try:
            with open(self.state_file, encoding="utf-8") as fh:
                data = json.load(fh)
            for key in PRESERVED:
                if key in data:
                    setattr(self, key, data[key])
            print("[mem] preserved status restored from", self.state_file)
        except (OSError, ValueError):
            print("[mem] first start: preserved status initialised")
            self.save()

    def save(self):
        with open(self.state_file, "w", encoding="utf-8") as fh:
            json.dump({k: getattr(self, k) for k in PRESERVED}, fh)

    # ---- commands (network thread)
    def command(self, cmd):
        cmd = cmd.strip().upper()
        with self.lock:
            if cmd == "START":
                self.req_start = True
                return "OK START"
            if cmd == "STOP":
                self.req_stop = True
                return "OK STOP"
            if cmd == "RESET":
                if self.state in ("IDLE", "FAULT", "RECOVER"):
                    self.req_reset = True
                    return "OK RESET"
                return "ERR BUSY"
            if cmd in ("AUTO", "MANUAL"):
                self.auto = cmd == "AUTO"
                return "OK " + cmd
            if cmd == "CLEARCOUNT":
                if self.state != "IDLE":
                    return "ERR BUSY"
                self.cycles = self.parts = 0
                self.save()
                return "OK CLEARCOUNT"
            if cmd.startswith("SEQ "):
                seq = cmd[4:].strip()
                if self.state != "IDLE" or self.phase != "EMPTY":
                    return "ERR BUSY"
                bad = check_seq(seq, self.tok_left, self.blk_left,
                                self.tray_t.count(0), self.tray_b.count(0))
                if bad:
                    return bad
                self.seq = seq
                self.save()
                return "OK SEQ " + seq
            if cmd == "STATUS":
                return self.status()
            if cmd == "PANEL":
                return self.panel()
            if cmd == "":
                return None
            return "ERR UNKNOWN_COMMAND"

    def status(self):
        return build_status(
            self.state, "AUTO" if self.auto else "MANUAL", self.phase, self.layers,
            self.seq, self.tok_left, self.blk_left,
            "".join("X" if s else "-" for s in self.tray_t),
            "".join("X" if s else "-" for s in self.tray_b),
            self.cycles, self.parts, int(self.req_stop),
            int(self.state in ("FAULT", "RECOVER")), self.busy, self.err)

    def panel(self):
        return build_panel(
            self.state, self.auto, self.phase, self.layers, self.seq,
            self.tok_left, self.blk_left, self.tray_t, self.tray_b,
            self.cycles, self.parts, int(self.req_stop),
            int(self.state in ("FAULT", "RECOVER")), self.busy, self.step_layer, self.err)

    # ---- program logic (main task)
    def wait_for(self, *names):
        while True:
            with self.lock:
                for n in names:
                    if getattr(self, n):
                        return n
            time.sleep(0.02)

    def run(self):
        if self.busy:
            self.state = "RECOVER"
            kind = "BLOCK" if self.seq[self.step_layer] == "B" else "TOKEN"
            print("[cell] RECOVER: interrupted while %s layer %d (%s)" % (
                "building" if self.step_phase == "BUILD" else "removing",
                self.step_layer, kind))
            self.wait_for("req_reset")
            with self.lock:
                self.req_reset = False
                self.busy = 0
                self.save()
            print("[cell] recovery confirmed")
        while True:
            self.state = "IDLE"
            hit = self.wait_for("req_start", "req_reset")
            with self.lock:
                if hit == "req_reset":
                    self.req_reset = False
                    self.reset_job()
                    self.save()
                    print("[cell] new job")
                    continue
                self.req_start = False
            try:
                self.run_job()
            except RuntimeError as exc:
                with self.lock:
                    self.err = int(str(exc))
                    self.state = "FAULT"
                    self.save()
                print("[cell] FAULT", self.err)
                self.wait_for("req_reset")
                with self.lock:
                    self.req_reset = False
                    self.busy = 0
                    self.save()
                print("[cell] fault acknowledged")

    def step_permit(self, first):
        with self.lock:
            if self.req_stop:
                return False
        if not self.auto and not first:
            self.state = "STEP"
            hit = self.wait_for("req_start", "req_stop")
            with self.lock:
                if hit == "req_stop":
                    return False
                self.req_start = False
            self.state = "RUN"
        return True

    def run_job(self):
        with self.lock:
            self.req_stop = self.req_start = False
            if self.phase == "DONE":
                print("[cell] job already done - RESET first")
                return
            if self.phase == "EMPTY":
                bad = check_seq(self.seq, self.tok_left, self.blk_left,
                                self.tray_t.count(0), self.tray_b.count(0))
                if bad:
                    raise RuntimeError("8006")
                self.layers = 0
                self.phase = "BUILD"
                self.save()
            self.state = "RUN"
        first = True
        while True:
            if self.phase == "DONE":
                break
            if self.phase == "BUILT":
                if not first and self.auto:
                    time.sleep(1.0)          # SHOW_TIME
                self.phase = "DISASM"
                self.save()
            if not self.step_permit(first):
                print("[cell] stopped, job status kept")
                break
            first = False
            self.step()
        with self.lock:
            self.req_stop = False
            self.state = "IDLE"

    def step(self):
        build = self.phase == "BUILD"
        layer = self.layers if build else self.layers - 1
        kind = self.seq[layer]
        self.busy, self.step_phase, self.step_layer = 1, self.phase, layer
        self.save()
        if not build:
            column = self.tray_t if kind == "T" else self.tray_b
            if 0 not in column:
                raise RuntimeError("8002")
        self.steps_this_boot += 1
        time.sleep(self.part_time / 2)
        if self.steps_this_boot == self.power_cut_at:
            print("[cell] *** simulated power cut during part %d ***" % self.power_cut_at)
            os._exit(1)
        time.sleep(self.part_time / 2)
        with self.lock:
            if build:
                if kind == "T":
                    self.tok_left -= 1
                else:
                    self.blk_left -= 1
                self.layers += 1
                if self.layers >= len(self.seq):
                    self.phase = "BUILT"
            else:
                column[column.index(0)] = 1
                self.layers -= 1
                if self.layers == 0:
                    self.phase = "DONE"
                    self.cycles += 1
            self.parts += 1
            self.busy = 0
            self.save()
        print("[cell] %s layer %d (%s) done" % ("built" if build else "removed", layer, kind))


def serve(cell, host, port):
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port))
    srv.listen(1)
    print("[net] tower mock listening on %s:%d" % (host, port))
    while True:
        conn, addr = srv.accept()
        print("[net] PC connected from", addr)
        with conn, conn.makefile("rwb") as f:
            for raw in f:
                reply = cell.command(raw.decode("ascii", "replace"))
                if reply is not None:
                    f.write((reply + "\r\n").encode("ascii"))
                    f.flush()
        print("[net] PC disconnected")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2001)
    ap.add_argument("--part-time", type=float, default=1.5, help="seconds per part")
    ap.add_argument("--power-cut-at", type=int, default=0,
                    help="kill the process in the middle of this part (1 = first)")
    ap.add_argument("--state", default=os.path.join(HERE, "mock_state.json"),
                    help="file that plays the role of the preserved memory")
    ap.add_argument("--fresh", action="store_true", help="delete the preserved status first")
    args = ap.parse_args()
    if args.fresh and os.path.exists(args.state):
        os.remove(args.state)
    cell = Cell(args.state, args.part_time, args.power_cut_at)
    threading.Thread(target=cell.run, daemon=True).start()
    try:
        serve(cell, args.host, args.port)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
