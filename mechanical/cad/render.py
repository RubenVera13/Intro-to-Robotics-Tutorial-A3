"""Hidden-line isometric SVG views with Z pointing up.

CadQuery's SVG exporter lets OCCT choose the image X axis, which leaves
tall parts lying on their side. This wrapper supplies an X axis that is
horizontal (Z x view direction), so Z is vertical in the drawing.
"""
import cadquery as cq
from cadquery.occ_impl.exporters import svg as _svg
from OCP.gp import gp_Ax2, gp_Dir

ISO_DIR = (1.0, -1.3, 0.9)


def _ax2_z_up(origin, direction):
    dx, dy = direction.X(), direction.Y()
    norm = (dx * dx + dy * dy) ** 0.5 or 1.0
    xdir = gp_Dir(-dy / norm, dx / norm, 0.0)   # horizontal, perpendicular to the view
    return gp_Ax2(origin, direction, xdir)


def export_iso_svg(part, path):
    opt = {"width": 640, "height": 480, "marginLeft": 30, "marginTop": 30,
           "showAxes": False, "projectionDir": ISO_DIR, "strokeWidth": 0.35,
           "showHidden": True, "hiddenColor": (180, 180, 180)}
    original = _svg.gp_Ax2
    _svg.gp_Ax2 = _ax2_z_up
    try:
        cq.exporters.export(part, path, opt=opt)
    finally:
        _svg.gp_Ax2 = original
