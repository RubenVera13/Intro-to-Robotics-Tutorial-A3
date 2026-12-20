"""Generates task3b_wiring.svg: the lab I/O box on the RC180 standard I/O.

    python make_wiring_svg.py        (stdlib only)

Sources: W6/W7 lab slides "I/O Box Introduce" (cable colours), "Remote
Control" (input numbers) and "I/O Bus" (connector pin numbers).
Edit IN_ROWS / OUT_ROWS when the wiring changes, so the drawing stays
identical to the #define values in task3-alternatives/sorting-by-type/Sorting/Main.prg.
"""

import os

W = 1260
RAIL_P, RAIL_N = "#c62828", "#1565c0"     # V+ red (brown wire), V- blue (black wire)
X_RAIL_P, X_RAIL_N = 250, 300
X_DEV = 440
X_CTRL = 880

# (bit, pin, device, cable colour, kind, #define, swatch colour)
IN_ROWS = [
    ("IN 0", 2, "START  (green button)", "green", "NO", "BTN_START", "#2e7d32"),
    ("IN 4", 6, "STOP  (red button)", "red", "NO", "BTN_STOP", "#c62828"),
    ("IN 5", 7, "AUTO  (blue button)", "blue", "NO", "BTN_AUTO", "#1565c0"),
    ("IN 6", 8, "MANUAL  (white button)", "white", "NO", "BTN_MANUAL", "#e0e0e0"),
    ("IN 7", 9, "RESET  (orange button)", "orange", "NO", "BTN_RESET", "#ef6c00"),
    ("IN 13", 24, "Vacuum pressure sensor (existing cell wiring)", "-", "PNP", "VAC_IN", None),
    ("IN 16", 35, "Air pressure switch (optional, not on the box)", "-", "NO", "AIR_OK_IN", None),
]
IN_COMMONS = [("IN COM 0-7", 1), ("IN COM 8-15", 18), ("IN COM 16-23", 34)]
OUT_ROWS = [
    ("OUT 8", 29, "Vacuum solenoid valve (existing cell wiring)", "-", "SOL", "VAC_OUT", None),
    ("OUT 9", 30, "Buzzer of the I/O box", "yellow", "BUZ", "BUZZER_OUT  (PLACEHOLDER)", None),
]
OUT_COMMONS = [("OUT COM 8-15", 33)]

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


def terminal(x, y):
    add('<rect x="%g" y="%g" width="14" height="14" fill="#fff" stroke="#222"/>' % (x - 7, y - 7))


def contact(x, y, swatch):
    line(x - 45, y, x - 22, y)
    line(x + 22, y, x + 45, y)
    for cx in (x - 22, x + 22):
        add('<circle cx="%g" cy="%g" r="3" fill="white" stroke="#222" stroke-width="2"/>' % (cx, y))
    line(x - 20, y - 2, x + 18, y - 16)
    line(x - 1, y - 9, x - 1, y - 22)                  # push-button stem
    line(x - 9, y - 22, x + 7, y - 22, w=3)
    if swatch:
        add('<circle cx="%g" cy="%g" r="9" fill="%s" stroke="#222" stroke-width="1.5"/>'
            % (x - 1, y - 33, swatch))


def pnp_sensor(x, y):
    add('<rect x="%g" y="%g" width="56" height="34" fill="#fff" stroke="#222" stroke-width="2"/>'
        % (x - 28, y - 17))
    text(x, y + 5, "PNP", 12, "middle", "bold")
    line(x - 45, y, x - 28, y)
    line(x + 28, y, x + 45, y)


def buzzer(x, y):
    add('<path d="M %g %g a 15 15 0 0 1 30 0 z" fill="#fff" stroke="#222" stroke-width="2"/>'
        % (x - 15, y + 6))
    line(x - 45, y, x - 15, y)
    line(x + 15, y, x + 45, y)


def solenoid(x, y):
    add('<rect x="%g" y="%g" width="40" height="26" fill="#fff" stroke="#222" stroke-width="2"/>'
        % (x - 20, y - 13))
    line(x - 20, y + 13, x + 20, y - 13)
    line(x - 45, y, x - 20, y)
    line(x + 20, y, x + 45, y)


y_top = 190
in_y = [y_top + i * 72 for i in range(len(IN_ROWS))]
com_y = [in_y[-1] + 55 + i * 34 for i in range(len(IN_COMMONS))]
out_y = [com_y[-1] + 100 + i * 72 for i in range(len(OUT_ROWS))]
ocom_y = [out_y[-1] + 55]
y_bot = ocom_y[-1]

text(30, 38, "Task 3B: lab I/O box on the RC180 standard I/O connector", 20, weight="bold")
text(30, 60, "Input numbers and pins from the W6/W7 lab slides (Remote Control inputs, I/O Bus table). "
     "Control Device must be \"PC\" so that the program, not the controller, reads the buttons.",
     12, color="#555")

# I/O box outline around the five buttons
bx0, by0 = X_RAIL_P - 30, in_y[0] - 62
bx1, by1 = X_DEV + 270, in_y[4] + 26
add('<rect x="%g" y="%g" width="%g" height="%g" rx="10" fill="#fbfbf6" stroke="#8d6e63" '
    'stroke-width="2" stroke-dasharray="8 4"/>' % (bx0, by0, bx1 - bx0, by1 - by0))
text(bx0 + 10, by0 + 18, "Lab I/O box (5 buttons + buzzer); cable: brown V+, black V-",
     12, weight="bold", color="#6d4c41")

# power supply
add('<rect x="30" y="100" width="160" height="70" rx="6" fill="#fafafa" stroke="#222" stroke-width="2"/>')
text(110, 125, "24 V DC", 14, "middle", "bold")
text(110, 143, "(I/O supply, VERIFY source)", 10, "middle", color="#555")
text(184, 160, "V+  V-", 11, "end", color="#555")
line(150, 170, 150, 186, RAIL_P, 3)
line(150, 186, X_RAIL_P, 186, RAIL_P, 3)
line(175, 170, 175, 200, RAIL_N, 3)
line(175, 200, X_RAIL_N, 200, RAIL_N, 3)

line(X_RAIL_P, 186, X_RAIL_P, max(in_y[-1], out_y[-1]), RAIL_P, 3)
line(X_RAIL_N, 200, X_RAIL_N, y_bot, RAIL_N, 3)
text(X_RAIL_P - 6, y_bot + 22, "V+ (brown)", 12, "end", "bold", RAIL_P)
text(X_RAIL_N + 6, y_bot + 22, "V- (black)", 12, "start", "bold", RAIL_N)

cy0, cy1 = y_top - 120, y_bot + 30
add('<rect x="%g" y="%g" width="340" height="%g" rx="8" fill="#f3f6fa" stroke="#222" stroke-width="2.5"/>'
    % (X_CTRL, cy0, cy1 - cy0))
text(X_CTRL + 170, cy0 + 26, "Epson RC180 controller", 15, "middle", "bold")
text(X_CTRL + 170, cy0 + 44, "Standard I/O connector (50 pin)", 12, "middle", color="#555")
text(X_CTRL + 16, cy0 + 72, "signal", 11, "start", "bold", "#555")
text(X_CTRL + 255, cy0 + 72, "pin", 11, "start", "bold", "#555")

for (bit, pin, dev, cable, kind, label, sw), y in zip(IN_ROWS, in_y):
    dot(X_RAIL_P, y, RAIL_P)
    line(X_RAIL_P, y, X_DEV - 45, y, RAIL_P, 2)
    if kind == "PNP":
        pnp_sensor(X_DEV, y)
    else:
        contact(X_DEV, y, sw)
    line(X_DEV + 45, y, X_CTRL - 7, y)
    text(X_DEV + 60, y - 8, dev, 12)
    sub = label if cable == "-" else "%s   (%s wire)" % (label, cable)
    text(X_DEV + 60, y + 18, sub, 11, color="#1b5e20")
    terminal(X_CTRL, y)
    text(X_CTRL + 16, y + 5, bit, 13, weight="bold")
    text(X_CTRL + 255, y + 5, str(pin), 13)
for (name, pin), y in zip(IN_COMMONS, com_y):
    terminal(X_CTRL, y)
    text(X_CTRL + 16, y + 5, name, 13, weight="bold")
    text(X_CTRL + 255, y + 5, str(pin), 13)
    line(X_RAIL_N, y, X_CTRL - 7, y, RAIL_N, 2)
    dot(X_RAIL_N, y, RAIL_N)

text(X_RAIL_N + 30, out_y[0] - 42, "OUTPUTS (sink type assumed: load from V+ to the output; "
     "check the controller label)", 13, "start", "bold")
for (bit, pin, dev, cable, kind, label, sw), y in zip(OUT_ROWS, out_y):
    dot(X_RAIL_P, y, RAIL_P)
    line(X_RAIL_P, y, X_DEV - 45, y, RAIL_P, 2)
    if kind == "BUZ":
        buzzer(X_DEV, y)
    else:
        solenoid(X_DEV, y)
    line(X_DEV + 45, y, X_CTRL - 7, y)
    text(X_DEV + 60, y - 8, dev, 12)
    sub = label if cable == "-" else "%s   (%s wire)" % (label, cable)
    text(X_DEV + 60, y + 18, sub, 11, color="#1b5e20")
    terminal(X_CTRL, y)
    text(X_CTRL + 16, y + 5, bit, 13, weight="bold")
    text(X_CTRL + 255, y + 5, str(pin), 13)
for (name, pin), y in zip(OUT_COMMONS, ocom_y):
    terminal(X_CTRL, y)
    text(X_CTRL + 16, y + 5, name, 13, weight="bold")
    text(X_CTRL + 255, y + 5, str(pin), 13)
    line(X_RAIL_N, y, X_CTRL - 7, y, RAIL_N, 2)
    dot(X_RAIL_N, y, RAIL_N)

ey = cy1 + 40
add('<rect x="30" y="%g" width="1190" height="92" rx="6" fill="#fff4f4" stroke="#c62828" '
    'stroke-width="2" stroke-dasharray="6 4"/>' % ey)
text(50, ey + 24, "EMERGENCY STOP is NOT on the I/O box and NOT on the standard I/O.", 14,
     weight="bold", color="#c62828")
text(50, ey + 45, "Use the existing E-stop circuit (teach pendant / EMERGENCY connector). "
     "After an E-stop the tray status is restored from robot memory.", 12, color="#333")
text(50, ey + 63, "Inputs 0-7 are also the Remote Control inputs (Start, SelProg1-4, Stop, Pause, Continue, "
     "Reset): with Control Device = Remote I/O the controller acts on them itself.", 12, color="#333")
text(50, ey + 81, "Button polarity (signal wire = V+ when pressed), the box supply and the buzzer output bit: "
     "confirm in the I/O Monitor before the first run.", 12, color="#333")

height = ey + 110
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" '
       'font-family="Segoe UI, Arial, sans-serif">' % (W, height, W, height),
       '<rect width="100%" height="100%" fill="white"/>'] + out + ['</svg>']
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "task3b_wiring.svg")
with open(path, "w", encoding="utf-8") as fh:
    fh.write("\n".join(svg) + "\n")
print("wrote", path)
