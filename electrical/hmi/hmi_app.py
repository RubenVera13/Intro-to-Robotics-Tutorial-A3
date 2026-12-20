"""Task 3B operator HMI (PC side) for the Epson RC+ 5 sorting cell.

Connects over TCP/IP to the HmiServer task of
task3-alternatives/sorting-by-type/Sorting/Main.prg (controller port #201) and offers:
START / STOP / RESET buttons, AUTO / MANUAL mode, the declared feeder
loading order (command SEQ), a stack-light mirror,
the tray map (occupied / vacant pockets kept in robot memory), run counters,
diagnostics (error code, vacuum and air inputs) and an event log that is
also written to hmi_events.log next to this file.

    python hmi_app.py                          # controller 192.168.50.3:2001 (lab Robot 4)
    python hmi_app.py --host 127.0.0.1         # with mock_controller.py

Requires only the Python 3 standard library (Tkinter is included in the
python.org installer for Windows).
"""

import argparse
import os
import queue
import socket
import threading
import time
import tkinter as tk
from tkinter import ttk

from hmi_protocol import ERROR_TEXT, N_LEVELS, STATE_TEXT, parse_status

POLL_S = 0.3
LOG_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "hmi_events.log")

GREEN, YELLOW, RED, ORANGE = "#1fa64a", "#f2c200", "#d62d20", "#f28c28"
OFF = "#3a3a3a"
BG = "#20242a"
PANEL = "#2b3038"
FG = "#e8e8e8"


class RobotLink(threading.Thread):
    """Network worker: sends queued commands, polls STATUS, reports events."""

    def __init__(self, host, port, events):
        super().__init__(daemon=True)
        self.host, self.port = host, port
        self.events = events          # queue to the GUI: (kind, payload)
        self.commands = queue.Queue()
        self.stop_flag = threading.Event()

    def send(self, cmd):
        self.commands.put(cmd)

    def close(self):
        self.stop_flag.set()

    def run(self):
        while not self.stop_flag.is_set():
            try:
                with socket.create_connection((self.host, self.port), timeout=3) as s:
                    s.settimeout(3)
                    f = s.makefile("rwb")
                    self.events.put(("link", True))
                    self._session(f)
            except OSError as exc:
                self.events.put(("link", False))
                self.events.put(("log", "No connection to %s:%d (%s)" % (
                    self.host, self.port, exc.__class__.__name__)))
                self.stop_flag.wait(2.0)

    def _ask(self, f, cmd):
        f.write((cmd + "\r\n").encode("ascii"))
        f.flush()
        line = f.readline()
        if not line:
            raise ConnectionError("controller closed the connection")
        return line.decode("ascii", "replace").strip()

    def _session(self, f):
        next_poll = 0.0
        while not self.stop_flag.is_set():
            try:
                cmd = self.commands.get(timeout=0.05)
            except queue.Empty:
                cmd = None
            if cmd:
                self.events.put(("reply", (cmd, self._ask(f, cmd))))
                next_poll = 0.0
            if time.monotonic() >= next_poll:
                reply = self._ask(f, "STATUS")
                try:
                    self.events.put(("status", parse_status(reply)))
                except ValueError:
                    self.events.put(("log", "Unexpected reply: " + reply))
                next_poll = time.monotonic() + POLL_S


class HmiApp:
    def __init__(self, root, host, port):
        self.root = root
        self.events = queue.Queue()
        self.link = None
        self.last_status = {}
        self.blink = False

        root.title("Task 3B Sorting Cell - Operator HMI")
        root.configure(bg=BG)
        root.minsize(900, 640)
        style = ttk.Style(root)
        style.theme_use("clam")
        style.configure("TLabel", background=PANEL, foreground=FG)
        style.configure("TFrame", background=PANEL)
        style.configure("Head.TLabel", font=("Segoe UI", 11, "bold"))
        style.configure("Big.TLabel", font=("Segoe UI", 16, "bold"))
        style.configure("TRadiobutton", background=PANEL, foreground=FG,
                        font=("Segoe UI", 11))

        # ---- connection bar
        bar = tk.Frame(root, bg=BG)
        bar.pack(fill="x", padx=10, pady=(10, 4))
        tk.Label(bar, text="Controller IP", bg=BG, fg=FG).pack(side="left")
        self.host_var = tk.StringVar(value=host)
        tk.Entry(bar, textvariable=self.host_var, width=15).pack(side="left", padx=4)
        tk.Label(bar, text="Port", bg=BG, fg=FG).pack(side="left")
        self.port_var = tk.StringVar(value=str(port))
        tk.Entry(bar, textvariable=self.port_var, width=6).pack(side="left", padx=4)
        self.conn_btn = tk.Button(bar, text="Connect", width=11, command=self.toggle_link)
        self.conn_btn.pack(side="left", padx=6)
        self.link_lamp = tk.Canvas(bar, width=18, height=18, bg=BG, highlightthickness=0)
        self.link_lamp.pack(side="left")
        self.link_dot = self.link_lamp.create_oval(2, 2, 16, 16, fill=OFF, outline="")
        self.link_text = tk.Label(bar, text="Disconnected", bg=BG, fg=FG)
        self.link_text.pack(side="left", padx=4)

        body = tk.Frame(root, bg=BG)
        body.pack(fill="both", expand=True, padx=10, pady=4)
        body.columnconfigure((0, 1, 2), weight=1)
        body.rowconfigure(0, weight=1)

        # ---- operator panel
        ops = ttk.Frame(body, padding=12)
        ops.grid(row=0, column=0, sticky="nsew", padx=(0, 6))
        ttk.Label(ops, text="OPERATOR", style="Head.TLabel").pack(anchor="w")
        self.btns = []
        for text, color, cmd in (("START", GREEN, "START"), ("STOP", RED, "STOP"),
                                 ("RESET", ORANGE, "RESET")):
            b = tk.Button(ops, text=text, bg=color, fg="white", activebackground=color,
                          font=("Segoe UI", 15, "bold"), height=2, relief="flat",
                          command=lambda c=cmd: self.send(c))
            b.pack(fill="x", pady=5)
            self.btns.append(b)
        ttk.Label(ops, text="MODE", style="Head.TLabel").pack(anchor="w", pady=(14, 2))
        self.mode_var = tk.StringVar(value="AUTO")
        for m, hint in (("AUTO", "full feeder per START"),
                        ("MANUAL", "one level per START, Power Low")):
            ttk.Radiobutton(ops, text="%s  (%s)" % (m, hint), value=m,
                            variable=self.mode_var,
                            command=lambda m=m: self.send(m)).pack(anchor="w")
        self.mode_note = ttk.Label(ops, text="", wraplength=260)
        self.mode_note.pack(anchor="w", pady=(4, 0))
        ttk.Label(ops, text="LOADING ORDER (bottom first)", style="Head.TLabel").pack(
            anchor="w", pady=(12, 2))
        seq_row = ttk.Frame(ops)
        seq_row.pack(fill="x")
        self.seq_var = tk.StringVar(value="BTTBTB")
        tk.Entry(seq_row, textvariable=self.seq_var, width=10,
                 font=("Consolas", 13)).pack(side="left")
        self.seq_btn = tk.Button(seq_row, text="Send", command=self.send_seq)
        self.seq_btn.pack(side="left", padx=6)
        self.seq_now = ttk.Label(seq_row, text="")
        self.seq_now.pack(side="left")
        ttk.Label(ops, text="B = block, T = token, - = empty level", wraplength=260).pack(
            anchor="w")
        ttk.Label(ops, text="RESET clears the tray status when idle, or acknowledges "
                  "a fault. The E-stop is hardware only.", wraplength=260).pack(
                      anchor="w", side="bottom")

        # ---- status panel with stack light
        st = ttk.Frame(body, padding=12)
        st.grid(row=0, column=1, sticky="nsew", padx=6)
        ttk.Label(st, text="CELL STATUS", style="Head.TLabel").pack(anchor="w")
        row = ttk.Frame(st)
        row.pack(fill="x", pady=8)
        self.tower = tk.Canvas(row, width=60, height=170, bg=PANEL, highlightthickness=0)
        self.tower.pack(side="left")
        self.lamps = {}
        for i, name in enumerate(("red", "yellow", "green")):
            y = 10 + i * 52
            self.lamps[name] = self.tower.create_rectangle(10, y, 50, y + 46,
                                                           fill=OFF, outline="#111")
        info = ttk.Frame(row)
        info.pack(side="left", fill="both", expand=True, padx=10)
        self.state_lbl = ttk.Label(info, text="-", style="Big.TLabel")
        self.state_lbl.pack(anchor="w")
        self.state_txt = ttk.Label(info, text="", wraplength=200)
        self.state_txt.pack(anchor="w", pady=(2, 8))
        self.fields = {}
        for key, label in (("MODE", "Mode"), ("LEVEL", "Feeder level"),
                           ("TOKENS", "Tokens sorted"), ("BLOCKS", "Blocks sorted"),
                           ("EMPTY", "Empty levels")):
            r = ttk.Frame(info)
            r.pack(fill="x")
            ttk.Label(r, text=label + ":").pack(side="left")
            v = ttk.Label(r, text="-", font=("Segoe UI", 10, "bold"))
            v.pack(side="right")
            self.fields[key] = v
        ttk.Label(st, text="DIAGNOSTICS", style="Head.TLabel").pack(anchor="w", pady=(10, 2))
        self.diag = ttk.Label(st, text="-", wraplength=280, justify="left")
        self.diag.pack(anchor="w")

        # ---- tray map
        tr = ttk.Frame(body, padding=12)
        tr.grid(row=0, column=2, sticky="nsew", padx=(6, 0))
        ttk.Label(tr, text="TRAY STATUS (robot memory)", style="Head.TLabel").pack(anchor="w")
        self.tray = tk.Canvas(tr, width=230, height=300, bg=PANEL, highlightthickness=0)
        self.tray.pack(pady=8)
        self.tray.create_text(60, 14, text="Tokens", fill=FG, font=("Segoe UI", 10, "bold"))
        self.tray.create_text(170, 14, text="Blocks", fill=FG, font=("Segoe UI", 10, "bold"))
        self.pockets = {"T": [], "B": []}
        for i in range(3):
            y = 40 + i * 85
            self.tray.create_text(12, y + 32, text=str(i), fill="#999")
            self.pockets["T"].append(self.tray.create_oval(30, y, 92, y + 62,
                                                           fill=PANEL, outline=FG, width=2))
            self.pockets["B"].append(self.tray.create_rectangle(140, y + 2, 200, y + 60,
                                                                fill=PANEL, outline=FG, width=2))
        ttk.Label(tr, text="filled = occupied, empty = vacant").pack(anchor="w")

        # ---- event log
        logf = tk.Frame(root, bg=BG)
        logf.pack(fill="both", padx=10, pady=(4, 10))
        self.log_box = tk.Text(logf, height=7, bg="#15181c", fg="#cfd8dc",
                               font=("Consolas", 9), relief="flat")
        self.log_box.pack(fill="both", expand=True)

        self.root.protocol("WM_DELETE_WINDOW", self.on_close)
        self.root.after(100, self.pump)
        self.root.after(500, self.blink_tick)
        self.log("HMI started. Log file: " + LOG_FILE)
        self.set_controls(False)

    # ---- helpers
    def log(self, text):
        stamp = time.strftime("%Y-%m-%d %H:%M:%S")
        line = "%s  %s" % (stamp, text)
        self.log_box.insert("end", line + "\n")
        self.log_box.see("end")
        try:
            with open(LOG_FILE, "a", encoding="utf-8") as fh:
                fh.write(line + "\n")
        except OSError:
            pass

    def set_controls(self, enabled):
        for b in self.btns + [self.seq_btn]:
            b.configure(state="normal" if enabled else "disabled")

    def send(self, cmd):
        if self.link:
            self.link.send(cmd)
            self.log("> " + cmd)

    def send_seq(self):
        seq = self.seq_var.get().strip().upper()
        if len(seq) != N_LEVELS or any(c not in "BT-" for c in seq):
            self.log("Loading order must be %d characters of B, T or -" % N_LEVELS)
            return
        self.send("SEQ " + seq)

    def toggle_link(self):
        if self.link:
            self.link.close()
            self.link = None
            self.conn_btn.configure(text="Connect")
            self.show_link(False)
            self.log("Disconnected by operator")
            return
        try:
            port = int(self.port_var.get())
        except ValueError:
            self.log("Invalid port")
            return
        self.link = RobotLink(self.host_var.get().strip(), port, self.events)
        self.link.start()
        self.conn_btn.configure(text="Disconnect")
        self.log("Connecting to %s:%d ..." % (self.host_var.get(), port))

    def show_link(self, up):
        self.link_lamp.itemconfigure(self.link_dot, fill=GREEN if up else OFF)
        self.link_text.configure(text="Connected" if up else "Disconnected")
        self.set_controls(up)
        if not up:
            self.state_lbl.configure(text="NO LINK")
            self.state_txt.configure(text="Controller not reachable, program not "
                                          "running, or E-stop active.")

    # ---- event pump (GUI thread)
    def pump(self):
        try:
            while True:
                kind, payload = self.events.get_nowait()
                if kind == "link":
                    if self.link:
                        if payload:
                            self.log("Connected to controller")
                        self.show_link(payload)
                elif kind == "log":
                    self.log(payload)
                elif kind == "reply":
                    cmd, reply = payload
                    self.log("< " + reply)
                    if reply.startswith("ERR"):
                        self.mode_note.configure(text="Last command refused: " + reply)
                    else:
                        self.mode_note.configure(text="")
                elif kind == "status":
                    self.update_status(payload)
        except queue.Empty:
            pass
        self.root.after(100, self.pump)

    def update_status(self, s):
        old = self.last_status
        self.last_status = s
        state = s.get("STATE", "?")
        if state != old.get("STATE"):
            self.log("State: %s" % state)
        err = int(s.get("ERR", "0") or 0)
        if err and err != int(old.get("ERR", "0") or 0):
            self.log("Error %d: %s" % (err, ERROR_TEXT.get(err, "see RC+ error list")))
        self.state_lbl.configure(text=state)
        self.state_txt.configure(text=STATE_TEXT.get(state, ""))
        for key, widget in self.fields.items():
            val = s.get(key, "-")
            if key == "LEVEL" and val == "-1":
                val = "-"
            widget.configure(text=val)
        if "SEQ" in s:
            self.seq_now.configure(text="in use: " + s["SEQ"])
        if s.get("MODE") in ("AUTO", "MANUAL"):
            self.mode_var.set(s["MODE"])
        for col, key in (("T", "TRAYT"), ("B", "TRAYB")):
            pattern = s.get(key, "---")
            color = YELLOW if col == "T" else ORANGE
            for i, item in enumerate(self.pockets[col]):
                full = i < len(pattern) and pattern[i] == "X"
                self.tray.itemconfigure(item, fill=color if full else PANEL)
        self.diag.configure(text=(
            "Last error: %d - %s\nVacuum sensor: %s    Air: %s\nStop requested: %s" % (
                err, ERROR_TEXT.get(err, "see RC+ error list"),
                "ON" if s.get("VAC") == "1" else "off",
                {"1": "OK", "0": "LOST"}.get(s.get("AIR"), "not monitored"),
                "yes" if s.get("STOPREQ") == "1" else "no")))
        self.draw_tower()

    def draw_tower(self):
        """Same lamp logic as UpdateLamps in Main.prg."""
        s = self.last_status
        state = s.get("STATE")
        g = y = r = False
        if state == "FAULT":
            r = self.blink
        elif state == "RUN":
            g = True
            y = s.get("STOPREQ") == "1"
        elif state == "STEP":
            g = self.blink
        elif state == "IDLE":
            y = True if s.get("MODE") == "AUTO" else self.blink
        for name, on, color in (("green", g, GREEN), ("yellow", y, YELLOW), ("red", r, RED)):
            self.tower.itemconfigure(self.lamps[name], fill=color if on else OFF)

    def blink_tick(self):
        self.blink = not self.blink
        if self.link:
            self.draw_tower()
        self.root.after(250, self.blink_tick)

    def on_close(self):
        if self.link:
            self.link.close()
        self.root.destroy()


def main():
    ap = argparse.ArgumentParser(description="Task 3B operator HMI")
    ap.add_argument("--host", default="192.168.50.3",
                    help="controller IP address (lab Robot 4: 192.168.50.3)")
    ap.add_argument("--port", type=int, default=2001, help="TCP port of #201")
    ap.add_argument("--connect", action="store_true", help="connect at start-up")
    args = ap.parse_args()
    root = tk.Tk()
    app = HmiApp(root, args.host, args.port)
    if args.connect:
        root.after(200, app.toggle_link)
    root.mainloop()


if __name__ == "__main__":
    main()
