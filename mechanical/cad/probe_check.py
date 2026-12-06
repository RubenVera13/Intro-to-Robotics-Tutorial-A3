"""Worst-case check of the vacuum corner probe used by Task 3B.

The sorting program lowers the nozzle at (PROBE_DX, PROBE_DY) from the
stack centre: a block must seal the cup there and a token must not touch
it. The check uses the real part geometry (block corner radius and top
chamfer from the official drawings) and the worst position of each part
inside the feeder clearance:
  * the cup must lie completely on the FLAT top of the block for every
    block position (block shifted by +/- FEED_CLEAR, plus PROBE_MARGIN),
  * the cup must miss the token for every token position the pocket allows.

Two strategies are searched over a grid of probe points:
  1. one probe point,
  2. two opposite probe points (P and -P), BLOCK only if both seal.
"""
import math

import params as P


def _in_rounded_rect(x, y, a, b, rho):
    """Point inside a rounded rectangle with half sizes a, b and corner radius rho."""
    if a <= 0 or b <= 0:
        return False
    x, y = abs(x), abs(y)
    if x > a or y > b:
        return False
    cx, cy = a - rho, b - rho
    if x > cx and y > cy:
        return math.hypot(x - cx, y - cy) <= rho
    return True


def token_float():
    """Half-range of the token centre position in the feeder (x, y)."""
    c = P.FEED_CLEAR
    fx = max(c, (P.BLOCK_W + 2 * c - P.TOKEN_D) / 2)
    fy = max(c, (P.BLOCK_L + 2 * c - P.TOKEN_D) / 2)
    return fx, fy


def _token_dist(px, py, fx, fy):
    """Smallest distance from (px, py) to any possible token centre."""
    return math.hypot(max(0.0, abs(px) - fx), max(0.0, abs(py) - fy))


def _token_dist_pair(px, py, fx, fy, n=41):
    """min over token positions of max(dist to P, dist to -P)."""
    best = float("inf")
    for i in range(n):
        tx = -fx + 2 * fx * i / (n - 1)
        for j in range(n):
            ty = -fy + 2 * fy * j / (n - 1)
            d = max(math.hypot(px - tx, py - ty), math.hypot(px + tx, py + ty))
            best = min(best, d)
    return best


def search(cup_d=None):
    r = (cup_d if cup_d is not None else P.CUP_D) / 2
    shrink = P.FEED_CLEAR + P.PROBE_MARGIN + r
    a = P.BLOCK_W / 2 - P.PART_CHAMFER - shrink
    b = P.BLOCK_L / 2 - P.PART_CHAMFER - shrink
    rho = max(0.0, P.BLOCK_R - P.PART_CHAMFER - shrink)
    need = P.TOKEN_D / 2 + r
    fx, fy = token_float()
    best1 = best2 = (-float("inf"), None)
    step = 0.1
    nx, ny = int(max(a, 0) / step) + 1, int(max(b, 0) / step) + 1
    for i in range(nx):
        for j in range(ny):
            x, y = i * step, j * step
            if not _in_rounded_rect(x, y, a, b, rho):
                continue
            m1 = _token_dist(x, y, fx, fy) - need
            if m1 > best1[0]:
                best1 = (m1, (x, y))
    # two-point search on a 0.2 mm grid (slower inner loop)
    for i in range(0, nx, 2):
        for j in range(0, ny, 2):
            x, y = i * step, j * step
            if not _in_rounded_rect(x, y, a, b, rho):
                continue
            m2 = _token_dist_pair(x, y, fx, fy, 21) - need
            if m2 > best2[0]:
                best2 = (m2, (x, y))
    return {"r": r, "need": need, "float": (fx, fy), "region": (a, b, rho),
            "one": best1, "two": best2}


def report():
    res = search()
    fx, fy = res["float"]
    a, b, _ = res["region"]
    lines = [
        "Corner probe check (values from params.py)",
        f"  token D = {P.TOKEN_D} mm; block = {P.BLOCK_W} x {P.BLOCK_L} mm, corner R{P.BLOCK_R}, "
        f"top chamfer C{P.PART_CHAMFER}; cup D = {P.CUP_D} mm; feeder clearance = {P.FEED_CLEAR} mm",
        f"  token centre can float in the feeder: +/-{fx:.2f} mm (X), +/-{fy:.2f} mm (Y)",
    ]
    if a <= 0 or b <= 0:
        lines.append("  the cup does not fit on the flat top of the block with this clearance")
    for key, name in (("one", "one probe point"), ("two", "two opposite points, both must seal")):
        m, pt = res[key]
        if pt is None:
            lines.append(f"  {name:38s}: no valid probe point")
            continue
        verdict = "OK" if m > 0 else "FAILS"
        lines.append(f"  {name:38s}: best point ({pt[0]:.1f}, {pt[1]:.1f}) mm, "
                     f"margin {m:+.2f} mm -> {verdict}")
    lines.append("  Sensitivity to the cup diameter (best margin, one / two points):")
    for d in (1.0, 2.0, 3.0, 4.0):
        s = search(d)
        lines.append(f"    cup D {d:.0f} mm: {s['one'][0]:+.2f} / {s['two'][0]:+.2f} mm")
    if res["one"][0] <= 0 and res["two"][0] <= 0:
        lines.append("  => the vacuum probe cannot separate tokens and blocks in a shared feeder:")
        lines.append("     use the PART_SEQ fallback (#define ID_BY_SEQUENCE).")
    return "\n".join(lines)


if __name__ == "__main__":
    print(report())
