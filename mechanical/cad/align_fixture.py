"""Alignment fixture for Task 3B: token pocket, block pocket, buffer pocket.

Frame: origin at the centre of the block pocket on the plate top face,
Z up, block long side along Y (same as the feeder). Pockets along X:
  x = -ALIGN_PITCH : token pocket   -> robot point Align_Token
  x = 0            : block pocket   -> robot point Align_Block
  x = +ALIGN_PITCH : buffer pocket (block or token), the secondary
                     fixture of the W05 brief, used when a tray column is full

Each pocket has a 45 deg lead-in chamfer: the part is released a little
above the pocket and slides into a defined position, so it is re-picked
at a known centre and orientation. Pocket depth < PART_H keeps the top
face above the plate, so the nozzle never touches the fixture.
"""
import cadquery as cq

import params as P
from common import mounting_slots, rect_pocket, round_pocket


def build():
    c = P.ALIGN_CLEAR
    depth = P.ALIGN_POCKET_DEPTH
    t = P.ALIGN_FLOOR + depth
    pocket_half_l = max(P.BLOCK_L, P.TOKEN_D) / 2 + c + P.ALIGN_LEADIN
    length = 2 * P.ALIGN_PITCH + max(P.BLOCK_W, P.TOKEN_D) + 2 * c + 2 * P.ALIGN_LEADIN + 16
    width = 2 * P.GRID + P.WASHER_D + 4
    # Four slots on the grid at (+/-GRID, +/-GRID), outside the pocket row
    assert P.GRID - P.WASHER_D / 2 > pocket_half_l + 1, "mounting slots collide with the pockets"

    plate = (cq.Workplane("XY").rect(length, width).extrude(t)
             .edges("|Z").fillet(4.0)
             .faces(">Z").edges().chamfer(0.6))
    plate = mounting_slots(plate, [(sx * P.GRID, sy * P.GRID) for sx in (-1, 1) for sy in (-1, 1)], t)

    tok = round_pocket(P.TOKEN_D + 2 * c, depth, P.ALIGN_LEADIN).translate((-P.ALIGN_PITCH, 0, t))
    blk = rect_pocket(P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c, depth, P.ALIGN_LEADIN).translate((0, 0, t))
    buf = (rect_pocket(P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c, depth, P.ALIGN_LEADIN)
           .union(round_pocket(P.TOKEN_D + 2 * c, depth, P.ALIGN_LEADIN))
           .translate((P.ALIGN_PITCH, 0, t)))
    plate = plate.cut(tok).cut(blk).cut(buf)

    # Finger slots across each pocket to lift a part out by hand
    finger = (cq.Workplane("XY").workplane(offset=t - depth - 0.01)
              .pushPoints([(-P.ALIGN_PITCH, 0), (0, 0), (P.ALIGN_PITCH, 0)])
              .rect(8, 2 * pocket_half_l + 6).extrude(depth + 1))
    plate = plate.cut(finger)
    return plate
