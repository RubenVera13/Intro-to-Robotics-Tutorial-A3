#!/usr/bin/env python3
"""
Task 0 - RC+ Simulator layout generator.

Reads the taught points from an RC+ Points.pts file and writes:
  layout-objects.csv   every layout object of the three task layouts,
                       with size, centre position and rotation (mm, deg)
  layout-top.svg       labelled top view of the cell (scale 1 px = 1 mm)

Re-run it whenever the points are re-taught in the lab or a part is
measured, then copy the new values into the RC+ Simulator:

  python make_layout.py                       # default points file
  python make_layout.py path/to/Points.pts    # re-taught points

Standard library only (Python 3.8+).

Conventions (see layout-spec.md, section 2):
- World frame = robot base frame (Local 0). Z = 0 is the robot base
  mounting plane used by the taught points.
- "centre" is the geometric centre of the object. If the RC+ version in
  use places boxes by another reference (for example the bottom face),
  use the bottom_z column instead of centre_z.
- A taught point is the nozzle TCP touching the TOP face of the part.
"""

import csv
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_PTS = os.path.join(HERE, "..", "..", "task1-pick-and-place", "PickPlace", "Points.pts")

# ---------------------------------------------------------------------------
# Measured / assumed dimensions. MEASURE = placeholder, replace with the
# value measured in the lab and re-run.
# ---------------------------------------------------------------------------
PART_H = 6.0          # token and block thickness (mm), same as TOKEN_H / BLOCK_H
TOKEN_D = 20.0        # MEASURE token diameter (mm)
BLOCK_X = 20.0        # block size along world X in the feeder (W05: 20 x 24 mm)
BLOCK_Y = 24.0        # block size along world Y in the feeder
TRAY_POCKET_DEPTH = 4.0   # MEASURE depth of a tray pocket (mm)
TRAY_T = 10.0         # MEASURE tray plate thickness (mm); sets the table height
TRAY_PITCH_Y = -30.0  # Task 3B (and Task 2 stack base): slot pitch along Y, TRAY_PITCH_Y
# Task 1 (current version, 2026-12-01): slots along X, token row toward -X, block row toward +X
T1_TOKEN_PITCH = (-30.0, 0.0)   # TOKEN_PITCH_X, TOKEN_PITCH_Y
T1_BLOCK_PITCH = (30.0, 0.0)    # BLOCK_PITCH_X, BLOCK_PITCH_Y
TRAY_SLOTS = 3
NOZZLE_D = 8.0        # MEASURE nozzle outer diameter (mm)
NOZZLE_L = 60.0       # MEASURE nozzle length = Tool 1 Z offset (mm)
ROBOT_REACH = 600.0   # MEASURE reach of the robot model in use (mm), drawn only
WALL_T = 4.0          # guide / fixture wall thickness (mm)
CLEAR = 0.5           # clearance between a part and a guide wall (mm)
FEEDER_LEVELS = 10    # tallest feeder stack (Task 2: 10 tokens, 10 blocks)
PART_SEQ = "BTTBTB"   # Task 3B mixed infeed, bottom first (= PART_SEQ in SimTask3)

TABLE_X = (300.0, 700.0)   # work table extent in world X (mm)
TABLE_Y = (-200.0, 300.0)  # work table extent in world Y (mm)
TABLE_T = 20.0


def read_points(path):
    """Return {label: (x, y, z, u)} from an RC+ Points.pts file."""
    text = open(path, encoding="latin-1").read()
    pts = {}
    for block in re.findall(r"Point\d+\s*\{(.*?)\}", text, re.S):
        lab = re.search(r'sLabel="([^"]*)"', block)
        if not lab or not lab.group(1):
            continue
        val = {k: float(re.search(r"\br%s=([-0-9.eE]+)" % k, block).group(1)) for k in "XYZU"}
        pts[lab.group(1)] = (val["X"], val["Y"], val["Z"], val["U"])
    return pts


def build(pts):
    it, ib = pts["Infeed_Token"], pts["Infeed_Block"]
    at, ab = pts["Align_Token"], pts["Align_Block"]
    tt, tb = pts["Tray_Token"], pts["Tray_Block"]

    # Heights derived from the points
    pocket_floor = tt[2] - PART_H                 # part bottom in tray slot 0
    tray_top = pocket_floor + TRAY_POCKET_DEPTH
    table_top = tray_top - TRAY_T                 # tray stands on the table

    objs = []

    def add(tasks, name, kind, sx, sy, sz, cx, cy, cz, rz=0.0, coll="yes", colour="grey", note=""):
        objs.append(dict(tasks=tasks, name=name, type=kind,
                         size_x=round(sx, 2), size_y=round(sy, 2), size_z=round(sz, 2),
                         centre_x=round(cx, 2), centre_y=round(cy, 2), centre_z=round(cz, 2),
                         bottom_z=round(cz - sz / 2, 2), rot_z=round(rz, 2),
                         collision=coll, colour=colour, note=note))

    def pad(tasks, name, kind, sx, sy, top, x, y, note):
        h = top - table_top
        add(tasks, name, kind, sx, sy, h, x, y, table_top + h / 2, colour="dark grey", note=note)

    # Table
    add("1,2,3", "Table", "box", TABLE_X[1] - TABLE_X[0], TABLE_Y[1] - TABLE_Y[0], TABLE_T,
        sum(TABLE_X) / 2, sum(TABLE_Y) / 2, table_top - TABLE_T / 2, colour="light grey",
        note="work plane; top face at table_top")

    # Tray: 2 columns (token, block) x 3 rows, pitch along Y
    xs = [tt[0], tb[0]]
    ys = [tt[1] + TRAY_PITCH_Y * i for i in range(TRAY_SLOTS)] + [tb[1] + TRAY_PITCH_Y * i for i in range(TRAY_SLOTS)]
    margin = 20.0
    x0, x1 = min(xs) - margin, max(xs) + margin
    y0, y1 = min(ys) - margin, max(ys) + margin
    add("2,3", "Tray", "box", x1 - x0, y1 - y0, TRAY_T, (x0 + x1) / 2, (y0 + y1) / 2,
        table_top + TRAY_T / 2, colour="blue",
        note="2 x 3 pockets, pitch Y %.0f; pocket floor Z %.2f" % (TRAY_PITCH_Y, pocket_floor))

    # Task 1 tray: slots along X. With the demo points both rows lie on one
    # line (token slots X 459.7..519.7, block slots X 552.6..612.6), so the
    # object is one long box. Re-run after re-teaching Tray_Token/Tray_Block.
    xs1, ys1 = [], []
    for p0, (px, py) in ((tt, T1_TOKEN_PITCH), (tb, T1_BLOCK_PITCH)):
        for i in range(TRAY_SLOTS):
            xs1.append(p0[0] + px * i)
            ys1.append(p0[1] + py * i)
    x0, x1 = min(xs1) - margin, max(xs1) + margin
    y0, y1 = min(ys1) - margin, max(ys1) + margin
    add("1", "Tray", "box", x1 - x0, y1 - y0, TRAY_T, (x0 + x1) / 2, (y0 + y1) / 2,
        table_top + TRAY_T / 2, colour="blue",
        note="Task 1: 6 pockets along X (token pitch X %.0f, block pitch X %+.0f); pocket floor Z %.2f"
             % (T1_TOKEN_PITCH[0], T1_BLOCK_PITCH[0], pocket_floor))

    # Infeed: the token and block stacks stand only ~25 mm apart (Y), so the
    # feeder is ONE base block carrying both stacks, with a back wall on +X
    # (the far side; the pick retract moves toward -X). Both points have the same Z (11.60 / 11.61 mm).
    base_top = min(it[2], ib[2]) - PART_H
    fy0 = min(it[1] - TOKEN_D / 2, ib[1] - BLOCK_Y / 2) - 8
    fy1 = max(it[1] + TOKEN_D / 2, ib[1] + BLOCK_Y / 2) + 8
    fx0 = min(it[0], ib[0]) - 18
    fx1 = max(it[0] + TOKEN_D / 2, ib[0] + BLOCK_X / 2) + CLEAR + WALL_T
    pad("1,2,3", "Infeed_Base", "box", fx1 - fx0, fy1 - fy0, base_top, (fx0 + fx1) / 2, (fy0 + fy1) / 2,
        "feeder base; top = bottom face of level 0. Task 3B uses the block stack as the mixed infeed")
    wx = max(it[0] + TOKEN_D / 2, ib[0] + BLOCK_X / 2) + CLEAR + WALL_T / 2
    # The back wall is only as tall as the stack of that task (+5 mm), so that
    # the Go moves of Tasks 1 and 3 (CLEAR_Z above the current level) clear it.
    for task, levels in (("1", 3), ("2", FEEDER_LEVELS)):
        h = levels * PART_H + 5.0
        add(task, "Infeed_BackWall", "box", WALL_T, fy1 - fy0, h, wx, (fy0 + fy1) / 2,
            base_top + h / 2, note="back wall on +X, %d levels + 5 mm (Task %s)" % (levels, task))
    # Task 3B: the corner probe (PROBE_DX/DY = +7.5/+9.5) puts the nozzle
    # 1.5 mm past the +X edge of the block, so the mixed feeder has its
    # wall on -Y instead (the pick retract moves to -X/+Y, away from it).
    h = len(PART_SEQ) * PART_H + 5.0
    add("3", "Infeed_WallY", "box", BLOCK_X + 10, WALL_T, h, ib[0],
        ib[1] - BLOCK_Y / 2 - CLEAR - WALL_T / 2, base_top + h / 2,
        note="mixed-feeder wall on -Y, %d levels + 5 mm (Task 3B)" % len(PART_SEQ))

    # Alignment fixture: one base for both pockets (also ~25 mm apart) with
    # the stop walls the parts are pushed against (+X for both, -Y for the block).
    afloor = min(at[2], ab[2]) - PART_H
    ay0 = min(at[1] - TOKEN_D / 2, ab[1] - BLOCK_Y / 2) - CLEAR - WALL_T - 6
    ay1 = max(at[1] + TOKEN_D / 2, ab[1] + BLOCK_Y / 2) + 10
    ax0 = min(at[0], ab[0]) - 20
    awx = max(at[0] + TOKEN_D / 2, ab[0] + BLOCK_X / 2) + CLEAR + WALL_T / 2
    ax1 = awx + WALL_T / 2
    pad("1,2,3", "Align_Base", "box", ax1 - ax0, ay1 - ay0, afloor, (ax0 + ax1) / 2, (ay0 + ay1) / 2,
        "fixture base at the block pocket floor; the token pocket floor is %.1f mm higher (add a %.1f mm insert)"
        % (at[2] - ab[2], at[2] - ab[2]))
    add("1,2,3", "Align_WallX", "box", WALL_T, ay1 - ay0, 10, awx, (ay0 + ay1) / 2, afloor + 5,
        note="stop wall on +X for both parts (push +X 5 mm)")
    add("1,2,3", "Align_Block_WallY", "box", BLOCK_X + 10, WALL_T, 10,
        ab[0], ab[1] - BLOCK_Y / 2 - CLEAR - WALL_T / 2, afloor + 5,
        note="stop wall on -Y for the block (push -Y 5 mm)")

    # Parts in their start positions. Level n top face = point Z + n * PART_H.
    def part(tasks, name, kind, p, level):
        cz = p[2] - PART_H / 2 + level * PART_H
        if kind == "T":
            add(tasks, name, "cylinder", TOKEN_D, TOKEN_D, PART_H, p[0], p[1], cz,
                coll="no", colour="red", note="token, level %d" % level)
        else:
            add(tasks, name, "box", BLOCK_X, BLOCK_Y, PART_H, p[0], p[1], cz,
                coll="no", colour="yellow", note="block, level %d" % level)

    for n in range(3):
        part("1", "T1_Token%d" % (n + 1), "T", it, n)
        part("1", "T1_Block%d" % (n + 1), "B", ib, n)
    for n in range(10):
        part("2", "T2_Token%d" % (n + 1), "T", it, n)
        part("2", "T2_Block%d" % (n + 1), "B", ib, n)
    for n, c in enumerate(PART_SEQ):
        if c in "TB":
            part("3", "T3_L%d_%s" % (n, "Token" if c == "T" else "Block"), c, ib, n)

    # Nozzle (hand)
    add("1,2,3", "Nozzle", "cylinder", NOZZLE_D, NOZZLE_D, NOZZLE_L, 0, 0, -NOZZLE_L / 2,
        coll="yes", colour="black",
        note="attach to the robot flange as the hand; position relative to the flange, tip = Tool 1")

    info = dict(pocket_floor=pocket_floor, tray_top=tray_top, table_top=table_top)
    return objs, info


def write_csv(objs, path):
    with open(path, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(objs[0].keys()))
        w.writeheader()
        w.writerows(objs)


def slots(pts, task):
    """Tray slot centres [(kind, i, x, y)] for a task layout."""
    tt, tb = pts["Tray_Token"], pts["Tray_Block"]
    if task == "1":
        pt, pb = T1_TOKEN_PITCH, T1_BLOCK_PITCH
    else:
        pt = pb = (0.0, TRAY_PITCH_Y)
    out = []
    for i in range(TRAY_SLOTS):
        out.append(("T", i, tt[0] + pt[0] * i, tt[1] + pt[1] * i))
        out.append(("B", i, tb[0] + pb[0] * i, tb[1] + pb[1] * i))
    return out


def write_svg(objs, pts, path, task, title):
    """Top view, world X to the right... rotated so the robot is at the bottom:
    screen x = world Y, screen up = world X (the view from behind the robot)."""
    minx, maxx, miny, maxy = -330.0, 330.0, -60.0, 760.0   # world Y range, world X range

    def sx(wy):
        return -(wy) - minx    # world +Y to the left (right-handed, viewed from above)

    def sy(wx):
        return maxy - wx

    W, H = maxx - minx, maxy - miny
    colours = {"light grey": "#eeeeee", "dark grey": "#9e9e9e", "grey": "#757575", "blue": "#90caf9",
               "red": "#e57373", "yellow": "#fff176", "black": "#212121"}
    out = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.0f %.0f" width="%.0f" height="%.0f" '
           'font-family="Arial, sans-serif">' % (W, H + 40, W, H + 40),
           '<rect width="100%" height="100%" fill="white"/>']
    # reach arc and robot base
    r = ROBOT_REACH
    out.append('<path d="M %.1f %.1f A %.1f %.1f 0 0 1 %.1f %.1f" fill="none" stroke="#bbb" stroke-dasharray="6 4"/>'
               % (sx(r), sy(0), r, r, sx(-r), sy(0)))
    out.append('<text x="%.1f" y="%.1f" font-size="11" fill="#888">reach %.0f mm (MEASURE)</text>'
               % (sx(-r * 0.62) + 4, sy(r * 0.79), r))
    out.append('<circle cx="%.1f" cy="%.1f" r="60" fill="#cfd8dc" stroke="#455a64"/>' % (sx(0), sy(0)))
    out.append('<text x="%.1f" y="%.1f" font-size="13" text-anchor="middle">Robot base (0, 0)</text>' % (sx(0), sy(0) + 4))

    order = ["Table", "Tray"]
    objs = [o for o in objs if task in o["tasks"].split(",")]
    shown = [o for o in objs if o["name"] in order] + \
            [o for o in objs if o["name"] not in order and not o["name"].startswith(("T1_", "T2_", "T3_", "Nozzle"))]
    for o in shown:
        cx, cy = sx(o["centre_y"]), sy(o["centre_x"])
        fill = colours.get(o["colour"], "#ccc")
        if o["type"] == "cylinder":
            out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="#333" stroke-width="0.8"/>'
                       % (cx, cy, o["size_x"] / 2, fill))
        else:
            w, h = o["size_y"], o["size_x"]
            out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#333" stroke-width="0.8"/>'
                       % (cx - w / 2, cy - h / 2, w, h, fill))
    # tray pockets and parts on the feeders
    for kind, i, x, y in slots(pts, task):
        if kind == "T":
            out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="white" stroke="#1565c0"/>'
                       % (sx(y), sy(x), TOKEN_D / 2))
        else:
            out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="white" stroke="#1565c0"/>'
                       % (sx(y) - BLOCK_Y / 2, sy(x) - BLOCK_X / 2, BLOCK_Y, BLOCK_X))
        out.append('<text x="%.1f" y="%.1f" font-size="9" text-anchor="middle">%d</text>' % (sx(y), sy(x) + 3, i))
    it, ib = pts["Infeed_Token"], pts["Infeed_Block"]
    out.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" stroke="#333"/>' % (sx(it[1]), sy(it[0]), TOKEN_D / 2, colours["red"]))
    out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#333"/>'
               % (sx(ib[1]) - BLOCK_Y / 2, sy(ib[0]) - BLOCK_X / 2, BLOCK_Y, BLOCK_X, colours["yellow"]))

    # point markers and labels
    label_pos = {"Infeed_Token": (-150, 60), "Infeed_Block": (14, 60), "Align_Token": (-60, 64),
                 "Align_Block": (-30, 80), "Tray_Token": (-60, 34), "Tray_Block": (-60, -22),
                 "Retract_Safe": (8, 4), "HOME": (8, 4)}
    if task == "1":   # long tray along X: labels beside it
        label_pos.update({"Tray_Token": (30, 4), "Tray_Block": (30, 4)})
    for lab, (dx, dy) in label_pos.items():
        if lab not in pts:
            continue
        x, y = sx(pts[lab][1]), sy(pts[lab][0])
        if not (0 <= x <= W and 0 <= y <= H):
            continue
        out.append('<path d="M %.1f %.1f h -5 h 10 M %.1f %.1f v -5 v 10" stroke="#d32f2f" stroke-width="1.2"/>'
                   % (x, y, x, y))
        out.append('<text x="%.1f" y="%.1f" font-size="11" fill="#b71c1c">%s (%.1f, %.1f)</text>'
                   % (x + dx, y + dy, lab, pts[lab][0], pts[lab][1]))
    # axes
    ox, oy = 20, H - 20
    out.append('<path d="M %d %d v -50 M %d %d h 50" stroke="black" stroke-width="1.5"/>' % (ox, oy, ox, oy))
    out.append('<text x="%d" y="%d" font-size="12">+X</text>' % (ox - 6, oy - 55))
    out.append('<text x="%d" y="%d" font-size="12">-Y</text>' % (ox + 54, oy + 4))
    out.append('<text x="10" y="%.0f" font-size="13">%s, top view (world frame, 1 px = 1 mm), '
               'generated by make_layout.py from Points.pts.</text>' % (H + 12, title))
    out.append('<text x="10" y="%.0f" font-size="13">Grey: feeder and alignment fixture, blue: tray, '
               'red: token, yellow: block, +: taught point.</text>' % (H + 30))
    out.append("</svg>")
    open(path, "w").write("\n".join(out))


def main():
    pts_path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_PTS
    pts = read_points(pts_path)
    objs, info = build(pts)
    write_csv(objs, os.path.join(HERE, "layout-objects.csv"))
    write_svg(objs, pts, os.path.join(HERE, "layout-top.svg"), "3", "Task 2 / Task 3 layout")
    write_svg(objs, pts, os.path.join(HERE, "layout-top-task1.svg"), "1", "Task 1 layout")
    print("Points file : %s" % os.path.relpath(pts_path))
    print("Pocket floor Z %.2f, tray top Z %.2f, table top Z %.2f" %
          (info["pocket_floor"], info["tray_top"], info["table_top"]))
    for lab in ("Infeed_Token", "Infeed_Block", "Align_Token", "Align_Block", "Tray_Token", "Tray_Block"):
        p = pts[lab]
        print("%-13s r = %5.1f mm from the robot axis" % (lab, math.hypot(p[0], p[1])))
    for task in ("1", "3"):
        far = max(math.hypot(x, y) for _, _, x, y in slots(pts, task))
        print("Farthest tray slot, Task %s layout: r = %5.1f mm" % ("1" if task == "1" else "2/3", far))
    print("Wrote %d objects to layout-objects.csv, layout-top.svg and layout-top-task1.svg" % len(objs))


if __name__ == "__main__":
    main()
