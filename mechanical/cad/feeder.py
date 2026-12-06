"""Mixed infeed magazine for Task 3B (tokens and blocks in one stack).

Frame: origin at the centre of the stack on the pocket floor (level 0
bottom face), Z up, block long side (BLOCK_L) along Y. The robot point
INFEED_MIXED is the centre of the bottom part, i.e. (0, 0, PART_H) here
when the TCP is on the top face of the part.

The pocket is the union of the block rectangle and the token circle, so
both part types drop freely into the same magazine with a consistent
block orientation (a requirement of the corner probe). A notch on the rim
marks the +X/+Y probe corner. A slot on the -X wall shows how many parts
are loaded and gives finger access, and a hole under the stack centre
makes an empty bottom level read "no vacuum" for certain.
"""
import cadquery as cq

import params as P
from common import mounting_slots

FLANGE_T = 5.0


def build():
    c = P.FEED_CLEAR
    pw = max(P.BLOCK_W, P.TOKEN_D) + 2 * c
    pl = max(P.BLOCK_L, P.TOKEN_D) + 2 * c
    ow = pw + 2 * P.FEEDER_WALL
    ol = pl + 2 * P.FEEDER_WALL
    stack_h = P.N_LEVELS * P.PART_H + P.FEEDER_EXTRA_H
    total_h = P.FEEDER_FLOOR + stack_h

    # Body and flange (floor top at z = 0)
    body = (cq.Workplane("XY").workplane(offset=-P.FEEDER_FLOOR)
            .rect(ow, ol).extrude(total_h)
            .edges("|Z").fillet(2.0))
    flange_len = 2 * P.GRID + P.SCREW_CLEAR + 2 * P.SLOT_TRAVEL + 10
    flange = (cq.Workplane("XY").workplane(offset=-P.FEEDER_FLOOR)
              .rect(flange_len, ol).extrude(FLANGE_T)
              .edges("|Z").fillet(3.0))
    body = body.union(flange)
    body = mounting_slots(body.translate((0, 0, P.FEEDER_FLOOR)),
                          [(-P.GRID, 0), (P.GRID, 0)], FLANGE_T).translate((0, 0, -P.FEEDER_FLOOR))

    # Pocket = block rectangle (with corner reliefs) U token circle
    rw, rl = P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c
    pocket = cq.Workplane("XY").rect(rw, rl).extrude(stack_h + 1)
    r = P.CORNER_RELIEF_D / 2
    relief_pts = [(sx * (rw / 2 - r / 2), sy * (rl / 2 - r / 2)) for sx in (-1, 1) for sy in (-1, 1)]
    pocket = pocket.union(cq.Workplane("XY").pushPoints(relief_pts).circle(r).extrude(stack_h + 1))
    pocket = pocket.union(cq.Workplane("XY").circle(P.TOKEN_D / 2 + c).extrude(stack_h + 1))
    body = body.cut(pocket)

    # Loading lead-in at the rim (1 mm x 45 deg)
    lead = 1.0
    rim = (cq.Workplane("XY").workplane(offset=stack_h - lead).rect(rw, rl)
           .workplane(offset=lead + 0.01).rect(rw + 2 * lead, rl + 2 * lead).loft())
    body = body.cut(rim)

    # Inspection / loading window on the -X wall
    win_h = stack_h - 2.0
    window = (cq.Workplane("YZ").workplane(offset=-ow / 2 - 1)
              .center(0, 2.0 + win_h / 2)
              .slot2D(win_h, P.FEEDER_WINDOW_W, angle=90).extrude(P.FEEDER_WALL + 2))
    body = body.cut(window)

    # Floor hole under the stack centre
    body = body.cut(cq.Workplane("XY").workplane(offset=-P.FEEDER_FLOOR - 1)
                    .circle(P.FEEDER_FLOOR_HOLE_D / 2).extrude(P.FEEDER_FLOOR + 2))

    # Probe-corner marker: V notch in the rim at the +X/+Y corner
    notch = (cq.Workplane("XY").workplane(offset=stack_h - 2.0)
             .center(ow / 2, ol / 2).rect(4, 4).extrude(3)
             .rotate((ow / 2, ol / 2, 0), (ow / 2, ol / 2, 1), 45))
    body = body.cut(notch)
    return body
