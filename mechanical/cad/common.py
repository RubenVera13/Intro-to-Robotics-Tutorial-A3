"""Helper geometry shared by the part scripts."""
import cadquery as cq


def rect_pocket(w, l, r, depth, leadin=0.0):
    """Solid to subtract: w x l pocket with plan corner radius r and optional
    45 deg lead-in chamfer. Top face at z = 0, extends down to -depth."""
    def rr(wp, ww, ll, rad):
        return wp.sketch().rect(ww, ll).vertices().fillet(rad).finalize()

    body = rr(cq.Workplane("XY"), w, l, r).extrude(-depth)
    if leadin > 0:
        lead = (rr(cq.Workplane("XY").workplane(offset=-leadin), w, l, r)
                .extrude(leadin + 0.01, taper=-45))
        body = body.union(lead)
    return body


def round_pocket(d, depth, leadin=0.0):
    """Solid to subtract: round pocket of diameter d with optional 45 deg lead-in."""
    body = cq.Workplane("XY").circle(d / 2).extrude(-depth)
    if leadin > 0:
        body = body.union(
            cq.Workplane("XY").workplane(offset=-leadin).circle(d / 2)
            .extrude(leadin + 0.01, taper=-45)
        )
    return body


def holes(part, pts, d, height):
    """Vertical through holes of diameter d at the given XY points."""
    return part.cut(cq.Workplane("XY").workplane(offset=-1).pushPoints(pts)
                    .circle(d / 2).extrude(height + 2))
