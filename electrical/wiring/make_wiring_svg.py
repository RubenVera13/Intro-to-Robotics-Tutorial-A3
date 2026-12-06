"""Generates task3b_wiring.svg: operator I/O box wiring for the Task 3B cell.

    python make_wiring_svg.py        (stdlib only)

Edit the IN_ROWS / OUT_ROWS tables when the real bit numbers are known, so
the drawing stays identical to the #define values in Sorting/Main.prg.
"""

import os

W, H = 1240, 900
RAIL_P, RAIL_N = "#c62828", "#1565c0"     # +24 V red, 0 V blue
X_RAIL_P, X_RAIL_N = 250, 300              # vertical rails
X_DEV = 430                                # device symbols centre
X_CTRL = 860                               # controller terminal x

# (bit, device, contact type, wire label)
IN_ROWS = [
    ("IN 0", "START  (green push button)", "NO", "BTN_START"),
    ("IN 1", "RESET  (orange push button)", "NO", "BTN_RESET"),
    ("IN 2", "STOP  (red push button)", "NC", "BTN_STOP"),
    ("IN 3", "AUTO / MANUAL  (key selector, closed = AUTO)", "NO", "SEL_AUTO"),
    ("IN 4", "Air pressure switch  (closed = air OK, optional)", "NO", "AIR_OK_IN"),
    ("IN 13", "Vacuum pressure sensor  (PNP, existing)", "PNP", "VAC_IN"),
]
OUT_ROWS = [
    ("OUT 8", "Vacuum solenoid valve  (existing)", "SOL", "VAC_OUT"),
    ("OUT 9", "Stack light GREEN  (24 V LED)", "LAMP", "LAMP_GREEN"),
    ("OUT 10", "Stack light YELLOW  (24 V LED)", "LAMP", "LAMP_YELLOW"),
    ("OUT 11", "Stack light RED  (24 V LED)", "LAMP", "LAMP_RED"),
]

out = []


def add(s):
    out.append(s)


def line(x1, y1, x2, y2, color="#222", w=2, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ""
    add('<line x1="%g" y1="%g" x2="%g" y2="%g" stroke="%s" stroke-width="%g"%s/>'
        % (x1, y1, x2, y2, color, w, d))


def text(x, y, s, size=13, anchor="start", weight="normal", color="#222"):
    s = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    add('<text x="%g" y="%g" font-size="%g" text-anchor="%s" font-weight="%s" '
        'fill="%s">%s</text>' % (x, y, size, anchor, weight, color, s))


def dot(x, y, color="#222"):
    add('<circle cx="%g" cy="%g" r="4" fill="%s"/>' % (x, y, color))


def contact(x, y, kind):
    """Horizontal switch contact between x-30 and x+30 at height y."""
    line(x - 45, y, x - 22, y)
    line(x + 22, y, x + 45, y)
    add('<circle cx="%g" cy="%g" r="3" fill="white" stroke="#222" stroke-width="2"/>' % (x - 22, y))
    add('<circle cx="%g" cy="%g" r="3" fill="white" stroke="#222" stroke-width="2"/>' % (x + 22, y))
    if kind == "NO":
        line(x - 20, y - 2, x + 18, y - 16)
    else:                                   # NC: blade touches, with bar
        line(x - 20, y - 2, x + 24, y + 6)
        line(x + 22, y, x + 22, y + 9)
    text(x, y - 22, kind, 11, "middle", color="#555")


def pnp_sensor(x, y):
    add('<rect x="%g" y="%g" width="56" height="34" fill="#fff" stroke="#222" stroke-width="2"/>'
        % (x - 28, y - 17))
    text(x, y + 5, "PNP", 12, "middle", "bold")
    line(x - 45, y, x - 28, y)
    line(x + 28, y, x + 45, y)
    line(x, y + 17, x, y + 34, RAIL_N, 1.5, "4 3")
    text(x + 6, y + 32, "0 V (brown/blue/black)", 10, color="#555")


def lamp(x, y):
    add('<circle cx="%g" cy="%g" r="15" fill="#fff" stroke="#222" stroke-width="2"/>' % (x, y))
    line(x - 10, y - 10, x + 10, y + 10)
    line(x - 10, y + 10, x + 10, y - 10)
    line(x - 45, y, x - 15, y)
    line(x + 15, y, x + 45, y)


def solenoid(x, y):
    add('<rect x="%g" y="%g" width="40" height="26" fill="#fff" stroke="#222" stroke-width="2"/>'
        % (x - 20, y - 13))
    line(x - 20, y + 13, x + 20, y - 13)
    line(x - 45, y, x - 20, y)
    line(x + 20, y, x + 45, y)
    # flyback diode note
    text(x, y + 30, "flyback diode across coil", 10, "middle", color="#555")


add('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" '
    'font-family="Segoe UI, Arial, sans-serif">' % (W, H, W, H))
add('<rect width="100%" height="100%" fill="white"/>')
text(30, 38, "Task 3B sorting cell: operator I/O box wiring (24 V DC)", 20, weight="bold")
text(30, 60, "Bits must match the #define values in task3b-sorting-by-type/Sorting/Main.prg. "
     "Bit numbers marked PLACEHOLDER in the code: confirm in the I/O Monitor.", 12, color="#555")

# power supply
add('<rect x="40" y="110" width="150" height="110" rx="6" fill="#fafafa" stroke="#222" stroke-width="2"/>')
text(115, 140, "24 V DC PSU", 14, "middle", "bold")
text(115, 160, "(I/O box, >= 1 A)", 11, "middle", color="#555")
text(180, 190, "+24 V", 12, "end", color=RAIL_P)
text(180, 210, "0 V", 12, "end", color=RAIL_N)
line(190, 186, X_RAIL_P, 186, RAIL_P, 3)
line(190, 206, X_RAIL_N, 206, RAIL_N, 3)
add('<rect x="212" y="179" width="22" height="14" fill="#fff" stroke="#222" stroke-width="1.5"/>')
text(223, 176, "F1 1 A", 10, "middle")

y_top = 170
in_y = [y_top + 20 + i * 70 for i in range(len(IN_ROWS))]
out_y0 = in_y[-1] + 120
out_y = [out_y0 + i * 70 for i in range(len(OUT_ROWS))]
y_bot = out_y[-1] + 60

line(X_RAIL_P, min(186, in_y[0]), X_RAIL_P, max(out_y[-1], in_y[-1]), RAIL_P, 3)
line(X_RAIL_N, 206, X_RAIL_N, y_bot, RAIL_N, 3)
text(X_RAIL_P - 6, y_bot + 20, "+24 V", 12, "end", "bold", RAIL_P)
text(X_RAIL_N + 6, y_bot + 20, "0 V", 12, "start", "bold", RAIL_N)

# controller block
cy0, cy1 = y_top - 75, y_bot + 30
add('<rect x="%g" y="%g" width="330" height="%g" rx="8" fill="#f3f6fa" stroke="#222" stroke-width="2.5"/>'
    % (X_CTRL, cy0, cy1 - cy0))
text(X_CTRL + 165, cy0 + 26, "Epson robot controller", 15, "middle", "bold")
text(X_CTRL + 165, cy0 + 44, "Standard I/O connector (RC+ 5)", 12, "middle", color="#555")

# inputs
text(X_RAIL_N + 30, in_y[0] - 38, "INPUTS (switches give +24 V to the input, input common to 0 V)", 13,
     "start", "bold")
for (bit, dev, kind, label), y in zip(IN_ROWS, in_y):
    dot(X_RAIL_P, y, RAIL_P)
    line(X_RAIL_P, y, X_DEV - 45, y, RAIL_P, 2)
    if kind == "PNP":
        pnp_sensor(X_DEV, y)
    else:
        contact(X_DEV, y, kind)
    line(X_DEV + 45, y, X_CTRL, y)
    text(X_DEV + 60, y - 8, dev, 12)
    text(X_DEV + 60, y + 18, label, 11, color="#1b5e20")
    add('<rect x="%g" y="%g" width="14" height="14" fill="#fff" stroke="#222"/>' % (X_CTRL - 7, y - 7))
    text(X_CTRL + 16, y + 5, bit, 13, weight="bold")
    text(X_CTRL + 90, y + 5, "pin: see manual", 11, color="#777")
ycom = in_y[-1] + 50
add('<rect x="%g" y="%g" width="14" height="14" fill="#fff" stroke="#222"/>' % (X_CTRL - 7, ycom - 7))
text(X_CTRL + 16, ycom + 5, "IN COM", 13, weight="bold")
line(X_RAIL_N, ycom, X_CTRL - 7, ycom, RAIL_N, 2)
dot(X_RAIL_N, ycom, RAIL_N)

# outputs
text(X_RAIL_N + 30, out_y[0] - 38, "OUTPUTS (sink type: load from +24 V to the output, output common to 0 V)",
     13, "start", "bold")
for (bit, dev, kind, label), y in zip(OUT_ROWS, out_y):
    dot(X_RAIL_P, y, RAIL_P)
    line(X_RAIL_P, y, X_DEV - 45, y, RAIL_P, 2)
    if kind == "LAMP":
        lamp(X_DEV, y)
    else:
        solenoid(X_DEV, y)
    line(X_DEV + 45, y, X_CTRL, y)
    text(X_DEV + 60, y - 8, dev, 12)
    text(X_DEV + 60, y + 18, label, 11, color="#1b5e20")
    add('<rect x="%g" y="%g" width="14" height="14" fill="#fff" stroke="#222"/>' % (X_CTRL - 7, y - 7))
    text(X_CTRL + 16, y + 5, bit, 13, weight="bold")
    text(X_CTRL + 90, y + 5, "pin: see manual", 11, color="#777")
add('<rect x="%g" y="%g" width="14" height="14" fill="#fff" stroke="#222"/>' % (X_CTRL - 7, y_bot - 7))
text(X_CTRL + 16, y_bot + 5, "OUT COM", 13, weight="bold")
line(X_RAIL_N, y_bot, X_CTRL - 7, y_bot, RAIL_N, 2)
dot(X_RAIL_N, y_bot, RAIL_N)

# E-stop note
ey = cy1 + 40
add('<rect x="40" y="%g" width="1150" height="70" rx="6" fill="#fff4f4" stroke="#c62828" '
    'stroke-width="2" stroke-dasharray="6 4"/>' % ey)
text(60, ey + 26, "EMERGENCY STOP is NOT wired to the standard I/O.", 14, weight="bold", color="#c62828")
text(60, ey + 48, "Use the existing E-stop circuit (teach pendant / EMERGENCY connector, two channels). "
     "The program never reads it; after an E-stop the tray status is restored from robot memory.",
     12, color="#333")
text(60, ey + 64, "If the controller has PNP (source) outputs, connect the loads from the output to 0 V "
     "instead. Check the controller label and manual before wiring.", 12, color="#333")
add('</svg>')

H_REAL = ey + 90
svg = "\n".join(out).replace('height="%d" viewBox="0 0 %d %d"' % (H, W, H),
                             'height="%d" viewBox="0 0 %d %d"' % (H_REAL, W, H_REAL), 1)
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "task3b_wiring.svg")
with open(path, "w", encoding="utf-8") as fh:
    fh.write(svg + "\n")
print("wrote", path)
