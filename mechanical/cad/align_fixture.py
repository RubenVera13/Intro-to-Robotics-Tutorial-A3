"""Alignment fixture for Task 3B: block pocket, token pocket, buffer pocket.

Printed alternative to the official pin-type Alignment Fixture. It keeps the
official 10 mm thickness and the two M6 holes of the 72 x 48 footprint, and
its block and token pockets are centred where the official pins hold the
parts, so Align_Block / Align_Token stay close to their taught values. A
buffer pocket (the "secondary fixture" of the W05 brief, accepts both parts)
is added beyond the official footprint, one pocket pitch further along X.

Frame: official fixture frame, origin at the lower-left corner of the
72 x 48 footprint, bottom face at z = 0, block 20 mm side along X.

Each pocket has a 45 deg lead-in: the part is released just above the pocket
and slides into a defined position and orientation. Pocket depth < PART_H,
so the nozzle never touches the plate.
"""
import cadquery as cq

import params as P
from common import holes, rect_pocket, round_pocket


def build():
    c = P.ALIGN_CLEAR
    t = P.ALIGN_THICK
    depth = P.ALIGN_POCKET_DEPTH
    bx, by = P.OFFICIAL_BLOCK_C
    tx, ty = P.OFFICIAL_TOKEN_C
    ux, uy = tx + (tx - bx), ty          # buffer pocket
    half_x = max(P.BLOCK_W, P.TOKEN_D) / 2 + c + P.ALIGN_LEADIN
    half_y = max(P.BLOCK_L, P.TOKEN_D) / 2 + c + P.ALIGN_LEADIN
    length = ux + half_x + 6.0
    width = P.FIXTURE_FOOT[1]

    plate = (cq.Workplane("XY").center(length / 2, width / 2).rect(length, width).extrude(t)
             .edges("|Z").fillet(4.0).faces(">Z").edges().chamfer(0.5))
    plate = holes(plate, list(P.FIXTURE_HOLES), P.MOUNT_HOLE_D, t)

    blk = rect_pocket(P.BLOCK_W + 2 * c, P.BLOCK_L + 2 * c, P.BLOCK_R + c, depth, P.ALIGN_LEADIN)
    tok = round_pocket(P.TOKEN_D + 2 * c, depth, P.ALIGN_LEADIN)
    plate = plate.cut(blk.translate((bx, by, t))).cut(tok.translate((tx, ty, t)))
    plate = plate.cut(blk.union(tok).translate((ux, uy, t)))

    # Finger slots across each pocket to lift a part out by hand
    finger = (cq.Workplane("XY").workplane(offset=t - depth - 0.01)
              .pushPoints([(bx, by), (tx, ty), (ux, uy)])
              .rect(8, 2 * half_y + 4).extrude(depth + 1))
    plate = plate.cut(finger)

    # Keep pockets and finger slots clear of the mounting holes
    hr = P.MOUNT_HOLE_D / 2 + 1.0
    for hx, hy in P.FIXTURE_HOLES:
        for px, py in ((bx, by), (tx, ty), (ux, uy)):
            dx, dy = abs(hx - px), abs(hy - py)
            in_finger = dx < 4 + hr and dy < half_y + 2 + hr
            in_pocket = (dx < half_x + hr and dy < half_y + hr) if (px, py) != (tx, ty) \
                else (dx * dx + dy * dy) ** 0.5 < half_x + hr
            assert not (in_finger or in_pocket), "mounting hole inside a pocket"
    assert min(by, ty) - half_y - 2 > 0 and max(by, ty) + half_y + 2 < width, "pocket too close to the edge"
    return plate
