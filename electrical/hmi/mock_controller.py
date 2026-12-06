"""Stand-in for the Epson controller, for testing the HMI without the robot.

It listens like port #201 of the controller (HmiServer task in
task3b-sorting-by-type/Sorting/Main.prg) and reproduces the cell logic:
IDLE -> START -> one cycle over the feeder levels (top first) -> IDLE,
MANUAL step mode, cycle STOP, RESET (clear tray / acknowledge fault),
tray status kept between cycles, full-column error 8002.

    python mock_controller.py                    # 127.0.0.1:2001, feeder BTTBTB
    python mock_controller.py --feeder BTB-TT --fault-level 2
    (the HMI can change the loading order with SEQ, like the real program)
    python mock_controller.py --selector         # AUTO/MANUAL locked (I/O box)

Stdlib only. Press Ctrl+C to quit.
"""

import argparse
import socket
import threading
import time

from hmi_protocol import N_LEVELS, build_status

TRAY_SLOTS = 3


class Cell:
    def __init__(self, feeder, part_time, fault_level, selector):
        self.feeder = feeder.upper()          # bottom part first, like PART_SEQ
        self.part_time = part_time
        self.fault_level = fault_level
        self.selector = selector
        self.lock = threading.Lock()
        self.state = "IDLE"
        self.auto = True
        self.req_start = self.req_stop = self.req_reset = False
        self.level = -1
        self.tokens = self.blocks = self.empty = 0
        self.tray = {"T": [0] * TRAY_SLOTS, "B": [0] * TRAY_SLOTS}
        self.err = 0
        self.vac = 0

    # ---- commands (called from the network thread)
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
                if self.state in ("IDLE", "FAULT"):
                    self.req_reset = True
                    return "OK RESET"
                return "ERR BUSY"
            if cmd in ("AUTO", "MANUAL"):
                if self.selector:
                    return "ERR MODE_LOCKED_BY_SELECTOR"
                self.auto = cmd == "AUTO"
                return "OK " + cmd
            if cmd.startswith("SEQ "):
                seq = cmd[4:].strip()
                if self.state != "IDLE":
                    return "ERR BUSY"
                if len(seq) != N_LEVELS:
                    return "ERR SEQ_LENGTH"
                if any(c not in "BT-" for c in seq):
                    return "ERR SEQ_CHAR"
                self.feeder = seq
                return "OK SEQ " + seq
            if cmd == "STATUS":
                return self.status()
            if cmd == "":
                return None
            return "ERR UNKNOWN_COMMAND"

    def status(self):
        tray_t = "".join("X" if s else "-" for s in self.tray["T"])
        tray_b = "".join("X" if s else "-" for s in self.tray["B"])
        return build_status(self.state, "AUTO" if self.auto else "MANUAL",
                            int(self.req_stop), int(self.state == "FAULT"),
                            self.level, self.tokens, self.blocks, self.empty,
                            tray_t, tray_b, self.err, self.vac, seq=self.feeder)

    # ---- program logic (main task)
    def wait_for(self, *names):
        while True:
            with self.lock:
                for n in names:
                    if getattr(self, n):
                        return n
            time.sleep(0.02)

    def run(self):
        while True:
            self.state = "IDLE"
            hit = self.wait_for("req_start", "req_reset")
            with self.lock:
                if hit == "req_reset":
                    self.req_reset = False
                    self.tray = {"T": [0] * TRAY_SLOTS, "B": [0] * TRAY_SLOTS}
                    self.err = 0
                    print("[cell] tray status reset")
                    continue
                self.req_start = False
            try:
                self.cycle()
            except RuntimeError as exc:
                with self.lock:
                    self.err = int(str(exc))
                    self.state = "FAULT"
                print("[cell] FAULT", self.err)
                self.wait_for("req_reset")
                with self.lock:
                    self.req_reset = False
                    self.state = "IDLE"
                print("[cell] fault acknowledged")
            self.level = -1

    def cycle(self):
        with self.lock:
            self.req_stop = self.req_start = False
            self.tokens = self.blocks = self.empty = 0
            self.state = "RUN"
        print("[cell] cycle start")
        n = len(self.feeder)
        for level in range(n - 1, -1, -1):
            with self.lock:
                self.level = level
                stop = self.req_stop
            if stop:
                print("[cell] stopped before level", level)
                break
            if not self.auto and level < n - 1:
                self.state = "STEP"
                hit = self.wait_for("req_start", "req_stop")
                with self.lock:
                    if hit == "req_stop":
                        print("[cell] stopped before level", level)
                        break
                    self.req_start = False
                    self.state = "RUN"
            if level == self.fault_level:
                time.sleep(self.part_time / 2)
                raise RuntimeError("8001")
            kind = self.feeder[level]
            if kind in "TB":
                column = self.tray[kind]
                if 0 not in column:
                    raise RuntimeError("8002")
                self.vac = 1
                time.sleep(self.part_time)
                self.vac = 0
                with self.lock:
                    column[column.index(0)] = 1
                    if kind == "T":
                        self.tokens += 1
                    else:
                        self.blocks += 1
            else:
                time.sleep(self.part_time / 2)
                with self.lock:
                    self.empty += 1
        with self.lock:
            self.state = "IDLE"
        print("[cell] cycle end")


def serve(cell, host, port):
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port))
    srv.listen(1)
    print("[net] mock controller listening on %s:%d" % (host, port))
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
    ap.add_argument("--feeder", default="BTTBTB",
                    help="loading order, bottom first: B block, T token, - empty")
    ap.add_argument("--part-time", type=float, default=1.5,
                    help="seconds per part")
    ap.add_argument("--fault-level", type=int, default=-1,
                    help="feeder level at which error 8001 is simulated")
    ap.add_argument("--selector", action="store_true",
                    help="AUTO/MANUAL is locked by the I/O box selector")
    args = ap.parse_args()
    cell = Cell(args.feeder, args.part_time, args.fault_level, args.selector)
    threading.Thread(target=cell.run, daemon=True).start()
    try:
        serve(cell, args.host, args.port)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
