"""Mixed infeed magazine for Task 3B (tokens and blocks in one stack).

Drop-in replacement for the official Alignment-Infeed Fixture used as the
infeed: same 72 x 48 x 10 mm base and the same two M6 holes, so it bolts to
the same place on the cell plate. The stack centre lies where the official
pins hold the block, and the bottom part rests on the 10 mm base top as on
the official fixture, so Infeed_Block (INFEED_MIXED) needs little re-teaching.

Frame: official fixture frame, origin at the lower-left corner of the base,
bottom face at z = 0, block 20 mm side along X.

The pocket is the union of the block outline (R4 corners) and the token
circle plus FEED_CLEAR, so both parts drop freely into one stack with a
consistent block orientation. A slot in the -X wall shows the fill level
and gives finger access; a hole under the stack centre makes an empty
bottom level read "no vacuum".
"""
import cadquery as cq

import params as P
from common import holes, rect_pocket

BASE_T = 10.0


def build():
    c = P.FEED_CLEAR
    fw, fl = P.FIXTURE_FOOT
    cx, cy = P.OFFICIAL_BLOCK_C
    pw = max(P.BLOCK_W, P.TOKEN_D) + 2 * c
    pl = max(P.BLOCK_L, P.TOKEN_D) + 2 * c
    ow, ol = pw + 2 * P.FEEDER_WALL, pl + 2 * P.FEEDER_WALL
    stack_h = P.N_LEVELS * P.PART_H + P.FEEDER_EXTRA_H
    top = BASE_T + stack_h

    base = (cq.Workplane("XY").center(fw / 2, fl / 2).rect(fw, fl).extrude(BASE_T)
            .edges("|Z").fillet(4.0).faces(">Z").edges().chamfer(0.5))
    tower = (cq.Workplane("XY").center(cx, cy)
             .sketch().rect(ow, ol).vertices().fillet(P.BLOCK_R + c + P.FEEDER_WALL).finalize()
             .extrude(top))
    body = base.union(tower)
    body = holes(body, list(P.FIXTURE_HOLES), P.MOUNT_HOLE_D, BASE_T)
    for hx, hy in P.FIXTURE_HOLES:   # keep the tower clear of the mounting holes
        assert abs(hx - cx) > ow / 2 + P.MOUNT_HOLE_D / 2 or abs(hy - cy) > ol / 2 + P.MOUNT_HOLE_D / 2, \
            "mounting hole under the magazine wall"

    pocket = (rect_pocket(P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c, P.BLOCK_R + c, stack_h, leadin=1.0)
              .union(cq.Workplane("XY").circle(P.TOKEN_D / 2 + c).extrude(-stack_h))
              .translate((cx, cy, top)))
    body = body.cut(pocket)

    # Inspection / loading window in the -X wall
    win_h = stack_h - 3.0
    window = (cq.Workplane("YZ").workplane(offset=cx - ow / 2 - 1)
              .center(cy, BASE_T + 2.0 + win_h / 2)
              .slot2D(win_h, P.FEEDER_WINDOW_W, angle=90).extrude(P.FEEDER_WALL + 2))
    body = body.cut(window)

    # Floor hole under the stack centre
    body = holes(body, [(cx, cy)], P.FEEDER_FLOOR_HOLE_D, BASE_T)
    return body
