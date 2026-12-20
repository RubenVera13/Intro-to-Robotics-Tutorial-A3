"""Shared definitions of the Task 3B HMI protocol (see PROTOCOL.md).

The robot controller (SPEL+ task HmiServer, port #201) is the TCP server.
The PC sends one ASCII command per line and receives exactly one reply line.
"""

COMMANDS = ("START", "STOP", "RESET", "AUTO", "MANUAL", "SEQ", "STATUS")
N_LEVELS = 6   # feeder levels, = N_LEVELS in Main.prg

# User error numbers raised by task3-alternatives/sorting-by-type/Sorting/Main.prg
ERROR_TEXT = {
    0: "no error",
    8001: "part lost on the nozzle (vacuum dropped after alignment)",
    8002: "tray column full (part left in the feeder)",
    8003: "compressed air lost (air pressure switch)",
    8004: "vacuum sensor ON with vacuum off (part stuck or sensor fault)",
}

STATE_TEXT = {
    "IDLE": "Ready - waiting for START",
    "RUN": "Running",
    "STEP": "Manual step - waiting for START",
    "FAULT": "FAULT - clear the cell, then RESET",
}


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


def build_status(state, mode, stopreq, fault, level, tokens, blocks, empty,
                 tray_t, tray_b, err, vac, air="NA", seq="BTTBTB"):
    """Build a STATUS line exactly as HmiStatus in Main.prg does."""
    return ("STATUS STATE=%s MODE=%s STOPREQ=%d FAULT=%d LEVEL=%d TOKENS=%d "
            "BLOCKS=%d EMPTY=%d TRAYT=%s TRAYB=%s ERR=%d VAC=%d AIR=%s SEQ=%s" % (
                state, mode, stopreq, fault, level, tokens, blocks, empty,
                tray_t, tray_b, err, vac, air, seq))
