"""Task 3C operator HMI (PC side) for the Epson RC+ 5 tower cell.

Connects over TCP/IP to the HmiServer task of
task3-tower-build-disassembly/Tower/Main.prg (controller port #201) and offers:
START / STOP / RESET, AUTO / MANUAL, the tower recipe (command SEQ),
a live drawing of the tower (planned and placed layers), the tray map,
the job phase, infeed stock, the cycle and part counters kept in robot
memory, diagnostics and an event log (also written to hmi_events.log).

    python tower_hmi.py                       # controller 192.168.50.3:2001 (lab Robot 4)
    python tower_hmi.py --host 127.0.0.1      # with tower_mock.py

Requires only the Python 3 standard library (Tkinter).
"""

import argparse
import os
import queue
import socket
import threading
import time
import tkinter as tk
from tkinter import messagebox, ttk

from tower_protocol import (ERROR_TEXT, MAX_LAYERS, PHASE_TEXT, SEQ_ERRORS,
                            STATE_TEXT, check_seq, parse_status)

POLL_S = 0.3
LOG_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "hmi_events.log")

GREEN, YELLOW, RED, ORANGE, BLUE = "#1fa64a", "#f2c200", "#d62d20", "#f28c28", "#3b82f6"
OFF = "#3a3a3a"
BG = "#20242a"
PANEL = "#2b3038"
FG = "#e8e8e8"
TOKEN_C, BLOCK_C = YELLOW, ORANGE
PRESETS = ("BTBTBT", "BBBTTT", "BTB", "BTTB")


class RobotLink(threading.Thread):
    """Network worker: sends queued commands, polls STATUS, reports events."""

    def __init__(self, host, port, events):
        super().__init__(daemon=True)
        self.host, self.port = host, port
        self.events = events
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


class TowerHmi:
    def __init__(self, root, host, port):
        self.root = root
        self.events = queue.Queue()
        self.link = None
        self.last_status = {}
        self.blink = False

        root.title("Task 3C Tower Build and Disassembly - Operator HMI")
        root.configure(bg=BG)
        root.minsize(1000, 680)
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
                          command=lambda c=cmd: self.on_button(c))
            b.pack(fill="x", pady=4)
            self.btns.append(b)
        ttk.Label(ops, text="MODE", style="Head.TLabel").pack(anchor="w", pady=(12, 2))
        self.mode_var = tk.StringVar(value="AUTO")
        for m, hint in (("AUTO", "build + disassemble per START"),
                        ("MANUAL", "one part per START, Power Low")):
            ttk.Radiobutton(ops, text="%s  (%s)" % (m, hint), value=m,
                            variable=self.mode_var,
                            command=lambda m=m: self.send(m)).pack(anchor="w")
        ttk.Label(ops, text="TOWER RECIPE (bottom first)", style="Head.TLabel").pack(
            anchor="w", pady=(12, 2))
        seq_row = ttk.Frame(ops)
        seq_row.pack(fill="x")
        self.seq_var = tk.StringVar(value="BTBTBT")
        tk.Entry(seq_row, textvariable=self.seq_var, width=9,
                 font=("Consolas", 13)).pack(side="left")
        self.seq_btn = tk.Button(seq_row, text="Send", command=self.send_seq)
        self.seq_btn.pack(side="left", padx=6)
        self.seq_now = ttk.Label(seq_row, text="")
        self.seq_now.pack(side="left")
        pre = ttk.Frame(ops)
        pre.pack(fill="x", pady=(4, 0))
        self.preset_btns = []
        for p in PRESETS:
            b = tk.Button(pre, text=p, font=("Consolas", 9),
                          command=lambda p=p: (self.seq_var.set(p), self.send_seq()))
            b.pack(side="left", padx=(0, 3))
            self.preset_btns.append(b)
        ttk.Label(ops, text="B = block, T = token, up to %d parts (max 3 of each). "
                  "A block at the bottom is the most stable." % MAX_LAYERS,
                  wraplength=270).pack(anchor="w", pady=(4, 0))
        self.note = ttk.Label(ops, text="", wraplength=270, foreground=ORANGE)
        self.note.pack(anchor="w", pady=(6, 0))
        self.clr_btn = tk.Button(ops, text="Clear counters", command=self.clear_counters)
        self.clr_btn.pack(anchor="w", side="bottom", pady=(6, 0))
        ttk.Label(ops, text="RESET: new job when idle (cell cleared), or acknowledge a "
                  "fault. E-stop is hardware only.", wraplength=270).pack(
                      anchor="w", side="bottom")

        # ---- status panel with stack light
        st = ttk.Frame(body, padding=12)
        st.grid(row=0, column=1, sticky="nsew", padx=6)
        ttk.Label(st, text="CELL STATUS", style="Head.TLabel").pack(anchor="w")
        row = ttk.Frame(st)
        row.pack(fill="x", pady=8)
        self.light = tk.Canvas(row, width=60, height=170, bg=PANEL, highlightthickness=0)
        self.light.pack(side="left")
        self.lamps = {}
        for i, name in enumerate(("red", "yellow", "green")):
            y = 10 + i * 52
            self.lamps[name] = self.light.create_rectangle(10, y, 50, y + 46,
                                                           fill=OFF, outline="#111")
        info = ttk.Frame(row)
        info.pack(side="left", fill="both", expand=True, padx=10)
        self.state_lbl = ttk.Label(info, text="-", style="Big.TLabel")
        self.state_lbl.pack(anchor="w")
        self.state_txt = ttk.Label(info, text="", wraplength=200)
        self.state_txt.pack(anchor="w", pady=(2, 6))
        self.fields = {}
        for key, label in (("MODE", "Mode"), ("PHASE", "Job phase"),
                           ("LAYERS", "Layers on tower"), ("TOKLEFT", "Tokens in infeed"),
                           ("BLKLEFT", "Blocks in infeed")):
            r = ttk.Frame(info)
            r.pack(fill="x")
            ttk.Label(r, text=label + ":").pack(side="left")
            v = ttk.Label(r, text="-", font=("Segoe UI", 10, "bold"))
            v.pack(side="right")
            self.fields[key] = v
        ttk.Label(st, text="STATUS MEMORY (survives RESET and power cut)",
                  style="Head.TLabel").pack(anchor="w", pady=(8, 2))
        cnt = ttk.Frame(st)
        cnt.pack(fill="x")
        for key, label in (("CYCLES", "Completed cycles"), ("PARTS", "Parts moved")):
            r = ttk.Frame(cnt)
            r.pack(fill="x")
            ttk.Label(r, text=label + ":").pack(side="left")
            v = ttk.Label(r, text="-", font=("Segoe UI", 12, "bold"))
            v.pack(side="right")
            self.fields[key] = v
        ttk.Label(st, text="DIAGNOSTICS", style="Head.TLabel").pack(anchor="w", pady=(10, 2))
        self.diag = ttk.Label(st, text="-", wraplength=290, justify="left")
        self.diag.pack(anchor="w")

        # ---- tower and tray drawing
        tw = ttk.Frame(body, padding=12)
        tw.grid(row=0, column=2, sticky="nsew", padx=(6, 0))
        ttk.Label(tw, text="TOWER AND TRAY (robot memory)", style="Head.TLabel").pack(anchor="w")
        self.cv = tk.Canvas(tw, width=300, height=360, bg=PANEL, highlightthickness=0)
        self.cv.pack(pady=6)
        ttk.Label(tw, text="filled = placed, outline = still to build",
                  wraplength=280).pack(anchor="w")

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
        self.draw_cell()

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
        for b in self.btns + [self.seq_btn, self.clr_btn] + self.preset_btns:
            b.configure(state="normal" if enabled else "disabled")

    def send(self, cmd):
        if self.link:
            self.link.send(cmd)
            self.log("> " + cmd)

    def on_button(self, cmd):
        s = self.last_status
        if (cmd == "RESET" and s.get("STATE") == "IDLE"
                and s.get("PHASE") in ("BUILD", "BUILT", "DISASM")):
            if not messagebox.askyesno(
                    "New job",
                    "A job is in progress (%s layers on the tower).\n\n"
                    "RESET starts a NEW job: remove the tower, empty the tray and "
                    "refill both infeeds first.\n\nContinue?" % s.get("LAYERS", "?")):
                return
        self.send(cmd)

    def send_seq(self):
        seq = self.seq_var.get().strip().upper()
        bad = check_seq(seq)
        if bad:
            self.note.configure(text=SEQ_ERRORS[bad])
            return
        if seq[0] == "T":
            self.log("Note: a token at the bottom is less stable than a block")
        self.send("SEQ " + seq)

    def clear_counters(self):
        if messagebox.askyesno("Clear counters",
                               "Set the cycle and part counters in robot memory to zero?"):
            self.send("CLEARCOUNT")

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
                        self.note.configure(text=SEQ_ERRORS.get(
                            reply, "Command refused: " + reply))
                    else:
                        self.note.configure(text="")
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
        if s.get("PHASE") != old.get("PHASE"):
            self.log("Phase: %s" % s.get("PHASE"))
        err = int(s.get("ERR", "0") or 0)
        if err and err != int(old.get("ERR", "0") or 0):
            self.log("Error %d: %s" % (err, ERROR_TEXT.get(err, "see RC+ error list")))
        self.state_lbl.configure(text=state)
        txt = STATE_TEXT.get(state, "")
        if s.get("PHASE") in PHASE_TEXT:
            txt += "\n" + PHASE_TEXT[s["PHASE"]]
        self.state_txt.configure(text=txt)
        for key, widget in self.fields.items():
            widget.configure(text=s.get(key, "-"))
        if "SEQ" in s:
            self.seq_now.configure(text="in use: " + s["SEQ"])
        if s.get("MODE") in ("AUTO", "MANUAL"):
            self.mode_var.set(s["MODE"])
        self.diag.configure(text=(
            "Last error: %d - %s\nAir: %s    Stop requested: %s\n"
            "Transfer in progress (BUSY): %s" % (
                err, ERROR_TEXT.get(err, "see RC+ error list"),
                {"1": "OK", "0": "LOST"}.get(s.get("AIR"), "not monitored"),
                "yes" if s.get("STOPREQ") == "1" else "no",
                "yes" if s.get("BUSY") == "1" else "no")))
        self.draw_cell()
        self.draw_light()

    def draw_cell(self):
        s = self.last_status
        cv = self.cv
        cv.delete("all")
        seq = s.get("SEQ", "")
        layers = int(s.get("LAYERS", "0") or 0)
        busy = s.get("BUSY") == "1"
        phase = s.get("PHASE", "")
        # tower on its base
        cx, base_y, h = 90, 300, 38
        cv.create_text(cx, 14, text="Tower", fill=FG, font=("Segoe UI", 10, "bold"))
        cv.create_rectangle(cx - 60, base_y, cx + 60, base_y + 10, fill="#555", outline="")
        cv.create_text(cx, base_y + 24, text="Stack_Base", fill="#999")
        for i, c in enumerate(seq):
            y1 = base_y - (i + 1) * h
            placed = i < layers
            color = BLOCK_C if c == "B" else TOKEN_C
            moving = busy and ((phase == "BUILD" and i == layers) or
                               (phase == "DISASM" and i == layers - 1))
            fill = color if placed else PANEL
            outline = BLUE if moving and self.blink else (color if not placed else "#111")
            if c == "B":
                cv.create_rectangle(cx - 46, y1 + 2, cx + 46, y1 + h - 2, fill=fill,
                                    outline=outline, width=2, dash=() if placed else (4, 3))
            else:
                cv.create_oval(cx - 40, y1 + 4, cx + 40, y1 + h - 4, fill=fill,
                               outline=outline, width=2, dash=() if placed else (4, 3))
            cv.create_text(cx + 62, y1 + h / 2, text=str(i), fill="#999")
        # tray
        tx = 220
        cv.create_text(tx, 14, text="Tray", fill=FG, font=("Segoe UI", 10, "bold"))
        cv.create_text(tx - 28, 34, text="T", fill="#999")
        cv.create_text(tx + 28, 34, text="B", fill="#999")
        for i in range(3):
            y = 48 + i * 62
            full_t = s.get("TRAYT", "---")[i:i + 1] == "X"
            full_b = s.get("TRAYB", "---")[i:i + 1] == "X"
            cv.create_oval(tx - 50, y, tx - 6, y + 44, outline=FG, width=2,
                           fill=TOKEN_C if full_t else PANEL)
            cv.create_rectangle(tx + 6, y + 2, tx + 50, y + 42, outline=FG, width=2,
                                fill=BLOCK_C if full_b else PANEL)

    def draw_light(self):
        """Same lamp logic as UpdateLamps in Main.prg."""
        s = self.last_status
        state = s.get("STATE")
        g = y = r = False
        if state in ("FAULT", "RECOVER"):
            r = self.blink
        elif state == "RUN":
            g = True
            y = s.get("STOPREQ") == "1"
        elif state == "STEP":
            g = self.blink
        elif state == "IDLE":
            y = True if s.get("MODE") == "AUTO" else self.blink
        for name, on, color in (("green", g, GREEN), ("yellow", y, YELLOW), ("red", r, RED)):
            self.light.itemconfigure(self.lamps[name], fill=color if on else OFF)

    def blink_tick(self):
        self.blink = not self.blink
        if self.link:
            self.draw_light()
            if self.last_status.get("BUSY") == "1":
                self.draw_cell()
        self.root.after(250, self.blink_tick)

    def on_close(self):
        if self.link:
            self.link.close()
        self.root.destroy()


def main():
    ap = argparse.ArgumentParser(description="Task 3C tower operator HMI")
    ap.add_argument("--host", default="192.168.50.3",
                    help="controller IP address (lab Robot 4: 192.168.50.3)")
    ap.add_argument("--port", type=int, default=2001, help="TCP port of #201")
    ap.add_argument("--connect", action="store_true", help="connect at start-up")
    args = ap.parse_args()
    root = tk.Tk()
    app = TowerHmi(root, args.host, args.port)
    if args.connect:
        root.after(200, app.toggle_link)
    root.mainloop()


if __name__ == "__main__":
    main()
