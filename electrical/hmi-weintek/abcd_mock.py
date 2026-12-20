"""Stand-in for the RC180 running task3-tower-build-disassembly/TowerABCD/Main.prg.

Listens like controller port #201 (task HmiServer) and reproduces the
job logic function by function: TOWERS / SEQ recipes for corners A-D,
BUILD (A -> D) -> BUILT (stop, or AUTODIS) -> DISASM (D -> A, top first)
-> DONE (tray) or EMPTY (--to-infeed), AUTO / MANUAL, STOP, RESET,
CLEARCOUNT, DISASM, AUTODIS, STATUS and the 65-character PANEL line (v2).
The "Global Preserve" status is kept in a JSON file so that a power cut
can be rehearsed:

    python abcd_mock.py --fresh                  # 127.0.0.1:2001
    python abcd_mock.py --power-cut-at 4         # process dies during part 4
    python abcd_mock.py                          # restart: STATE=RECOVER

Stdlib only. Ctrl+C quits.
"""
import argparse
import json
import os
import socket
import threading
import time

N_TOKENS = N_BLOCKS = 10
TRAY_SLOTS = 3
N_CORNERS = 4
MAX_LAYERS = 5
MAX_PARTS = 20
DEFAULT = ["TBTBT", "BTBTB", "TBTBT", "BTBTB"]
STATES = ("IDLE", "RUN", "STEP", "FAULT", "RECOVER")
PHASES = ("EMPTY", "BUILD", "BUILT", "DISASM", "DONE")
PANEL_LEN = 65
HERE = os.path.dirname(os.path.abspath(__file__))
PRESERVED = ("towers", "phase", "clay", "tok_left", "blk_left", "tray_t", "tray_b",
             "busy", "step_phase", "step_corner", "step_layer", "autodis",
             "cycles", "parts", "err")


def split_towers(s):
    """SplitTowers + CleanField. Returns (number of fields, 4 cleaned fields)."""
    raw = s.split(",")
    f = [x.strip().upper() for x in raw[:N_CORNERS]] + [""] * (N_CORNERS - len(raw))
    f = ["" if x == "-" else x for x in f]
    return len(raw), f[:N_CORNERS]


def check_fields(f, tok_left, blk_left, tok_free=None, blk_free=None):
    """CheckFields: 0 valid, 1 length, 2 character, 3 tokens, 4 blocks."""
    if any(len(x) > MAX_LAYERS for x in f):
        return 1
    if any(ch not in "BT" for x in f for ch in x):
        return 2
    n = sum(len(x) for x in f)
    if not 1 <= n <= MAX_PARTS:
        return 1
    nt = sum(x.count("T") for x in f)
    nb = sum(x.count("B") for x in f)
    if nt > tok_left or (tok_free is not None and nt > tok_free):
        return 3
    if nb > blk_left or (blk_free is not None and nb > blk_free):
        return 4
    return 0


SEQ_ERR = {1: "ERR SEQ_LENGTH", 2: "ERR SEQ_CHAR", 3: "ERR SEQ_TOKENS", 4: "ERR SEQ_BLOCKS"}


def num(v, w):
    return str(max(0, min(int(v), 10 ** w - 1))).zfill(w)


class Fault(Exception):
    pass


class Cell:
    def __init__(self, state_file, part_time, power_cut_at, to_infeed, show_time=0.5):
        self.state_file = state_file
        self.part_time = part_time
        self.power_cut_at = power_cut_at
        self.to_infeed = to_infeed
        self.show_time = show_time
        self.lock = threading.RLock()
        self.state = "IDLE"
        self.auto = True
        self.req_start = self.req_stop = self.req_reset = False
        self.steps_this_boot = 0
        self.log = []
        # preserved (FactoryInit)
        self.towers = list(DEFAULT)
        self.autodis = 0
        self.cycles = self.parts = 0
        self.reset_job()
        self.load()

    # ---- preserved memory
    def reset_job(self):
        self.phase = "EMPTY"
        self.clay = [0] * N_CORNERS
        self.tok_left, self.blk_left = N_TOKENS, N_BLOCKS
        self.tray_t = [0] * TRAY_SLOTS
        self.tray_b = [0] * TRAY_SLOTS
        self.busy = 0
        self.step_phase = "BUILD"
        self.step_corner = self.step_layer = 0
        self.err = 0

    def load(self):
        if not self.state_file:
            return
        try:
            with open(self.state_file, encoding="utf-8") as fh:
                data = json.load(fh)
            for key in PRESERVED:
                if key in data:
                    setattr(self, key, data[key])
        except (OSError, ValueError):
            self.save()

    def save(self):
        if self.state_file:
            with open(self.state_file, "w", encoding="utf-8") as fh:
                json.dump({k: getattr(self, k) for k in PRESERVED}, fh)

    # ---- helpers
    @property
    def layers(self):
        return sum(self.clay)

    @property
    def seq_text(self):
        return "/".join(t or "-" for t in self.towers)

    def build_corner(self):
        for c in range(N_CORNERS):
            if self.clay[c] < len(self.towers[c]):
                return c
        return -1

    def disasm_corner(self):
        for c in range(N_CORNERS - 1, -1, -1):
            if self.clay[c] > 0:
                return c
        return -1

    def say(self, text):
        self.log.append(text)
        print("[cell]", text)

    # ---- commands (network thread) = HmiCommand
    def command(self, cmd):
        c = cmd.strip().upper()
        with self.lock:
            if c == "START":
                self.req_start = True
                return "OK START"
            if c == "STOP":
                self.req_stop = True
                return "OK STOP"
            if c == "RESET":
                if self.state in ("IDLE", "FAULT", "RECOVER"):
                    self.req_reset = True
                    return "OK RESET"
                return "ERR BUSY"
            if c in ("AUTO", "MANUAL"):
                self.auto = c == "AUTO"
                return "OK " + c
            if c == "CLEARCOUNT":
                if self.state != "IDLE":
                    return "ERR BUSY"
                self.cycles = self.parts = 0
                self.save()
                return "OK CLEARCOUNT"
            if c == "DISASM":
                if self.state == "IDLE" and self.phase == "BUILT":
                    self.req_start = True
                    return "OK DISASM"
                return "ERR NOT_BUILT"
            if c in ("AUTODIS 1", "AUTODIS ON"):
                self.autodis = 1
                self.save()
                return "OK AUTODIS 1"
            if c in ("AUTODIS 0", "AUTODIS OFF"):
                self.autodis = 0
                self.save()
                return "OK AUTODIS 0"
            if c.startswith("TOWERS "):
                return self.set_towers(c[7:], True)
            if c.startswith("SEQ "):
                return self.set_towers(c[4:].strip() + ",,,", False)
            if c == "STATUS":
                return self.status()
            if c == "PANEL":
                return self.panel()
            if c == "":
                return None
            return "ERR UNKNOWN_COMMAND"

    def set_towers(self, s, is_towers):
        if self.state != "IDLE" or self.phase != "EMPTY":
            return "ERR BUSY"
        n, f = split_towers(s)
        if n != N_CORNERS:
            return "ERR TOWERS_FORMAT"
        if self.to_infeed:
            chk = check_fields(f, self.tok_left, self.blk_left)
        else:
            chk = check_fields(f, self.tok_left, self.blk_left,
                               self.tray_t.count(0), self.tray_b.count(0))
        if chk:
            return SEQ_ERR[chk]
        self.towers = f
        self.save()
        return ("OK TOWERS " if is_towers else "OK SEQ ") + self.seq_text

    def status(self):
        return ("STATUS STATE=%s MODE=%s PHASE=%s LAYERS=%d SEQ=%s CLAYERS=%s TOKLEFT=%d "
                "BLKLEFT=%d TRAYT=%s TRAYB=%s CYCLES=%d PARTS=%d STOPREQ=%d FAULT=%d BUSY=%d "
                "STEP=%s%d AUTODIS=%d ERR=%d AIR=NA") % (
            self.state, "AUTO" if self.auto else "MANUAL", self.phase, self.layers,
            self.seq_text, "".join(map(str, self.clay)), self.tok_left, self.blk_left,
            "".join("X" if s else "-" for s in self.tray_t),
            "".join("X" if s else "-" for s in self.tray_b), self.cycles, self.parts,
            int(self.req_stop), int(self.state in ("FAULT", "RECOVER")), self.busy,
            "ABCD"[self.step_corner], self.step_layer, self.autodis, self.err)

    def panel(self):
        """HmiPanel."""
        s = "P" + num(STATES.index(self.state), 1) + num(int(self.auto), 1)
        s += num(PHASES.index(self.phase), 1) + num(self.layers, 2)
        s += num(sum(len(t) for t in self.towers), 2)
        for t in self.towers:
            codes = [2 if ch == "B" else 1 for ch in t] + [0] * (MAX_LAYERS - len(t))
            s += "".join(num(x, 1) for x in codes)
        s += "".join(num(x, 1) for x in self.clay)
        s += num(self.tok_left, 2) + num(self.blk_left, 2)
        s += "".join(num(x, 1) for x in self.tray_t) + "".join(num(x, 1) for x in self.tray_b)
        s += num(self.cycles, 5) + num(self.parts, 5)
        s += num(int(self.req_stop), 1) + num(int(self.state in ("FAULT", "RECOVER")), 1)
        s += num(self.busy, 1) + num(self.step_corner, 1) + num(self.step_layer, 1)
        s += num(self.err, 5) + "2" + num(self.autodis, 1) + num(int(self.to_infeed), 1)
        assert len(s) == PANEL_LEN, (len(s), s)
        return s

    # ---- program logic (main task)
    def wait_for(self, *names):
        while True:
            with self.lock:
                for n in names:
                    if getattr(self, n):
                        return n
            time.sleep(0.01)

    def run(self):
        if self.busy:
            self.state = "RECOVER"
            self.say("RECOVER: interrupted while %s corner %s layer %d" % (
                "building" if self.step_phase == "BUILD" else "removing",
                "ABCD"[self.step_corner], self.step_layer))
            self.wait_for("req_reset")
            with self.lock:
                self.req_reset = False
                self.busy = 0
                self.save()
        while True:
            self.state = "IDLE"
            hit = self.wait_for("req_start", "req_reset")
            with self.lock:
                if hit == "req_reset":
                    self.req_reset = False
                    self.reset_job()
                    self.save()
                    self.say("new job")
                    continue
                self.req_start = False
            try:
                self.run_job()
            except Fault as exc:
                with self.lock:
                    self.err = int(str(exc))
                    self.state = "FAULT"
                    self.save()
                self.say("FAULT %d" % self.err)
                self.wait_for("req_reset")
                with self.lock:
                    self.req_reset = False
                    self.busy = 0
                    self.state = "IDLE"
                    self.save()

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

    def self_check(self):
        bad = any(not 0 <= self.clay[c] <= len(self.towers[c]) for c in range(N_CORNERS))
        if self.phase != "EMPTY" and not bad:
            nt = sum(self.towers[c][:self.clay[c]].count("T") for c in range(N_CORNERS))
            nb = sum(self.towers[c][:self.clay[c]].count("B") for c in range(N_CORNERS))
            bad = (N_TOKENS - self.tok_left != nt + sum(self.tray_t)
                   or N_BLOCKS - self.blk_left != nb + sum(self.tray_b))
        if bad:
            raise Fault("8008")

    def run_job(self):
        """RunJob."""
        with self.lock:
            self.req_stop = self.req_start = False
            if self.phase == "DONE":
                return
            self.self_check()
            if self.phase == "EMPTY":
                free = ((None, None) if self.to_infeed
                        else (self.tray_t.count(0), self.tray_b.count(0)))
                if check_fields(self.towers, self.tok_left, self.blk_left, *free):
                    raise Fault("8006")
                self.phase = "BUILD"
                self.save()
            self.state = "RUN"
        first = True
        done = False
        while True:
            if self.phase in ("DONE", "EMPTY"):
                done = True
                break
            if self.phase == "BUILT":
                if not first:
                    if not self.autodis:
                        self.say("towers complete")
                        break
                    if self.auto:
                        time.sleep(self.show_time)
                self.phase = "DISASM"
                self.save()
            if not self.step_permit(first):
                self.say("stopped, job status kept")
                break
            first = False
            if self.phase == "BUILD":
                self.build_step()
            else:
                self.disassemble_step()
        with self.lock:
            self.state = "IDLE"
        if done:
            self.say("report: cycles %d parts %d" % (self.cycles, self.parts))

    def transfer(self):
        self.steps_this_boot += 1
        time.sleep(self.part_time / 2)
        if self.steps_this_boot == self.power_cut_at:
            print("[cell] *** simulated power cut during part %d ***" % self.power_cut_at)
            os._exit(1)
        time.sleep(self.part_time / 2)

    def build_step(self):
        c = self.build_corner()
        if c < 0:
            self.phase = "BUILT"
            return
        layer = self.clay[c]
        kind = self.towers[c][layer]
        if (kind == "B" and self.blk_left <= 0) or (kind == "T" and self.tok_left <= 0):
            raise Fault("8005")
        with self.lock:
            self.step_phase, self.step_corner, self.step_layer, self.busy = "BUILD", c, layer, 1
            self.save()
        self.transfer()
        with self.lock:
            if kind == "B":
                self.blk_left -= 1
            else:
                self.tok_left -= 1
            self.clay[c] = layer + 1
            self.parts += 1
            self.busy = 0
            if self.build_corner() < 0:
                self.phase = "BUILT"
            self.save()
        self.say("built %s%d %s" % ("ABCD"[c], layer, kind))

    def disassemble_step(self):
        c = self.disasm_corner()
        if c < 0:
            self.finish_job()
            return
        layer = self.clay[c] - 1
        kind = self.towers[c][layer]
        column = self.tray_b if kind == "B" else self.tray_t
        if not self.to_infeed and 0 not in column:
            raise Fault("8002")
        with self.lock:
            self.step_phase, self.step_corner, self.step_layer, self.busy = "DISASM", c, layer, 1
            self.save()
        self.transfer()
        with self.lock:
            if self.to_infeed:
                if kind == "B":
                    self.blk_left += 1
                else:
                    self.tok_left += 1
            else:
                column[column.index(0)] = 1
            self.clay[c] = layer
            self.parts += 1
            self.busy = 0
            if self.layers <= 0:
                self.finish_job()
            self.save()
        self.say("removed %s%d %s" % ("ABCD"[c], layer, kind))

    def finish_job(self):
        self.cycles += 1
        self.phase = "EMPTY" if self.to_infeed else "DONE"


def serve(cell, host, port, ready=None):
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port))
    srv.listen(1)
    if ready:
        ready.set()
    print("[net] TowerABCD mock listening on %s:%d" % (host, port))
    while True:
        conn, addr = srv.accept()
        print("[net] panel connected from", addr)
        with conn, conn.makefile("rwb") as f:
            for raw in f:
                reply = cell.command(raw.decode("ascii", "replace"))
                if reply is not None:
                    f.write((reply + "\r\n").encode("ascii"))
                    f.flush()
        print("[net] panel disconnected")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2001)
    ap.add_argument("--part-time", type=float, default=1.0, help="seconds per part")
    ap.add_argument("--power-cut-at", type=int, default=0,
                    help="kill the process in the middle of this part (1 = first)")
    ap.add_argument("--to-tray", action="store_true",
                    help="disassemble into the tray (#define DISASM_TO_INFEED off); default: to the infeeds")
    ap.add_argument("--state", default=os.path.join(HERE, "abcd_mock_state.json"))
    ap.add_argument("--fresh", action="store_true", help="delete the preserved status first")
    args = ap.parse_args()
    if args.fresh and os.path.exists(args.state):
        os.remove(args.state)
    cell = Cell(args.state, args.part_time, args.power_cut_at, not args.to_tray)
    threading.Thread(target=cell.run, daemon=True).start()
    try:
        serve(cell, args.host, args.port)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
