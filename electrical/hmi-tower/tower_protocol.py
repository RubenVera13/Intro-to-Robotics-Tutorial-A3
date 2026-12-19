"""Shared definitions of the Task 3C tower HMI protocol (see PROTOCOL.md).

The robot controller (SPEL+ task HmiServer in
task3c-tower-disassembly/Tower/Main.prg, port #201) is the TCP server.
The PC sends one ASCII command per line and receives exactly one reply line.
"""

COMMANDS = ("START", "STOP", "RESET", "AUTO", "MANUAL", "CLEARCOUNT", "SEQ", "STATUS")
MAX_LAYERS = 6      # = MAX_LAYERS in Main.prg (tray: 3 token + 3 block pockets)
N_TOKENS = 3        # = N_TOKENS in Main.prg
N_BLOCKS = 3        # = N_BLOCKS in Main.prg
TRAY_SLOTS = 3

# User error numbers raised by task3c-tower-disassembly/Tower/Main.prg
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
