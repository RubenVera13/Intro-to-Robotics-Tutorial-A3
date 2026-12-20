"""Draws screen_abcd.png: the second panel screen "Towers ABCD" (800 x 480)
with the address of every object. Reference for building it in EBPro
(README_ABCD.md). Run: python make_screen_abcd.py
"""
from PIL import Image, ImageDraw, ImageFont

W, H, S = 800, 480, 2
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
img = Image.new("RGB", (W * S, H * S), "#20262e")
d = ImageDraw.Draw(img)


def font(size, bold=False):
    return ImageFont.truetype(FB if bold else F, size * S)


def box(x, y, w, h, fill, text="", tag="", tc="white", size=14, bold=True, outline=None):
    d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S], radius=5 * S, fill=fill,
                        outline=outline, width=2 * S)
    if text:
        d.text(((x + w / 2) * S, (y + h / 2 - (6 if tag else 0)) * S), text, fill=tc,
               font=font(size, bold), anchor="mm")
    if tag:
        d.text(((x + w / 2) * S, (y + h - 8) * S), tag,
               fill="#ffe27a" if tc == "white" else "#7a5c00", font=font(9), anchor="mm")


def label(x, y, text, size=11, fill="#aab4c0", bold=False, anchor="la"):
    d.text((x * S, y * S), text, fill=fill, font=font(size, bold), anchor=anchor)


# title bar
box(0, 0, 800, 44, "#2f3a46")
label(12, 11, "Torres ABCD", 18, "white", True)
box(160, 7, 100, 30, "#2e7d32", "RUN", "LW-301", size=12)
box(266, 7, 100, 30, "#455a64", "BUILT", "LW-303", size=12)
box(372, 7, 96, 30, "#2e7d32", "COMM OK", "LB-200", size=11)
box(660, 6, 132, 32, "#546e7a", "< Operacion", "change screen", size=12)

# perimeter (top view): D top-left, C top-right, A bottom-left, B bottom-right
colors = {0: "#2b323b", 1: "#2b323b", 2: "#2b323b", 3: "#b0bec5", 4: "#ef6c00", 5: "#42a5f5"}
names = {0: "", 1: "token", 2: "block", 3: "TOKEN", 4: "BLOCK", 5: "EN TRANSITO"}
demo = {0: [4, 3, 0, 0, 0, 0], 1: [3, 0, 0, 0, 0, 0], 2: [0] * 6, 3: [4, 5, 0, 0, 0, 0]}
recipes = {0: "BT", 1: "T", 2: "", 3: "BB"}
pos = {3: (40, 52), 2: (290, 52), 0: (40, 262), 1: (290, 262)}   # x, y of the top lamp
LW_ASCII = {0: 210, 1: 213, 2: 216, 3: 219}
# dashed perimeter between the corner bases
centres = {c: (x + 50, y + 127) for c, (x, y) in pos.items()}
pts = [centres[0], centres[1], centres[2], centres[3], centres[0]]
for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
    n = 24
    for k in range(0, n, 2):
        a, b = k / n, (k + 1) / n
        d.line([(x1 + (x2 - x1) * a) * S, (y1 + (y2 - y1) * a) * S,
                (x1 + (x2 - x1) * b) * S, (y1 + (y2 - y1) * b) * S], fill="#5c6bc0",
               width=2 * S)
for c, (x, y) in pos.items():
    for j in range(6):
        st = demo[c][j]
        yy = y + (5 - j) * 21
        out = "#b0bec5" if st == 1 else "#ef6c00" if st == 2 else "#3a434e"
        box(x, yy, 100, 19, colors[st], names[st], tc="#20262e" if st == 3 else "white",
            size=9, outline=out)
        label(x + 104, yy + 4, "LW-%d" % (500 + 6 * c + j), 8, "#ffe27a")
    d.line([(x - 6) * S, (y + 127) * S, (x + 106) * S, (y + 127) * S], fill="#78909c",
           width=3 * S)
    label(x, y + 133, "ABCD"[c], 20, "white", True)
    box(x + 24, y + 132, 76, 28, "#eceff1", recipes[c] or " ", "LW-%d" % LW_ASCII[c],
        tc="#20262e", size=13)
    label(x + 104, y + 135, "capas", 9)
    box(x + 104, y + 147, 34, 16, "#0d1117", str(sum(1 for v in demo[c] if v >= 3)),
        size=10)
    label(x + 142, y + 149, "LW-%d" % (380 + c), 8, "#ffe27a")
label(215, 238, "Stack_Base", 9, "#7986cb", anchor="ma")
d.ellipse([211 * S, 226 * S, 219 * S, 234 * S], outline="#7986cb", width=2 * S)

# right column: commands
x0 = 480
label(x0, 52, "Recetas: abajo primero, B / T, vacio = sin torre", 10)
label(x0, 66, "(habilitado por LB-201: IDLE + EMPTY)", 10)
box(x0, 82, 150, 44, "#5c6bc0", "ENVIAR TORRES", "LB-111", size=12)
presets = [("BT,BT,BT,-", 107), ("BT,TB,B,T", 108), ("BTB,-,TBT,-", 109), ("B,T,B,T", 110)]
for i, (t, b) in enumerate(presets):
    box(x0 + 158 + (i % 2) * 77, 82 + (i // 2) * 24, 73, 22, "#3949ab", t, "", size=8)
    label(x0 + 158 + (i % 2) * 77 + 36, 82 + (i // 2) * 24 + 23, "", 7)
label(x0 + 158, 132, "presets LB-107..110", 8, "#ffe27a")

label(x0, 150, "Desarmar (habilitado por LB-202: IDLE + BUILT)", 10)
box(x0, 166, 150, 50, "#ef6c00", "DESARMAR", "LB-112", size=14)
box(x0 + 158, 166, 72, 24, "#00897b", "AUTO ON", "", size=9)
box(x0 + 236, 166, 72, 24, "#455a64", "AUTO OFF", "", size=9)
label(x0 + 158, 192, "LB-113 / LB-114", 8, "#ffe27a")
box(x0 + 158, 202, 150, 18, "#00897b", "auto-desarmar: SI", "", size=9)
label(x0 + 158, 222, "bit lamp LB-203", 8, "#ffe27a")

btn = [("START", "#2e7d32", 100), ("STOP", "#c62828", 101), ("RESET", "#ef6c00", 102)]
for i, (t, c, b) in enumerate(btn):
    box(x0 + i * 104, 240, 98, 52, c, t, "LB-%d" % b, size=15)
label(x0, 296, "START / STOP / RESET: same bits as screen 1 (LB-200 enables)", 9)

label(x0, 316, "Ultima respuesta  ASCII display LW-400 (20 words)", 10)
box(x0, 332, 310, 26, "#0d1117", "OK TOWERS BT/T/-/BB", size=11, bold=False)
label(x0, 366, "Error  LW-356 + texto LW-357", 10)
box(x0, 382, 310, 26, "#0d1117", "0  sin error", size=11, bold=False)
label(x0, 416, "Lamps LW-500..523: 0 vacio (invisible), 1 token plan (borde),", 9)
label(x0, 429, "2 block plan (borde), 3 TOKEN, 4 BLOCK, 5 EN TRANSITO (azul).", 9)
label(x0, 442, "Corner c layer l = LW-500 + 6c + l (abajo = l 0).", 9)
label(x0, 455, "Destino desarme: LB-204 = infeed (opcional).", 9)

img.save("screen_abcd.png")
print("screen_abcd.png written")
