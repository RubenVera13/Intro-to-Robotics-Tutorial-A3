# Task 1: Pick and place

Project: [`PickPlace/`](PickPlace/) (open `PickPlace.sprj` in RC+ 5).

## Flow
For each token (then each block), starting from the top of the infeed stack:
1. **Pick**: approach `CLEAR_Z` above the current stack level, move down, vacuum on, retract.
2. **Align**: release the part in the alignment fixture, push it 5 mm against the fixture walls with the nozzle, pick it again at the reference position.
3. **Place**: place it in the tray slot `n`, offset from `Tray_Token`/`Tray_Block` by the tray pitch. The slots run **along X**: token slots at `Tray_Token` X +0, −30, −60 mm (`TOKEN_PITCH_X`), block slots at `Tray_Block` X +0, +30, +60 mm (`BLOCK_PITCH_X`). The two rows have separate pitches so they do not run into each other.

> **Tray position at the exam:** re-teach `Tray_Token` and `Tray_Block` on slot 0 of each row (Tool 1 active), then set `TOKEN_PITCH_X/Y` and `BLOCK_PITCH_X/Y` at the top of `Main.prg` (the sign sets the direction; current values −30 / +30 mm along X). Keep every pocket within about 560 mm of the robot axis; see the [reach check](../docs/workcell-setup.md#reach-check-c3-a600s). With the points re-taught on 2026-12-10 the farthest slot is at 520 mm.

Infeed level `n` is at `Infeed_* +Z(n × part height)`; level 0 is the taught (bottom) point.

## Changes from the course demo
- Settings collected as `#define` constants at the top of the file.
- Stack level passed as a function parameter instead of shared global counters.
- Number of parts is explicit (`N_TOKENS = 3`). The demo's `Tokens = 2` with `For … To 0` also picked 3 parts, but less clearly.

## Test results
**2026-12-10, Epson C3-A600S / RC180:** 3 tokens and 3 blocks placed on the real robot with the current `Main.prg`. Lab values: `VAC_SETTLE` 0.8 s, `TOKEN_H` / `BLOCK_H` 6 mm, `Speed 100`, `SpeedS 2000`, `AccelS 15000` (5000 during the token alignment push), pick 1 mm below the nominal infeed level. The tray offsets come from `TOKEN_PITCH_X/Y` and `BLOCK_PITCH_X/Y` (restored after the lab run, same values). Details in the [process log](../docs/process-log.md#2026-12-10-lab-session-tasks-1-and-2-validated-on-the-robot).
