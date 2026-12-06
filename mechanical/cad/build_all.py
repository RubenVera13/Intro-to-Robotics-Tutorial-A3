"""Rebuild every Task 3 printed part from params.py.

Usage (from mechanical/cad):  python build_all.py
Writes ../step/*.step, ../stl/*.stl, ../drawings/*_iso.svg, ../drawings/*_top.svg and
../drawings/probe_check.txt.
"""
import os

import cadquery as cq

import align_fixture
import feeder
import probe_check
import sort_tray
from render import export_iso_svg

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..")

PARTS = {
    "mixed_feeder": feeder.build,
    "align_fixture": align_fixture.build,
    "sort_tray": sort_tray.build,
}

SVG_TOP = {"width": 600, "height": 450, "marginLeft": 20, "marginTop": 20,
           "showAxes": False, "projectionDir": (0, 0, 1), "strokeWidth": 0.4,
           "showHidden": False}


def main():
    for sub in ("step", "stl", "drawings"):
        os.makedirs(os.path.join(OUT, sub), exist_ok=True)
    for name, fn in PARTS.items():
        part = fn()
        solid = part.val()
        assert solid.isValid(), f"{name}: invalid solid"
        bb = solid.BoundingBox()
        cq.exporters.export(part, os.path.join(OUT, "step", f"{name}.step"))
        cq.exporters.export(part, os.path.join(OUT, "stl", f"{name}.stl"),
                            tolerance=0.02, angularTolerance=0.1)
        export_iso_svg(part, os.path.join(OUT, "drawings", f"{name}_iso.svg"))
        cq.exporters.export(part, os.path.join(OUT, "drawings", f"{name}_top.svg"), opt=SVG_TOP)
        print(f"{name:14s} {bb.xlen:6.1f} x {bb.ylen:6.1f} x {bb.zlen:5.1f} mm, "
              f"volume {solid.Volume() / 1000:5.1f} cm3")
    rep = probe_check.report()
    with open(os.path.join(OUT, "drawings", "probe_check.txt"), "w") as f:
        f.write(rep + "\n")
    print(rep)


if __name__ == "__main__":
    main()
