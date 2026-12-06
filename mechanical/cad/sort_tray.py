"""Sorting tray for Task 3B: one token column and one block column.

Frame: origin at the centre of the first token pocket (slot 0) on the
tray top face, Z up. Slot k of a column is at y = -k * TRAY_PITCH, which
matches TRAY_PITCH_Y = -30 mm in Sorting/Main.prg; the block column is
at x = +TRAY_COL_PITCH. Robot points: Tray_Token = token slot 0,
Tray_Block = block slot 0 (re-teach both after mounting the tray).

Pockets are shallow (TRAY_POCKET_DEPTH) with a small lead-in, so the
vacuum tray scan (SCAN_TRAY) can still seal on a part in a pocket.
"""
import cadquery as cq

import params as P
from common import mounting_slots, rect_pocket, round_pocket


def build():
    c = P.TRAY_CLEAR
    depth = P.TRAY_POCKET_DEPTH
    t = P.TRAY_FLOOR + depth
    n = P.TRAY_SLOTS
    xc = P.TRAY_COL_PITCH / 2                     # plate centre in X
    yc = -(n - 1) * P.TRAY_PITCH / 2              # plate centre in Y
    width = P.TRAY_COL_PITCH + max(P.BLOCK_W, P.TOKEN_D) + 2 * c + 16
    length = (n - 1) * P.TRAY_PITCH + max(P.BLOCK_L, P.TOKEN_D) + 2 * c + 16
    slot_x = 2 * P.GRID
    assert slot_x - P.SCREW_CLEAR / 2 - P.SLOT_TRAVEL > width / 2, "mounting tabs overlap the pockets"
    tab_len = 2 * slot_x + P.SCREW_CLEAR + 2 * P.SLOT_TRAVEL + 10

    plate = (cq.Workplane("XY").rect(width, length).extrude(t)
             .union(cq.Workplane("XY").rect(tab_len, 2 * P.GRID + 16).extrude(P.TRAY_FLOOR + 1))
             .edges("|Z").fillet(4.0))
    plate = mounting_slots(plate, [(sx * slot_x, sy * P.GRID) for sx in (-1, 1) for sy in (-1, 1)],
                           t)
    plate = plate.translate((xc, yc, 0))

    for k in range(n):
        y = -k * P.TRAY_PITCH
        plate = plate.cut(round_pocket(P.TOKEN_D + 2 * c, depth, P.TRAY_LEADIN).translate((0, y, t)))
        plate = plate.cut(rect_pocket(P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c, depth, P.TRAY_LEADIN)
                          .translate((P.TRAY_COL_PITCH, y, t)))

    # Column markers: one dimple beside the token column, two beside the block column
    y0 = P.TRAY_PITCH * 0 + max(P.BLOCK_L, P.TOKEN_D) / 2 + 4
    marks = [(0, y0), (P.TRAY_COL_PITCH - 2.5, y0), (P.TRAY_COL_PITCH + 2.5, y0)]
    plate = plate.cut(cq.Workplane("XY").workplane(offset=t - 0.6).pushPoints(marks)
                      .circle(1.2).extrude(1))
    return plate
