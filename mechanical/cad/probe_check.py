"""Worst-case check of the vacuum corner probe used by Task 3B.

The sorting program lowers the nozzle at (PROBE_DX, PROBE_DY) from the
stack centre: a block must seal the cup there and a token must not touch
it. In the feeder a part can sit anywhere inside its clearance, so the
check uses the worst position of each part:
  * block: shifted away from the probe corner by FEED_CLEAR,
  * token: shifted towards the probe point as far as the pocket allows.

It also evaluates the two-corner variant (probe at two diagonally
opposite corners, block only if BOTH seal), which stays valid when a
small token floats in the block-shaped pocket.
"""
import math

import params as P


def token_float():
    """Half-range of the token centre position in the feeder (x, y)."""
    c = P.FEED_CLEAR
    fx = max(c, (P.BLOCK_W + 2 * c - P.TOKEN_D) / 2)
    fy = max(c, (P.BLOCK_L + 2 * c - P.TOKEN_D) / 2)
    return fx, fy


def report():
    r = P.CUP_D / 2
    c = P.FEED_CLEAR
    # Probe point as far into the corner as the worst-case block allows
    px = P.BLOCK_W / 2 - c - r - P.PROBE_MARGIN
    py = P.BLOCK_L / 2 - c - r - P.PROBE_MARGIN
    fx, fy = token_float()
    need = P.TOKEN_D / 2 + r
    # One corner: token centre clamped towards the probe point
    d1 = math.hypot(px - min(px, fx), py - min(py, fy))
    # Two corners: the token must reach both (px, py) and (-px, -py)
    d2 = math.hypot(px, py)  # best a token can do is sit on the centre line
    lines = [
        "Corner probe check (values from params.py)",
        f"  token D = {P.TOKEN_D} mm, block = {P.BLOCK_W} x {P.BLOCK_L} mm, cup D = {P.CUP_D} mm, "
        f"feeder clearance = {c} mm",
        f"  probe point (block frame) : PROBE_DX = {px:.1f}, PROBE_DY = {py:.1f} mm",
        f"  token centre can float    : +/-{fx:.2f} mm (X), +/-{fy:.2f} mm (Y)",
        f"  required distance token centre -> probe point : > {need:.2f} mm",
        f"  one corner, worst case    : {d1:.2f} mm -> {'OK' if d1 > need else 'FAILS'}",
        f"  two corners (both must seal for BLOCK): token would need to reach both points, "
        f"{d2:.2f} mm from its centre -> {'OK' if d2 > need else 'FAILS'}",
    ]
    if d1 <= need and d2 > need:
        lines.append("  => use the two-corner probe, or the PART_SEQ fallback.")
    elif d2 <= need:
        lines.append("  => the probe cannot separate the parts: use the PART_SEQ fallback.")
    return "\n".join(lines)


if __name__ == "__main__":
    print(report())
