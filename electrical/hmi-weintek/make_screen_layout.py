"""Draws screen_layout.png: the 800 x 480 panel screen with object addresses.

Reference drawing for building the EasyBuilder Pro screen by hand
(README.md section 4). Run: python make_screen_layout.py
"""
from PIL import Image, ImageDraw, ImageFont

W, H, S = 800, 480, 2          # panel pixels, drawing scale
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
img = Image.new("RGB", (W * S, H * S), "#20262e")
d = ImageDraw.Draw(img)


def font(size, bold=False):
    return ImageFont.truetype(FB if bold else F, size * S)


def box(x, y, w, h, fill, text="", tag="", tc="white", size=15, bold=True, outline=None,
        dash=False):
    r = [x * S, y * S, (x + w) * S, (y + h) * S]
    d.rounded_rectangle(r, radius=6 * S, fill=fill, outline=outline, width=2 * S)
    if text:
        d.text(((x + w / 2) * S, (y + h / 2 - (6 if tag else 0)) * S), text, fill=tc,
               font=font(size, bold), anchor="mm")
    if tag:
        d.text(((x + w / 2) * S, (y + h - 9) * S), tag, fill="#ffe27a" if tc == "white"
               else "#7a5c00", font=font(10), anchor="mm")


def label(x, y, text, size=12, fill="#aab4c0", bold=False, anchor="la"):
    d.text((x * S, y * S), text, fill=fill, font=font(size, bold), anchor=anchor)


# title bar
box(0, 0, 800, 44, "#2f3a46")
label(14, 11, "Tower cell - Task 3C", 18, "white", True)
box(330, 7, 120, 30, "#2e7d32", "RUN", "LW-301 word lamp", size=13)
box(458, 7, 96, 30, "#1565c0", "AUTO", "LW-302", size=13)
box(562, 7, 120, 30, "#455a64", "BUILD", "LW-303", size=13)
box(690, 7, 100, 30, "#2e7d32", "COMM OK", "LB-200", size=11)

# tower
label(20, 54, "Tower, bottom first (LW-370..375)", 11)
colors = {0: "#2b323b", 1: "#2b323b", 2: "#2b323b", 3: "#b0bec5", 4: "#ef6c00", 5: "#42a5f5"}
demo = [4, 3, 4, 5, 2, 1]       # B placed, T placed, B placed, in transfer, planned...
names = {0: "", 1: "token (planned)", 2: "block (planned)", 3: "TOKEN", 4: "BLOCK",
         5: "IN TRANSFER"}
for i, st in enumerate(demo):
    y = 380 - i * 50
    out = "#b0bec5" if st == 1 else "#ef6c00" if st == 2 else None
    box(40, y, 200, 42, colors[st], names[st], "LW-%d" % (370 + i),
        tc="#20262e" if st == 3 else "white", size=13, outline=out)
d.line([30 * S, 424 * S, 250 * S, 424 * S], fill="#78909c", width=4 * S)
label(140, 430, "Layers LW-304   Recipe length LW-305", 10, anchor="ma")

# right column: info
label(275, 54, "Tray pockets (word lamps)", 11)
for i in range(3):
    box(275 + i * 52, 72, 46, 34, "#b0bec5" if i < 1 else "#2b323b", "T%d" % i,
        "LW-%d" % (316 + i), tc="#20262e" if i < 1 else "white", size=12)
    box(275 + i * 52, 112, 46, 34, "#ef6c00" if i < 1 else "#2b323b", "B%d" % i,
        "LW-%d" % (319 + i), size=12)
label(440, 54, "Infeed / status memory  numeric displays", 11)
rows = [("Tokens left", "LW-350", "1"), ("Blocks left", "LW-351", "1"),
        ("Cycles", "LW-352 (32-bit)", "4"), ("Parts moved", "LW-354 (32-bit)", "37")]
for i, (t, a, v) in enumerate(rows):
    y = 72 + i * 22
    label(440, y + 2, t, 12, "white")
    label(545, y + 3, a, 9, "#ffe27a")
    box(650, y, 60, 19, "#0d1117", v, size=11)
label(275, 162, "Last error  LW-356 + text lamp LW-357", 11)
box(275, 180, 435, 30, "#0d1117", "0  no error", size=12, bold=False)
label(275, 218, "Last reply  ASCII display LW-400 (20 words)", 11)
box(275, 236, 435, 26, "#0d1117", "OK START", size=12, bold=False)

# recipe
label(275, 272, "Recipe (enabled by LB-201: IDLE + EMPTY)", 11)
box(275, 290, 120, 40, "#eceff1", "BTBTBT", "ASCII in LW-200", tc="#20262e", size=14)
box(402, 290, 76, 40, "#5c6bc0", "SEND", "LB-106", size=13)
for i, (p, b) in enumerate([("BTBTBT", 107), ("BBBTTT", 108), ("BTB", 109), ("BTTB", 110)]):
    box(486 + i * 57, 290, 53, 40, "#3949ab", p, "LB-%d" % b, size=10)

# command buttons
btn = [("START", "#2e7d32", 100), ("STOP", "#c62828", 101), ("RESET", "#ef6c00", 102),
       ("AUTO", "#1565c0", 103), ("MANUAL", "#eceff1", 104), ("CLEAR\nCOUNT", "#546e7a", 105)]
for i, (t, c, b) in enumerate(btn):
    if i == 5:
        continue
    box(275 + i * 88, 345, 82, 64, c, t, "LB-%d" % b, tc="#20262e" if t == "MANUAL" else "white",
        size=16)
box(275 + 5 * 88 - 440 + 440, 418, 82, 44, "#546e7a", "CLR CNT", "LB-105", size=11)
label(275, 420, "All buttons: Set Bit, Set ON (macro clears them).", 10)
label(275, 434, "RESET + CLR CNT: Security > confirmation request.", 10)
label(275, 448, "Buttons disabled when LB-200 = OFF.", 10)

img.save("screen_layout.png")
print("screen_layout.png written")
