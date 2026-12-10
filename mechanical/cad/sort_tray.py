"""Sorting tray for Task 3B: printed copy of the official "Part Rack".

110 x 60 x 10 mm plate with one row of three token pockets (Ø20) and one row
of three block pockets (24 x 20 mm, R4), slot pitch 30 mm, rows 30 mm apart,
and two M6 holes on the centre line 100 mm apart, all as in the Part Rack
drawing. The slot pitch matches TOKEN_PITCH_X = -30 / BLOCK_PITCH_X = +30 mm in Sorting/Main.prg.
Use it as the second tray (for example the 30 deg tray of the W05 brief) or
as a spare.

Frame: origin at the plate centre, bottom face at z = 0. Token row at
y = +TRAY_ROW_PITCH/2, block row at y = -TRAY_ROW_PITCH/2 (block 24 mm side
along X), slots at x = -30, 0, +30. Slot 0 of each row is at x = -30.
"""
import cadquery as cq

import params as P
from common import holes, rect_pocket, round_pocket


def build():
    c = P.TRAY_CLEAR
    t = P.TRAY_THICK
    depth = P.TRAY_POCKET_DEPTH
    w, l = P.RACK_FOOT
    n = P.TRAY_SLOTS
    xs = [(k - (n - 1) / 2) * P.TRAY_PITCH for k in range(n)]
    yt, yb = P.TRAY_ROW_PITCH / 2, -P.TRAY_ROW_PITCH / 2

    plate = (cq.Workplane("XY").rect(w, l).extrude(t)
             .edges("|Z").fillet(4.0).faces(">Z").edges().chamfer(0.5))
    plate = holes(plate, [(-P.RACK_HOLE_PITCH / 2, 0), (P.RACK_HOLE_PITCH / 2, 0)], P.MOUNT_HOLE_D, t)

    tok = round_pocket(P.TOKEN_D + 2 * c, depth, P.TRAY_LEADIN)
    blk = rect_pocket(P.BLOCK_L + 2 * c, P.BLOCK_W + 2 * c, P.BLOCK_R + c, depth, P.TRAY_LEADIN)
    for x in xs:
        plate = plate.cut(tok.translate((x, yt, t))).cut(blk.translate((x, yb, t)))
    plate = holes(plate, [(x, y) for x in xs for y in (yt, yb)], P.TRAY_HOLE_D, t)
    return plate
