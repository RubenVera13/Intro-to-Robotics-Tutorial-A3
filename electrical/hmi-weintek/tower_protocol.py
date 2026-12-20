"""Shared definitions of the Task 3C tower HMI protocol (see TOWER_PROTOCOL.md).

The robot controller (SPEL+ task HmiServer in
task3-tower-build-disassembly/Tower/Main.prg, port #201) is the TCP server.
The PC sends one ASCII command per line and receives exactly one reply line.
"""

COMMANDS = ("START", "STOP", "RESET", "AUTO", "MANUAL", "CLEARCOUNT", "SEQ", "STATUS", "PANEL")
MAX_LAYERS = 6      # = MAX_LAYERS in Main.prg (tray: 3 token + 3 block pockets)
N_TOKENS = 3        # = N_TOKENS in Main.prg
N_BLOCKS = 3        # = N_BLOCKS in Main.prg
TRAY_SLOTS = 3

# User error numbers raised by task3-tower-build-disassembly/Tower/Main.prg
ERROR_TEXT = {
    0: "no error",
    8002: "tray column full (part left on the tower)",
    8003: "compressed air lost (air pressure switch)",
    8005: "infeed empty for the part the recipe needs",
    8006: "recipe not valid for the parts left",
    8008: "preserved status not consistent - clear the cell, RESET",
}

STATE_TEXT = {
    "IDLE": "Ready - waiting for START",
    "RUN": "Running",
    "STEP": "Manual step - waiting for START",
    "FAULT": "FAULT - clear the cause, then RESET",
    "RECOVER": "Interrupted transfer - put the part back, then RESET",
}

PHASE_TEXT = {
    "EMPTY": "No tower - recipe can be changed",
    "BUILD": "Building the tower",
    "BUILT": "Tower complete",
    "DISASM": "Taking the tower apart",
    "DONE": "Job done - empty tray, refill infeeds, RESET",
}

SEQ_ERRORS = {
    "ERR SEQ_LENGTH": "Recipe must have 1 to %d parts" % MAX_LAYERS,
    "ERR SEQ_CHAR": "Recipe may contain only B and T",
    "ERR SEQ_TOKENS": "More tokens than the infeed / tray allow (max %d)" % N_TOKENS,
    "ERR SEQ_BLOCKS": "More blocks than the infeed / tray allow (max %d)" % N_BLOCKS,
    "ERR BUSY": "Recipe can only change while idle with no tower (RESET first)",
}


def check_seq(seq, tok_left=N_TOKENS, blk_left=N_BLOCKS,
              tok_free=TRAY_SLOTS, blk_free=TRAY_SLOTS):
    """Same rules as CheckSeq in Main.prg. Returns None or the ERR reply."""
    seq = seq.strip().upper()
    if not 1 <= len(seq) <= MAX_LAYERS:
        return "ERR SEQ_LENGTH"
    if any(c not in "BT" for c in seq):
        return "ERR SEQ_CHAR"
    if seq.count("T") > min(tok_left, tok_free):
        return "ERR SEQ_TOKENS"
    if seq.count("B") > min(blk_left, blk_free):
        return "ERR SEQ_BLOCKS"
    return None


def parse_status(line):
    """Parse 'STATUS KEY=VAL KEY=VAL ...' into a dict of strings.

    Raises ValueError when the line is not a STATUS reply.
    """
    parts = line.strip().split()
    if not parts or parts[0] != "STATUS":
        raise ValueError("not a STATUS reply: %r" % line)
    status = {}
    for item in parts[1:]:
        key, sep, value = item.partition("=")
        if sep:
            status[key.upper()] = value
    return status


def build_status(state, mode, phase, layers, seq, tok_left, blk_left,
                 tray_t, tray_b, cycles, parts, stopreq, fault, busy, err, air="NA"):
    """Build a STATUS line exactly as HmiStatus in Main.prg does."""
    return ("STATUS STATE=%s MODE=%s PHASE=%s LAYERS=%d SEQ=%s TOKLEFT=%d BLKLEFT=%d "
            "TRAYT=%s TRAYB=%s CYCLES=%d PARTS=%d STOPREQ=%d FAULT=%d BUSY=%d ERR=%d AIR=%s" % (
                state, mode, phase, layers, seq, tok_left, blk_left, tray_t, tray_b,
                cycles, parts, stopreq, fault, busy, err, air))


# ---- PANEL reply: fixed-width digits for the Weintek panel (../hmi-weintek/)
PANEL_STATES = ("IDLE", "RUN", "STEP", "FAULT", "RECOVER")
PANEL_PHASES = ("EMPTY", "BUILD", "BUILT", "DISASM", "DONE")
PANEL_LEN = 42      # characters without CR LF


def _num(v, w):
    return str(max(0, min(int(v), 10 ** w - 1))).zfill(w)


def build_panel(state, auto, phase, layers, seq, tok_left, blk_left, tray_t, tray_b,
                cycles, parts, stopreq, fault, busy, step_layer, err, air=2):
    """Build a PANEL line exactly as HmiPanel in Main.prg does.

    tray_t / tray_b: lists of 0/1 per pocket. air: 0, 1 or 2 (no switch).
    """
    codes = [2 if c == "B" else 1 for c in seq] + [0] * (MAX_LAYERS - len(seq))
    s = "P" + _num(PANEL_STATES.index(state), 1) + _num(int(auto), 1)
    s += _num(PANEL_PHASES.index(phase), 1) + _num(layers, 1) + _num(len(seq), 1)
    s += "".join(_num(c, 1) for c in codes)
    s += _num(tok_left, 2) + _num(blk_left, 2)
    s += "".join(_num(x, 1) for x in tray_t) + "".join(_num(x, 1) for x in tray_b)
    s += _num(cycles, 5) + _num(parts, 5)
    s += _num(stopreq, 1) + _num(fault, 1) + _num(busy, 1) + _num(step_layer, 1)
    s += _num(err, 5) + _num(air, 1)
    assert len(s) == PANEL_LEN, s
    return s


def parse_panel(line):
    """Decode a PANEL line the way the Weintek macro does (by position)."""
    line = line.strip()
    if len(line) != PANEL_LEN or line[0] != "P" or not line[1:].isdigit():
        raise ValueError("not a PANEL line: %r" % line)
    d = [int(c) for c in line[1:]]
    d = [None] + d          # index = character position
    n = lambda a, b: int(line[a:b + 1])
    return {
        "state": PANEL_STATES[d[1]], "auto": d[2], "phase": PANEL_PHASES[d[3]],
        "layers": d[4], "seq_len": d[5], "seq": d[6:12],
        "tok_left": n(12, 13), "blk_left": n(14, 15),
        "tray_t": d[16:19], "tray_b": d[19:22],
        "cycles": n(22, 26), "parts": n(27, 31),
        "stopreq": d[32], "fault": d[33], "busy": d[34], "step_layer": d[35],
        "err": n(36, 40), "air": d[41],
    }
