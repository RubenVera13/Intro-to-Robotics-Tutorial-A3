# Task 1: Pick and place

Project: [`PickPlace/`](PickPlace/) (open `PickPlace.sprj` in RC+ 5).

## Flow
For each token (then each block), starting from the top of the infeed stack:
1. **Pick**: approach `CLEAR_Z` above the current stack level, move down, vacuum on, retract.
2. **Align**: release the part in the alignment fixture, push it 5 mm against the fixture walls with the nozzle, pick it again at the reference position.
3. **Place**: place it in the tray slot `n`, offset from `Tray_Token`/`Tray_Block` by the tray pitch vector. The program computes that vector from two taught points per row, `(last slot − slot 0) / (N − 1)`, so the tray can sit at **any angle**: `Tray_Token` → `P8` for the tokens, `Tray_Block` → `P12` for the blocks. Before moving, it prints both pitch vectors and stops if either spacing differs from 30 mm (`TRAY_PITCH`) by more than 3 mm (`PITCH_TOL`), which catches a mis-taught point.

> **Tray position at the exam (any orientation):** with Tool 1 active, teach four points in Robot Manager > Jog & Teach, then run. No code changes are needed.
> 1. `Tray_Token` (P6) on token slot 0 and `P8` on the last token slot (slot 2).
> 2. `Tray_Block` (P7) on block slot 0 and `P12` on the last block slot (slot 2).
> 3. If the tray is rotated, jog U on slot 0 until the part edges are parallel to the pocket. Every slot of the row reuses the U and Z of slot 0.
> 4. Check the printed pitches (≈ 30 mm each), then do the first run at `Power Low`.
>
> Keep every pocket within about 560 mm of the robot axis; see the [reach check](../docs/workcell-setup.md#reach-check-c3-a600s). For the 2026-12-10 layout, `P8` = (427.257, 153.506, 3.596) and `P12` = (487.014, 182.372, 2.953), with the same U/V/W as slot 0.
>
> `P8` and `P12` are not in the committed `Points.pts` (RC+ keeps a checksum in that file, so it is not edited by hand). Until they are taught, the program prints the pitch warning and stops before moving.

Infeed level `n` is at `Infeed_* +Z(n × part height)`; level 0 is the taught (bottom) point.

## Changes from the course demo
- Settings collected as `#define` constants at the top of the file.
- Stack level passed as a function parameter instead of shared global counters.
- Number of parts is explicit (`N_TOKENS = 3`). The demo's `Tokens = 2` with `For … To 0` also picked 3 parts, but less clearly.

## Test results
**2026-12-10, Epson C3-A600S / RC180:** 3 tokens and 3 blocks placed on the real robot with the current `Main.prg`. Lab values: `VAC_SETTLE` 0.8 s, `TOKEN_H` / `BLOCK_H` 6 mm, `Speed 100`, `SpeedS 2000`, `AccelS 15000` (5000 during the token alignment push), pick 1 mm below the nominal infeed level. At that time the tray offsets were fixed `#define` pitches (−30 / +30 mm along X); since 2026-12-14 they are computed from `P8` / `P12` (rotated-tray support, not yet run on the robot). Details in the [process log](../docs/process-log.md#2026-12-10-lab-session-tasks-1-and-2-validated-on-the-robot).
