#!/usr/bin/env python3
"""
Task 0 - RC+ Simulator layout for Task 3 (tower build and disassembly).

Reads the TowerABCD points and writes
  layout-objects-task3.csv   every object of the Task 3 layout (world frame)
  layout-top-task3.svg       labelled top view (1 px = 1 mm)

  python make_layout_task3.py                     # TowerABCD/Points.pts
  python make_layout_task3.py path/to/Points.pts  # re-taught points

Several TowerABCD points (Stack_Base, Infeed_Token, Infeed_Block,
Tray_Token) are taught in Local 4. They are converted to the robot base
frame with the same Local 4 that SimTask3 defines (SIM_LOCAL4), so the
objects stand where the simulated robot goes. Standard library only.
"""

import csv
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_PTS = os.path.join(HERE, "..", "..", "task3-tower-build-disassembly", "TowerABCD", "Points.pts")

# Local 4 as defined in SimTask3/Main.prg (SIM_LOCAL4): origin and rotation
LOCAL4_ORIGIN = (491.72, -91.90, 72.27)
LOCAL4_ROT = 89.29

PART_H = 6.0
TOKEN_D = 20.0
BLOCK_X, BLOCK_Y = 20.0, 24.0       # block in the feeder (U of Infeed_Block)
LEVELS = 10                          # 10 tokens + 10 blocks in the infeeds
CORNERS = (("TW1 / A", -30.0, -30.0), ("TW2 / B", 30.0, -30.0),
           ("TW3 / C", 30.0, 30.0), ("TW4 / D", -30.0, 30.0))   # CORNER_x_DX/DY, Local 4
MAX_LAYERS = 5
WALL_T = 4.0
CLEAR = 0.5
NOZZLE_D, NOZZLE_L = 8.0, 60.0       # MEASURE
TABLE_X = (300.0, 650.0)
TABLE_Y = (-100.0, 320.0)
TABLE_T = 20.0


def read_points(path):
    """{label: (x, y, z, u)} in the robot base frame."""
    text = open(path, encoding="latin-1").read()
    th = math.radians(LOCAL4_ROT)
    c, s = math.cos(th), math.sin(th)
    pts = {}
    for block in re.findall(r"Point\d+\s*\{(.*?)\}", text, re.S):
        lab = re.search(r'sLabel="([^"]*)"', block)
        if not lab or not lab.group(1):
            continue
        x, y, z, u = (float(re.search(r"\br%s=([-0-9.eE]+)" % k, block).group(1)) for k in "XYZU")
        local = int(re.search(r"nLocal=(\d+)", block).group(1))
        if local == 4:
            ox, oy, oz = LOCAL4_ORIGIN
            x, y, z, u = c * x - s * y + ox, s * x + c * y + oy, z + oz, u + LOCAL4_ROT
        elif local != 0:
            continue
        pts[lab.group(1)] = (x, y, z, u)
    return pts


def corner_xy(sb, dx, dy):
    th = math.radians(LOCAL4_ROT)
    return (sb[0] + math.cos(th) * dx - math.sin(th) * dy,
            sb[1] + math.sin(th) * dx + math.cos(th) * dy)


def build(pts):
    it, ib = pts["Infeed_Token"], pts["Infeed_Block"]
    at, ab = pts["Align_Token"], pts["Align_Block"]
    sb = pts["Stack_Base"]
    table_top = min(sb[2], it[2], ib[2], at[2], ab[2]) - PART_H
    objs = []

    def add(name, kind, sx, sy, sz, cx, cy, cz, coll="yes", colour="grey", note=""):
        objs.append(dict(tasks="3", name=name, type=kind,
                         size_x=round(sx, 2), size_y=round(sy, 2), size_z=round(sz, 2),
                         centre_x=round(cx, 2), centre_y=round(cy, 2), centre_z=round(cz, 2),
                         bottom_z=round(cz - sz / 2, 2), rot_z=0.0,
                         collision=coll, colour=colour, note=note))

    def pad(name, sx, sy, top, x, y, note):
        h = max(top - table_top, 0.5)
        add(name, "box", sx, sy, h, x, y, table_top + h / 2, colour="dark grey", note=note)

    add("Table", "box", TABLE_X[1] - TABLE_X[0], TABLE_Y[1] - TABLE_Y[0], TABLE_T,
        sum(TABLE_X) / 2, sum(TABLE_Y) / 2, table_top - TABLE_T / 2, colour="light grey",
        note="work plane; top face = bottom of the first tower part")

    # Infeed: both stacks on one base, back wall on +X
    base_top = min(it[2], ib[2]) - PART_H
    fy0 = min(it[1] - TOKEN_D / 2, ib[1] - BLOCK_Y / 2) - 8
    fy1 = max(it[1] + TOKEN_D / 2, ib[1] + BLOCK_Y / 2) + 8
    fx0 = min(it[0], ib[0]) - 18
    wx = max(it[0] + TOKEN_D / 2, ib[0] + BLOCK_X / 2) + CLEAR + WALL_T / 2
    pad("Infeed_Base", wx + WALL_T / 2 - fx0, fy1 - fy0, base_top, (fx0 + wx + WALL_T / 2) / 2,
        (fy0 + fy1) / 2, "feeder base; top = bottom face of level 0")
    h = LEVELS * PART_H + 5.0
    add("Infeed_BackWall", "box", WALL_T, fy1 - fy0, h, wx, (fy0 + fy1) / 2, base_top + h / 2,
        note="back wall on +X, %d levels + 5 mm" % LEVELS)

    # Alignment fixture (used when ALIGN_ON_BUILD is on; obstacle otherwise)
    afloor = min(at[2], ab[2]) - PART_H
    ay0 = min(at[1] - TOKEN_D / 2, ab[1] - BLOCK_Y / 2) - 10
    ay1 = max(at[1] + TOKEN_D / 2, ab[1] + BLOCK_Y / 2) + 10
    ax0 = min(at[0], ab[0]) - 20
    ax1 = max(at[0] + TOKEN_D / 2, ab[0] + BLOCK_X / 2) + CLEAR + WALL_T
    pad("Align_Base", ax1 - ax0, ay1 - ay0, afloor, (ax0 + ax1) / 2, (ay0 + ay1) / 2,
        "alignment fixture (not used with the default switches)")

    # Tower area: the four positions around Stack_Base
    for name, dx, dy in CORNERS:
        x, y = corner_xy(sb, dx, dy)
        add("Tower_%s" % name.split()[0], "cylinder", 26, 26, 0.5, x, y, table_top + 0.25,
            coll="no", colour="green", note="%s: tower position, up to %d parts (%.0f mm)"
            % (name, MAX_LAYERS, MAX_LAYERS * PART_H))

    # Parts at the start: full infeeds
    for n in range(LEVELS):
        add("T3_Token%d" % (n + 1), "cylinder", TOKEN_D, TOKEN_D, PART_H, it[0], it[1],
            it[2] - PART_H / 2 + n * PART_H, coll="no", colour="red", note="token, level %d" % n)
        add("T3_Block%d" % (n + 1), "box", BLOCK_X, BLOCK_Y, PART_H, ib[0], ib[1],
            ib[2] - PART_H / 2 + n * PART_H, coll="no", colour="yellow", note="block, level %d" % n)

    add("Nozzle", "cylinder", NOZZLE_D, NOZZLE_D, NOZZLE_L, 0, 0, -NOZZLE_L / 2, colour="black",
        note="attach to the robot flange as the hand; tip = Tool 1")
    return objs, table_top


def write_svg(objs, pts, path):
    minx, maxx, miny, maxy = -330.0, 330.0, -60.0, 760.0

    def sx(wy):
        return -wy - minx

    def sy(wx):
        return maxy - wx

    W, H = maxx - minx, maxy - miny
    col = {"light grey": "#eeeeee", "dark grey": "#9e9e9e", "grey": "#757575", "green": "#a5d6a7",
           "red": "#e57373", "yellow": "#fff176", "black": "#212121"}
    out = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" '
           'font-family="Arial, sans-serif">' % (W, H + 40, W, H + 40),
           '<rect width="100%" height="100%" fill="white"/>',
           '<circle cx="%.1f" cy="%.1f" r="60" fill="#cfd8dc" stroke="#455a64"/>' % (sx(0), sy(0)),
           '<text x="%.1f" y="%.1f" font-size="13" text-anchor="middle">Robot base (0, 0)</text>'
           % (sx(0), sy(0) + 4)]
    for o in objs:
        if o["name"].startswith("T3_") or o["name"] == "Nozzle":
            continue
        cx, cy = sx(o["centre_y"]), sy(o["centre_x"])
        fill = col.get(o["colour"], "#ccc")
        if o["type"] == "cylinder":
            out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="#333" stroke-width="0.8"/>'
                       % (cx, cy, o["size_x"] / 2, fill))
            if o["name"].startswith("Tower_"):
                out.append('<text x="%.1f" y="%.1f" font-size="9" text-anchor="middle">%s</text>'
                           % (cx, cy + 3, o["name"][6:]))
        else:
            w, h = o["size_y"], o["size_x"]
            out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#333" '
                       'stroke-width="0.8"/>' % (cx - w / 2, cy - h / 2, w, h, fill))
    it, ib = pts["Infeed_Token"], pts["Infeed_Block"]
    out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="#333"/>'
               % (sx(it[1]), sy(it[0]), TOKEN_D / 2, col["red"]))
    out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#333"/>'
               % (sx(ib[1]) - BLOCK_Y / 2, sy(ib[0]) - BLOCK_X / 2, BLOCK_Y, BLOCK_X, col["yellow"]))
    labels = {"Infeed_Token": (-40, -26), "Infeed_Block": (20, 36), "Align_Token": (-60, -26),
              "Align_Block": (-60, 30), "Stack_Base": (24, 4), "Retract_Safe": (-40, 34)}
    for lab, (dx, dy) in labels.items():
        if lab not in pts:
            continue
        x, y = sx(pts[lab][1]), sy(pts[lab][0])
        out.append('<path d="M %.1f %.1f h -5 h 10 M %.1f %.1f v -5 v 10" stroke="#d32f2f" stroke-width="1.2"/>'
                   % (x, y, x, y))
        out.append('<text x="%.1f" y="%.1f" font-size="11" fill="#b71c1c">%s (%.1f, %.1f)</text>'
                   % (x + dx, y + dy, lab, pts[lab][0], pts[lab][1]))
    ox, oy = 20, H - 20
    out.append('<path d="M %d %d v -50 M %d %d h 50" stroke="black" stroke-width="1.5"/>' % (ox, oy, ox, oy))
    out.append('<text x="%d" y="%d" font-size="12">+X</text>' % (ox - 6, oy - 55))
    out.append('<text x="%d" y="%d" font-size="12">-Y</text>' % (ox + 54, oy + 4))
    out.append('<text x="10" y="%.0f" font-size="13">Task 3 layout (tower build and disassembly), top view '
               '(world frame, 1 px = 1 mm).</text>' % (H + 12))
    out.append('<text x="10" y="%.0f" font-size="13">Grey: feeder, fixture; green: towers TW1-TW4; '
               'red: token; yellow: block.</text>' % (H + 30))
    out.append("</svg>")
    open(path, "w").write("\n".join(out))


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_PTS
    pts = read_points(path)
    objs, table_top = build(pts)
    with open(os.path.join(HERE, "layout-objects-task3.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(objs[0].keys()))
        w.writeheader()
        w.writerows(objs)
    write_svg(objs, pts, os.path.join(HERE, "layout-top-task3.svg"))
    print("Points file : %s" % os.path.relpath(path))
    print("Table top Z %.2f" % table_top)
    for lab in ("Infeed_Token", "Infeed_Block", "Stack_Base"):
        p = pts[lab]
        print("%-13s (%.1f, %.1f, %.1f)  r = %5.1f mm" % (lab, p[0], p[1], p[2], math.hypot(p[0], p[1])))
    far = max(math.hypot(*corner_xy(pts["Stack_Base"], dx, dy)) for _, dx, dy in CORNERS)
    print("Farthest tower position: r = %5.1f mm" % far)
    print("Wrote %d objects to layout-objects-task3.csv and layout-top-task3.svg" % len(objs))


if __name__ == "__main__":
    main()
