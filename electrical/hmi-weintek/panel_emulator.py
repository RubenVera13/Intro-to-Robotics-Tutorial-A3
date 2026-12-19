"""Byte-for-byte Python copy of tower_comm_macro.txt, for testing without a panel.

It talks to tower_mock.py (or to the real controller) exactly like the
Weintek macro: one pending command per cycle, then PANEL, decoded by
character position into the same Local HMI addresses (printed as LW/LB).

    python ../hmi-tower/tower_mock.py --fresh --part-time 0.3      # terminal 1
    python panel_emulator.py --demo                                 # terminal 2
"""
import argparse
import socket
import sys
import time

CMDS = ("START", "STOP", "RESET", "AUTO", "MANUAL", "CLEARCOUNT", None,
        "SEQ BTBTBT", "SEQ BBBTTT", "SEQ BTB", "SEQ BTTB")
ERR_INDEX = {0: 0, 8002: 1, 8003: 2, 8005: 3, 8006: 4, 8008: 5}


class Panel:
    def __init__(self, host, port):
        self.sock = socket.create_connection((host, port), timeout=1)
        self.sock.settimeout(0.15)
        self.LB = {i: False for i in range(100, 111)}
        self.LB.update({200: False, 201: False})
        self.LW = {}
        self.recipe = ""            # LW-200 ASCII input
        self.reply = ""             # LW-400

    def _inport2(self):
        try:
            return self.sock.recv(64)
        except socket.timeout:
            return b""

    def _transact(self, line):
        self.sock.settimeout(0.01)
        self._inport2()             # flush stale bytes
        self.sock.settimeout(0.15)
        self.sock.sendall(line.encode("ascii") + b"\r\n")
        rx = b""
        for _ in range(3):
            rx += self._inport2()
            if b"\n" in rx:
                break
        return rx[:64]

    def cycle(self):
        # 1. one pending request
        for i in range(11):
            if self.LB[100 + i]:
                self.LB[100 + i] = False
                cmd = CMDS[i] if i != 6 else "SEQ " + self.recipe[:6].replace("\0", " ").split(" ")[0]
                rx = self._transact(cmd)
                nlf = rx.find(b"\n")
                self.reply = "NO REPLY" if nlf < 0 else rx[:nlf].split(b"\r")[0][:40].decode()
                break
        # 2. PANEL
        rx = self._transact("PANEL")
        nlf = rx.find(b"\n")
        ok = (nlf == 43 and rx[0] == 80 and rx[42] == 13
              and all(48 <= c <= 57 for c in rx[1:42]))
        if not ok:
            self.LW[360] = self.LW.get(360, 0) + 1
            if self.LW[360] >= 3:
                self.LB[200] = self.LB[201] = False
            return
        self.LW[360] = 0
        d = [80] + [c - 48 for c in rx[1:42]]
        for i, v in enumerate(d):
            self.LW[300 + i] = v
        self.LW[350] = d[12] * 10 + d[13]
        self.LW[351] = d[14] * 10 + d[15]
        self.LW[352] = int("".join(map(str, d[22:27])))
        self.LW[354] = int("".join(map(str, d[27:32])))
        err = int("".join(map(str, d[36:41])))
        self.LW[356] = err
        self.LW[357] = ERR_INDEX.get(err, 6)
        layers, busy, sl = d[4], d[34], d[35]
        for i in range(6):
            code = d[6 + i]
            tw = 0 if code == 0 else (code + 2 if i < layers else code)
            if busy == 1 and i == sl and code != 0:
                tw = 5
            self.LW[370 + i] = tw
        self.LB[200] = True
        self.LB[201] = d[1] == 0 and d[3] == 0

    def show(self):
        st = ("IDLE", "RUN", "STEP", "FAULT", "RECOVER")[self.LW[301]]
        ph = ("EMPTY", "BUILD", "BUILT", "DISASM", "DONE")[self.LW[303]]
        tower = "".join(" .tbTB*"[self.LW[370 + i] + 1] for i in range(6))
        tray = "".join(str(self.LW[316 + i]) for i in range(6))
        return ("%-7s %-6s %-6s tower=[%s] tray=%s tok=%d blk=%d cyc=%d parts=%d err=%d "
                "comm=%d seq_ok=%d reply=%r" % (
                    st, "AUTO" if self.LW[302] else "MANUAL", ph, tower, tray,
                    self.LW[350], self.LW[351], self.LW[352], self.LW[354],
                    self.LW[356], self.LB[200], self.LB[201], self.reply))


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=2001)
    ap.add_argument("--demo", action="store_true",
                    help="press custom recipe BTTB, AUTO, START and follow the job")
    args = ap.parse_args()
    p = Panel(args.host, args.port)
    p.cycle()
    print(p.show())
    if not args.demo:
        return
    p.recipe = "TBBT\0\0"
    for bit in (106, 103, 100):     # SEQ custom, AUTO, START
        p.LB[bit] = True
        p.cycle()
        print(p.show())
    t0 = time.time()
    while time.time() - t0 < 60:
        time.sleep(0.5)
        p.cycle()
        print(p.show())
        if p.LW[303] == 4 and p.LW[301] == 0:
            break
    sys.exit(0 if p.LW[303] == 4 else 1)


if __name__ == "__main__":
    main()
