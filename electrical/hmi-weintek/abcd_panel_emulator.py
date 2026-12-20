"""Python copy of tower_abcd_macro.txt, to test the ABCD panel without EBPro.

Same byte logic as the macro: one pending LB request per cycle, then
PANEL, decoded by character position into the same LW/LB addresses.

    python abcd_mock.py --fresh --part-time 0.2       # terminal 1
    python abcd_panel_emulator.py --demo               # terminal 2
    python abcd_panel_emulator.py --selftest           # scripted tests, own mock
"""
import argparse
import os
import socket
import sys
import tempfile
import threading
import time

CMDS = {0: "START", 1: "STOP", 2: "RESET", 3: "AUTO", 4: "MANUAL", 5: "CLEARCOUNT",
        7: "TOWERS BT,BT,BT,-", 8: "TOWERS BT,TB,B,T", 9: "TOWERS BTB,-,TBT,-",
        10: "TOWERS B,T,B,T", 12: "DISASM", 13: "AUTODIS 1", 14: "AUTODIS 0"}
ERR_INDEX = {0: 0, 8002: 1, 8003: 2, 8005: 3, 8006: 4, 8008: 5}
STATES = ("IDLE", "RUN", "STEP", "FAULT", "RECOVER")
PHASES = ("EMPTY", "BUILD", "BUILT", "DISASM", "DONE")


class Panel:
    def __init__(self, host, port):
        self.sock = socket.create_connection((host, port), timeout=1)
        self.LB = {i: False for i in list(range(100, 115)) + list(range(200, 205))}
        self.LW = {i: 0 for i in range(300, 700)}
        self.ascii = {200: "", 210: "", 213: "", 216: "", 219: ""}
        self.reply = ""

    def _inport2(self, wait=0.4):
        self.sock.settimeout(wait)
        try:
            return self.sock.recv(96)
        except socket.timeout:
            return b""

    def _transact(self, line):
        self.sock.sendall(line.encode("ascii") + b"\r\n")
        rx = b""
        for _ in range(2):
            got = self._inport2()
            if not got:
                break
            rx += got
            if b"\n" in rx:
                break
        return rx[:96]

    @staticmethod
    def _field(text):
        out = ""
        for ch in text[:6]:
            if ch in ("\0", " "):
                break
            out += ch
        return out

    def cycle(self):
        for i in range(15):
            if self.LB[100 + i]:
                self.LB[100 + i] = False
                if i == 6:
                    cmd = "SEQ " + self._field(self.ascii[200])
                elif i == 11:
                    cmd = "TOWERS " + ",".join(self._field(self.ascii[a]) or "-"
                                               for a in (210, 213, 216, 219))
                else:
                    cmd = CMDS[i]
                rx = self._transact(cmd)
                nlf = rx.find(b"\n")
                self.reply = "NO REPLY" if nlf < 0 else rx[:nlf].split(b"\r")[0][:40].decode()
                break
        rx = self._transact("PANEL")
        nlf = rx.find(b"\n")
        ok = (nlf == 68 and rx[0] == 80 and rx[67] == 13
              and all(48 <= c <= 57 for c in rx[1:67]))
        if not ok:
            self.LW[360] += 1
            if self.LW[360] >= 3:
                self.LB[200] = self.LB[201] = self.LB[202] = False
            return
        self.LW[360] = 0
        d = [80] + [c - 48 for c in rx[1:67]]
        for i, v in enumerate(d):
            self.LW[600 + i] = v
        for i in range(5):
            self.LW[301 + i] = d[1 + i]
        for i in range(6):
            self.LW[316 + i] = d[38 + i]
        for i in range(3):
            self.LW[332 + i] = d[54 + i]
        self.LW[341] = d[64]
        self.LW[350] = d[34] * 10 + d[35]
        self.LW[351] = d[36] * 10 + d[37]
        self.LW[352] = int("".join(map(str, d[44:49])))
        self.LW[354] = int("".join(map(str, d[49:54])))
        err = int("".join(map(str, d[59:64])))
        self.LW[356] = err
        self.LW[357] = ERR_INDEX.get(err, 6)
        cl = d[30:34]
        for c in range(4):
            self.LW[380 + c] = cl[c]
        busy, sc, sl = d[56], d[57], d[58]
        tw = []
        for c in range(4):
            for j in range(6):
                code = d[6 + c * 6 + j]
                v = 0 if code == 0 else (code + 2 if j < cl[c] else code)
                if busy == 1 and c == sc and j == sl and code != 0:
                    v = 5
                tw.append(v)
        for m, v in enumerate(tw):
            self.LW[500 + m] = v
        act = sc if busy == 1 else max([c for c in range(4) if cl[c] > 0] or [0])
        for j in range(6):
            self.LW[370 + j] = tw[act * 6 + j]
        self.LW[376] = act
        self.LB[200] = True
        self.LB[201] = d[1] == 0 and d[3] == 0
        self.LB[202] = d[1] == 0 and d[3] == 2
        self.LB[203] = d[65] == 1
        self.LB[204] = d[66] == 1

    def press(self, bit):
        self.LB[bit] = True
        self.cycle()
        return self.reply

    def towers(self):
        sym = " .tbTB*"
        cols = []
        for c in range(4):
            cols.append("ABCD"[c] + ":" + "".join(sym[self.LW[500 + c * 6 + j] + 1]
                                                  for j in range(6)).rstrip())
        return " ".join("%-8s" % x for x in cols)

    def show(self):
        return "%-7s %-6s %-6s %s tray=%s tok=%d blk=%d cyc=%d parts=%d err=%d LB201=%d LB202=%d reply=%r" % (
            STATES[self.LW[301]], "AUTO" if self.LW[302] else "MANUAL", PHASES[self.LW[303]],
            self.towers(), "".join(str(self.LW[316 + i]) for i in range(6)),
            self.LW[350], self.LW[351], self.LW[352], self.LW[354], self.LW[356],
            self.LB[201], self.LB[202], self.reply)

    def run_until(self, phase, state="IDLE", timeout=30, verbose=True):
        t0 = time.time()
        while time.time() - t0 < timeout:
            time.sleep(0.1)
            self.cycle()
            if verbose:
                print(self.show())
            if PHASES[self.LW[303]] == phase and STATES[self.LW[301]] == state:
                return True
        return False


def selftest():
    import abcd_mock
    fails = []

    def check(cond, what):
        print(("PASS " if cond else "FAIL ") + what)
        if not cond:
            fails.append(what)

    def start_mock(port, to_infeed=False):
        state = tempfile.mktemp(suffix=".json")
        cell = abcd_mock.Cell(state, 0.05, 0, to_infeed, show_time=0.1)
        ready = threading.Event()
        threading.Thread(target=cell.run, daemon=True).start()
        threading.Thread(target=abcd_mock.serve, args=(cell, "127.0.0.1", port, ready),
                         daemon=True).start()
        ready.wait(2)
        return cell, Panel("127.0.0.1", port)

    # 1. custom towers from screen 2, build, stop at BUILT, disassemble
    cell, p = start_mock(2101)
    p.cycle()
    check(p.LB[200] and p.LB[201], "comm OK, towers editable when IDLE+EMPTY")
    p.ascii.update({210: "BT", 213: "T\0\0\0\0\0", 216: "", 219: "BB"})
    check(p.press(111) == "OK TOWERS BT/T/-/BB", "TOWERS from the four inputs")
    check(p.LW[305] == 5, "LW-305 = 5 parts in the recipes")
    check([p.LW[500 + i] for i in range(6)] == [2, 1, 0, 0, 0, 0], "corner A lamps planned")
    check(p.press(112) == "ERR NOT_BUILT", "DISASM refused before the build")
    p.press(100)
    check(p.run_until("BUILT", verbose=False), "build stops at BUILT (AUTODIS off)")
    check(p.LB[202] and not p.LB[201], "LB-202 on, LB-201 off at BUILT")
    check([p.LW[380 + c] for c in range(4)] == [2, 1, 0, 2], "layers per corner 2/1/0/2")
    check([p.LW[500 + i] for i in range(2)] == [4, 3] and p.LW[506] == 3
          and [p.LW[518], p.LW[519]] == [4, 4], "placed lamps A=BT B=T D=BB")
    print(p.show())
    check(p.press(112) == "OK DISASM", "DISASM accepted at BUILT")
    check(p.run_until("DONE", verbose=False), "disassembly to DONE")
    check([p.LW[316 + i] for i in range(6)] == [1, 1, 0, 1, 1, 1], "tray 2 tokens + 3 blocks")
    check(p.LW[352] == 1 and p.LW[354] == 10, "cycles 1, parts 10")
    check(cell.log.index("removed D1 B") < cell.log.index("removed A0 B"), "order D -> A")
    print(p.show())

    # 2. limits
    p.press(102)
    p.run_until("EMPTY", verbose=False)
    p.ascii.update({210: "BTBT", 213: "TT", 216: "", 219: ""})
    check(p.press(111) == "ERR SEQ_TOKENS", "4 tokens refused")
    p.ascii.update({210: "BTB", 213: "BTB", 216: "B", 219: ""})
    check(p.press(111) == "ERR SEQ_LENGTH", "7 parts refused")
    p.ascii.update({210: "BXB", 213: "", 216: "", 219: ""})
    check(p.press(111) == "ERR SEQ_CHAR", "bad character refused")
    p.ascii.update({210: "", 213: "", 216: "", 219: ""})
    check(p.press(111) == "ERR SEQ_LENGTH", "no tower at all refused")
    check(p.press(110) == "OK TOWERS B/T/B/T", "preset B,T,B,T")
    p.ascii[200] = "BTB"
    check(p.press(106) == "OK SEQ BTB/-/-/-", "screen-1 SEQ = tower at A only")

    # 3. AUTODIS on: one START builds and takes apart
    check(p.press(108) == "OK TOWERS BT/TB/B/T", "preset BT,TB,B,T")
    check(p.press(113) == "OK AUTODIS 1" and p.LB[203], "AUTODIS 1, LB-203 on")
    p.press(100)
    check(p.run_until("DONE", verbose=False), "AUTO + AUTODIS: build and disassembly in one run")
    p.press(114)
    check(not p.LB[203], "AUTODIS 0")

    # 4. MANUAL steps and the transfer lamp
    p.press(102)
    p.run_until("EMPTY", verbose=False)
    p.press(107)
    p.press(104)
    p.press(100)
    time.sleep(0.3)
    p.cycle()
    check(p.LW[301] == 1 or p.LW[301] == 2, "MANUAL: running / waiting for START")
    check(p.LW[380] == 1, "MANUAL: one part per START")
    p.press(101)
    p.run_until("BUILD", verbose=False)
    check(p.LW[380] == 1, "STOP keeps the status")
    p.press(103)
    p.press(100)
    check(p.run_until("BUILT", verbose=False), "AUTO continues to BUILT")

    # 5. disassembly back to the infeeds
    cell2, p2 = start_mock(2102, to_infeed=True)
    p2.press(108)
    p2.press(113)
    p2.press(100)
    ok = False
    t0 = time.time()
    while time.time() - t0 < 10:
        time.sleep(0.1)
        p2.cycle()
        if p2.LW[352] == 1 and p2.LW[301] == 0:
            ok = True
            break
    check(ok and p2.LW[303] == 0, "to-infeed: job ends in EMPTY, ready again")
    check(p2.LW[350] == 3 and p2.LW[351] == 3 and sum(p2.LW[316 + i] for i in range(6)) == 0,
          "to-infeed: infeeds full, tray empty")
    check(p2.LB[204], "LB-204 on (destination infeed)")

    # 6. power cut: preserved status, recovery lamp
    state = tempfile.mktemp(suffix=".json")
    c3 = abcd_mock.Cell(state, 0.05, 0, False)
    c3.towers = ["BT", "", "T", ""]
    c3.phase = "BUILD"
    c3.clay = [2, 0, 0, 0]
    c3.tok_left, c3.blk_left = 2, 2
    c3.busy, c3.step_phase, c3.step_corner, c3.step_layer = 1, "BUILD", 2, 0
    c3.save()
    c4 = abcd_mock.Cell(state, 0.05, 0, False)      # "power on"
    ready = threading.Event()
    threading.Thread(target=c4.run, daemon=True).start()
    threading.Thread(target=abcd_mock.serve, args=(c4, "127.0.0.1", 2103, ready),
                     daemon=True).start()
    ready.wait(2)
    p3 = Panel("127.0.0.1", 2103)
    time.sleep(0.1)
    p3.cycle()
    check(p3.LW[301] == 4 and p3.LW[512] == 5 and p3.LW[376] == 2,
          "after power cut: RECOVER, C0 lamp IN TRANSFER, active corner C")
    p3.press(102)
    p3.press(100)
    check(p3.run_until("BUILT", verbose=False), "recovery: job finishes the build")
    check(c4.tok_left == 1 and c4.clay == [2, 0, 1, 0], "recovery: no part repeated or skipped")

    print("\n%d failure(s)" % len(fails))
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2001)
    ap.add_argument("--demo", action="store_true",
                    help="send towers BT,T,-,BB, AUTO, START, then DISASM")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        sys.exit(selftest())
    p = Panel(args.host, args.port)
    p.cycle()
    print(p.show())
    if not args.demo:
        return
    p.ascii.update({210: "BT", 213: "T", 216: "", 219: "BB"})
    for bit in (111, 103, 100):
        p.press(bit)
        print(p.show())
    p.run_until("BUILT", timeout=60)
    p.press(112)
    sys.exit(0 if p.run_until("DONE", timeout=60) else 1)


if __name__ == "__main__":
    main()
