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
        12: "DISASM", 13: "AUTODIS 1", 14: "AUTODIS 0"}
ERR_INDEX = {0: 0, 8002: 1, 8003: 2, 8005: 3, 8006: 4, 8008: 5}
STATES = ("IDLE", "RUN", "STEP", "FAULT", "RECOVER")
PHASES = ("EMPTY", "BUILD", "BUILT", "DISASM", "DONE")
PATTERNS = ("ALT-T", "ALT-B", "ALL-T", "ALL-B", "CUSTOM")
PANEL_LEN = 65


class Panel:
    def __init__(self, host, port):
        self.sock = socket.create_connection((host, port), timeout=1)
        self.LB = {i: False for i in list(range(100, 115)) + list(range(120, 124))
                   + list(range(130, 134)) + list(range(200, 205))}
        self.LW = {i: 0 for i in range(200, 700)}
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

    # operator helpers (screen 11)
    def select(self, sel=None, pat=None, hgt=None):
        for c in range(4):
            if sel is not None:
                self.LB[120 + c] = bool(sel[c])
            if pat is not None:
                self.LW[230 + c] = PATTERNS.index(pat[c]) if isinstance(pat[c], str) else pat[c]
            if hgt is not None:
                self.LW[234 + c] = hgt[c]

    def cycle(self):
        # 1. one pending request
        cmdno = -1
        for i in range(15):
            if self.LB[100 + i]:
                self.LB[100 + i] = False
                cmdno = i
                break
        # 2. defaults once, presets 107..110 load the selection
        if self.LW[238] != 4545 or 7 <= cmdno <= 10:
            sel, hgt, pat = [True] * 4, [5] * 4, [0, 1, 0, 1]
            if cmdno == 8:
                pat = [2, 3, 2, 3]
            elif cmdno == 9:
                hgt = [3] * 4
            elif cmdno == 10:
                sel[1] = sel[3] = False
            for c in range(4):
                self.LB[120 + c], self.LW[230 + c], self.LW[234 + c] = sel[c], pat[c], hgt[c]
            self.LW[238] = 4545
            if 7 <= cmdno <= 10:
                cmdno = -1
        # 3. compose the recipes
        ntok = nblk = 0
        for c in range(4):
            a = 210 + 3 * c
            pp, h = self.LW[230 + c], min(5, max(1, self.LW[234 + c]))
            if pp != 4:
                txt = ""
                if self.LB[120 + c]:
                    for i in range(h):
                        if pp == 2:
                            txt += "T"
                        elif pp == 3:
                            txt += "B"
                        else:
                            txt += "T" if i % 2 == (1 if pp == 1 else 0) else "B"
                self.ascii[a] = txt
            self.LB[130 + c] = self.LB[120 + c] and pp == 4 and self.LB[201]
            if self.LB[120 + c]:
                f = self._field(self.ascii[a])
                ntok += f.count("T")
                nblk += f.count("B")
        self.LW[240], self.LW[241] = ntok, nblk
        # 4. send the pending command
        if cmdno >= 0:
            if cmdno == 6:
                cmd = "SEQ " + self._field(self.ascii[200])
            elif cmdno == 11:
                cmd = "TOWERS " + ",".join(
                    (self._field(self.ascii[210 + 3 * c]) if self.LB[120 + c] else "") or "-"
                    for c in range(4))
            else:
                cmd = CMDS[cmdno]
            self.last_cmd = cmd
            rx = self._transact(cmd)
            nlf = rx.find(b"\n")
            self.reply = "NO REPLY" if nlf < 0 else rx[:nlf].split(b"\r")[0][:40].decode()
        # 5. PANEL
        rx = self._transact("PANEL")
        nlf = rx.find(b"\n")
        ok = (nlf == PANEL_LEN + 1 and rx[0] == 80 and rx[PANEL_LEN] == 13
              and all(48 <= c <= 57 for c in rx[1:PANEL_LEN]))
        if not ok:
            self.LW[360] += 1
            if self.LW[360] >= 3:
                self.LB[200] = self.LB[201] = self.LB[202] = False
            return
        self.LW[360] = 0
        d = [80] + [c - 48 for c in rx[1:PANEL_LEN]]
        for i, v in enumerate(d):
            self.LW[600 + i] = v

        def n(a, b):
            return int("".join(map(str, d[a:b + 1])))
        for i in range(3):
            self.LW[301 + i] = d[1 + i]
        self.LW[304], self.LW[305] = n(4, 5), n(6, 7)
        for i in range(6):
            self.LW[316 + i] = d[36 + i]
        for i in range(3):
            self.LW[332 + i] = d[52 + i]
        self.LW[341] = d[62]
        self.LW[350], self.LW[351] = n(32, 33), n(34, 35)
        self.LW[352], self.LW[354] = n(42, 46), n(47, 51)
        err = n(57, 61)
        self.LW[356] = err
        self.LW[357] = ERR_INDEX.get(err, 6)
        cl = d[28:32]
        for c in range(4):
            self.LW[380 + c] = cl[c]
        busy, sc, sl = d[54], d[55], d[56]
        tw = [0] * 24
        for c in range(4):
            for j in range(5):
                code = d[8 + c * 5 + j]
                v = 0 if code == 0 else (code + 2 if j < cl[c] else code)
                if busy == 1 and c == sc and j == sl and code != 0:
                    v = 5
                tw[c * 6 + j] = v
        for m, v in enumerate(tw):
            self.LW[500 + m] = v
        act = sc if busy == 1 else max([c for c in range(4) if cl[c] > 0] or [0])
        for j in range(6):
            self.LW[370 + j] = tw[act * 6 + j]
        self.LW[376] = act
        self.LB[200] = True
        self.LB[201] = d[1] == 0 and d[3] == 0
        self.LB[202] = d[1] == 0 and d[3] == 2
        self.LB[203] = d[63] == 1
        self.LB[204] = d[64] == 1

    def press(self, bit):
        self.LB[bit] = True
        self.cycle()
        return self.reply

    def towers(self):
        sym = " .tbTB*"
        cols = []
        for c in range(4):
            cols.append("TW%d:" % (c + 1) + "".join(sym[self.LW[500 + c * 6 + j] + 1]
                                                    for j in range(5)).rstrip())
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

    def start_mock(port, to_infeed=True):
        state = tempfile.mktemp(suffix=".json")
        cell = abcd_mock.Cell(state, 0.02, 0, to_infeed, show_time=0.1)
        ready = threading.Event()
        threading.Thread(target=cell.run, daemon=True).start()
        threading.Thread(target=abcd_mock.serve, args=(cell, "127.0.0.1", port, ready),
                         daemon=True).start()
        ready.wait(2)
        return cell, Panel("127.0.0.1", port)

    def wait_cycles(p, n, timeout=30):
        t0 = time.time()
        while time.time() - t0 < timeout:
            time.sleep(0.05)
            p.cycle()
            if p.LW[352] >= n and p.LW[301] == 0:
                return True
        return False

    # 1. default selection: 4 towers of 5, 10 tokens + 10 blocks
    cell, p = start_mock(2101)
    p.cycle()
    check(p.LB[200] and p.LB[201], "comm OK, towers editable when IDLE+EMPTY")
    check(all(p.LB[120 + c] for c in range(4)) and [p.LW[230 + c] for c in range(4)] == [0, 1, 0, 1]
          and [p.LW[234 + c] for c in range(4)] == [5] * 4, "defaults: TW1-TW4 on, ALT-T/ALT-B, 5 layers")
    check([p.ascii[a] for a in (210, 213, 216, 219)] == ["TBTBT", "BTBTB", "TBTBT", "BTBTB"],
          "composed recipes shown in the fields")
    check(p.LW[240] == 10 and p.LW[241] == 10, "LW-240/241: 10 tokens, 10 blocks needed")
    check(p.press(111) == "OK TOWERS TBTBT/BTBTB/TBTBT/BTBTB", "SEND TOWERS with the default selection")
    check(p.LW[305] == 20, "LW-305 = 20 parts in the recipes (2-digit field)")
    check([p.LW[500 + i] for i in range(6)] == [1, 2, 1, 2, 1, 0], "TW1 lamps planned, 6th lamp unused")
    check(p.press(112) == "ERR NOT_BUILT", "DISASM refused before the build")

    # 2. full build of 20 parts, stop at BUILT, disassembly back to the infeeds
    p.press(100)
    check(p.run_until("BUILT", verbose=False), "build stops at BUILT (AUTODIS off)")
    check(p.LB[202] and not p.LB[201], "LB-202 on, LB-201 off at BUILT")
    check([p.LW[380 + c] for c in range(4)] == [5] * 4 and p.LW[304] == 20,
          "5 layers on every tower, 20 parts placed")
    check(p.LW[350] == 0 and p.LW[351] == 0, "infeeds empty: 10 T + 10 B used")
    check([p.LW[500 + i] for i in range(5)] == [3, 4, 3, 4, 3]
          and [p.LW[518 + i] for i in range(5)] == [4, 3, 4, 3, 4], "placed lamps TW1 and TW4")
    print(p.show())
    check(p.press(112) == "OK DISASM", "DISASM accepted at BUILT")
    check(wait_cycles(p, 1) and p.LW[303] == 0, "disassembly ends in EMPTY (parts back in the infeeds)")
    check(p.LW[350] == 10 and p.LW[351] == 10 and sum(p.LW[316 + i] for i in range(6)) == 0,
          "infeeds full again, tray untouched")
    check(p.LW[352] == 1 and p.LW[354] == 40, "cycles 1, parts moved 40")
    check(p.LB[204], "LB-204 on (destination infeed)")
    check(cell.log.index("removed D4 B") < cell.log.index("removed A0 T"), "order TW4 -> TW1, top first")
    print(p.show())

    # 3. tower selection and composition
    p.select(sel=[1, 0, 1, 0])
    p.cycle()
    check(p.ascii[213] == "" and p.ascii[219] == "" and p.LW[240] == 6 and p.LW[241] == 4,
          "TW2/TW4 off: fields empty, 6 T + 4 B needed")
    check(p.press(111) == "OK TOWERS TBTBT/-/TBTBT/-", "only the selected towers are sent")
    p.select(sel=[1, 1, 1, 1], pat=["ALL-T", "ALL-B", "ALT-B", "ALT-T"], hgt=[2, 3, 4, 1])
    p.cycle()
    check([p.ascii[a] for a in (210, 213, 216, 219)] == ["TT", "BBB", "BTBT", "T"],
          "patterns ALL-T/ALL-B/ALT-B/ALT-T with heights 2/3/4/1")
    check(p.press(111) == "OK TOWERS TT/BBB/BTBT/T", "composed towers accepted")
    p.select(pat=["ALL-T"] * 4, hgt=[5] * 4)
    check(p.press(111) == "ERR SEQ_TOKENS" and p.LW[240] == 20, "20 tokens refused (only 10)")
    p.select(pat=["ALL-B"] * 4)
    check(p.press(111) == "ERR SEQ_BLOCKS", "20 blocks refused")
    p.select(sel=[1, 0, 0, 0], pat=["CUSTOM", 0, 0, 0])
    p.ascii[210] = "BBT"
    p.cycle()
    check(p.LB[130] and not p.LB[131] and p.ascii[210] == "BBT", "CUSTOM: field kept and editable (LB-130)")
    check(p.press(111) == "OK TOWERS BBT/-/-/-", "CUSTOM recipe sent")
    p.ascii[210] = "TTTBBB"
    check(p.press(111) == "ERR SEQ_LENGTH", "6 layers refused (max 5)")
    p.ascii[210] = "BXB"
    check(p.press(111) == "ERR SEQ_CHAR", "bad character refused")
    p.select(sel=[0, 0, 0, 0])
    check(p.press(111) == "ERR SEQ_LENGTH", "no tower selected refused")

    # 4. presets load the selection (nothing sent)
    p.reply = ""
    p.press(108)
    check(p.reply == "" and [p.LW[230 + c] for c in range(4)] == [2, 3, 2, 3]
          and all(p.LB[120 + c] for c in range(4)), "preset SOLID x5 loads the selection only")
    check(p.press(111) == "OK TOWERS TTTTT/BBBBB/TTTTT/BBBBB", "SOLID x5 sent")
    p.press(109)
    check(p.press(111) == "OK TOWERS TBT/BTB/TBT/BTB", "preset ALT x3")
    p.press(110)
    check(p.press(111) == "OK TOWERS TBTBT/-/TBTBT/-", "preset TW1+TW3")
    p.press(107)
    check(p.press(111) == "OK TOWERS TBTBT/BTBTB/TBTBT/BTBTB", "preset ALT x5")
    p.ascii[200] = "BTB"
    check(p.press(106) == "OK SEQ BTB/-/-/-", "screen-10 SEQ = tower TW1 only")

    # 5. AUTODIS on: one START builds and takes apart
    p.press(110)
    p.press(111)
    check(p.press(113) == "OK AUTODIS 1" and p.LB[203], "AUTODIS 1, LB-203 on")
    p.press(100)
    check(wait_cycles(p, 2), "AUTO + AUTODIS: build and disassembly in one run")
    p.press(114)
    check(not p.LB[203], "AUTODIS 0")

    # 6. MANUAL steps
    p.press(107)
    p.press(111)
    p.press(104)
    p.press(100)
    time.sleep(0.2)
    p.cycle()
    check(p.LW[301] in (1, 2), "MANUAL: running / waiting for START")
    check(p.LW[380] == 1, "MANUAL: one part per START")
    p.press(101)
    p.run_until("BUILD", verbose=False)
    check(p.LW[380] == 1, "STOP keeps the status")
    p.press(103)
    p.press(100)
    check(p.run_until("BUILT", verbose=False), "AUTO continues to BUILT")

    # 7. disassembly into the tray (DISASM_TO_INFEED off): 3 + 3 pockets
    cell2, p2 = start_mock(2102, to_infeed=False)
    p2.cycle()
    check(p2.press(111) == "ERR SEQ_TOKENS", "tray mode: 10 tokens refused (3 pockets)")
    p2.select(sel=[1, 1, 1, 1], pat=["CUSTOM"] * 4)
    p2.ascii.update({210: "TB", 213: "BT", 216: "T", 219: "B"})
    check(p2.press(111) == "OK TOWERS TB/BT/T/B", "tray mode: 3 T + 3 B accepted")
    p2.press(113)
    p2.press(100)
    check(p2.run_until("DONE", verbose=False), "tray mode: job ends in DONE")
    check([p2.LW[316 + i] for i in range(6)] == [1] * 6 and not p2.LB[204], "tray full, LB-204 off")

    # 8. power cut: preserved status, recovery lamp
    state = tempfile.mktemp(suffix=".json")
    c3 = abcd_mock.Cell(state, 0.02, 0, True)
    c3.towers = ["BT", "", "T", ""]
    c3.phase = "BUILD"
    c3.clay = [2, 0, 0, 0]
    c3.tok_left, c3.blk_left = 9, 9
    c3.busy, c3.step_phase, c3.step_corner, c3.step_layer = 1, "BUILD", 2, 0
    c3.save()
    c4 = abcd_mock.Cell(state, 0.02, 0, True)      # "power on"
    ready = threading.Event()
    threading.Thread(target=c4.run, daemon=True).start()
    threading.Thread(target=abcd_mock.serve, args=(c4, "127.0.0.1", 2103, ready),
                     daemon=True).start()
    ready.wait(2)
    p3 = Panel("127.0.0.1", 2103)
    time.sleep(0.1)
    p3.cycle()
    check(p3.LW[301] == 4 and p3.LW[512] == 5 and p3.LW[376] == 2,
          "after power cut: RECOVER, TW3 layer 1 lamp IN TRANSFER, active tower TW3")
    p3.press(102)
    p3.press(100)
    check(p3.run_until("BUILT", verbose=False), "recovery: job finishes the build")
    check(c4.tok_left == 8 and c4.clay == [2, 0, 1, 0], "recovery: no part repeated or skipped")

    print("\n%d failure(s)" % len(fails))
    return 1 if fails else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2001)
    ap.add_argument("--demo", action="store_true",
                    help="send the default towers (ALT x5), AUTO, START, then DISASM")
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
    for bit in (107, 111, 103, 100):
        p.press(bit)
        print(p.show())
    p.run_until("BUILT", timeout=60)
    p.press(112)
    sys.exit(0 if p.run_until("EMPTY", timeout=60) else 1)


if __name__ == "__main__":
    main()
