"""Helper geometry shared by the part scripts."""
import cadquery as cq

import params as P


def rect_pocket(w, l, depth, leadin=0.0, relief_d=P.CORNER_RELIEF_D):
    """Solid to subtract: w x l pocket, corner relief holes, optional lead-in chamfer.

    The solid's top face lies at z = 0 and it extends down to -depth.
    """
    body = cq.Workplane("XY").rect(w, l).extrude(-depth)
    if relief_d > 0:
        pts = [(sx * (w / 2 - relief_d / 4), sy * (l / 2 - relief_d / 4))
               for sx in (-1, 1) for sy in (-1, 1)]
        body = body.union(cq.Workplane("XY").pushPoints(pts).circle(relief_d / 2).extrude(-depth))
    if leadin > 0:
        body = body.union(
            cq.Workplane("XY").workplane(offset=-leadin).rect(w, l)
            .workplane(offset=leadin).rect(w + 2 * leadin, l + 2 * leadin).loft()
        )
    return body


def round_pocket(d, depth, leadin=0.0):
    """Solid to subtract: round pocket of diameter d with optional 45 deg lead-in."""
    body = cq.Workplane("XY").circle(d / 2).extrude(-depth)
    if leadin > 0:
        body = body.union(
            cq.Workplane("XY").workplane(offset=-leadin).circle(d / 2)
            .workplane(offset=leadin).circle(d / 2 + leadin).loft()
        )
    return body


def mounting_slots(plate, pts, thickness):
    """Cut through slots (along X) for M6 screws at the given points.

    Slots allow +/- SLOT_TRAVEL of adjustment when aligning the part
    to the robot; use a washer under the screw head.
    """
    length = 2 * P.SLOT_TRAVEL
    cut = (cq.Workplane("XY").pushPoints(pts)
           .slot2D(length + P.SCREW_CLEAR, P.SCREW_CLEAR).extrude(thickness))
    return plate.cut(cut)
