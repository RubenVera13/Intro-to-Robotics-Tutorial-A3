# Task 1: Pick and place

Project: [`PickPlace/`](PickPlace/) (open `PickPlace.sprj` in RC+ 5).

## Flow
For each token (then each block), starting from the top of the infeed stack:
1. **Pick**: approach `CLEAR_Z` above the current stack level, move down, vacuum on, retract.
2. **Align**: release the part in the alignment fixture, push it 5 mm against the fixture walls with the nozzle, pick it again at the reference position.
3. **Place**: place it in tray slot `n` = `Tray_Token` / `Tray_Block` + `n` × (`*_PITCH_X`, `*_PITCH_Y`). Final values: tokens −30 mm in X, blocks +30 mm in X. Blocks are placed with `U` −50° relative to `Tray_Block`.

> **Tray position at the exam:** with Tool 1 active, re-teach `Tray_Token` and `Tray_Block` on slot 0 of each row, then set the pitch constants (sign = direction of the row). Keep every pocket within about 560 mm of the robot axis; see the [reach check](../docs/workcell-setup.md#reach-check-c3-a600s).
>
> The rotated-tray variant of 2026-12-14 (pitch computed from `P8` / `P12`) was not used at the exam and is no longer in `Main.prg`; it remains in the git history (PR #19).

Infeed level `n` is at `Infeed_* +Z(n × part height)`; level 0 is the taught (bottom) point.

## Changes from the course demo
- Settings collected as `#define` constants at the top of the file.
- Stack level passed as a function parameter instead of shared global counters.
- Number of parts is explicit (`N_TOKENS = 3`). The demo's `Tokens = 2` with `For … To 0` also picked 3 parts, but less clearly.

## Test results
**Final version (exam, December 2026):** the committed `Main.prg` is the final lab-tested program. Values: `VAC_SETTLE` 0.8 s, `TOKEN_H` / `BLOCK_H` 6 mm, `Speed 100`, `Accel 100, 100`, `SpeedS 2000`, `AccelS 15000` (5000 during the token alignment push), pick 1 mm below the nominal infeed level, fixed tray pitches −30 / +30 mm along X, blocks placed at `U` −50°. The token and block alignment pushes were re-tuned in the lab (see `AlignToken` / `AlignBlock`).

**2026-12-10, Epson C3-A600S / RC180:** first complete run, 3 tokens and 3 blocks. Details in the [process log](../docs/process-log.md#2026-12-10-lab-session-tasks-1-and-2-validated-on-the-robot).
