# Task 2: Stacking (10 blocks + 10 tokens)

Project: [`Stacking/`](Stacking/) (open `Stacking.sprj` in RC+ 5).

## Requirement
Course brief (Week 13, *Final exam rules and grading*, Task 2): **interfolding, token × 10, block × 10**. The reference photo shows a single column, so the program builds **one interleaved stack of 20 parts**. Graded on time (ranking) and code quality; Tasks 1 and 2 share 20 minutes including alignment.

## Flow
Builds a single stack at `STACK_BASE` by alternating parts: **block, token, block, token, …** until both infeed stacks are empty (10 + 10 = 20 layers, 120 mm with 6 mm parts). A block goes first because its flat square face gives the most stable base; the top part is a token.

Each part is picked from the infeed (top level first, level 9 down to 0), then (the alignment fixture is skipped in the final version, see *Test results*):
1. rises vertically to the travel plane `TravelZ` and crosses to the stack,
2. moves down to `STACK_APPROACH` (15 mm) above the stack top,
3. completes the last 15 mm at low linear speed (`STACK_SPEEDS` = 50 mm/s, `TALL_SPEEDS` = 25 mm/s from layer 10 on),
4. releases the vacuum `RELEASE_GAP` (1.5 mm) above the computed stack top and retracts 15 mm at the same low speed.

The stack top `StackZ` starts at 0 and increases by the thickness of each placed part. Blocks keep the U angle they had in the alignment fixture.

## Changes for 20 parts
| Issue at 10 + 10 | Handling in the code |
|---|---|
| Final stack is 120 mm tall, infeeds 60 mm. A `Go` (PTP) path at a fixed 50 mm above each target could sweep through the stack. | Travel plane `TravelZ` = highest object in the cell + `CLEAR_Z`, recomputed after every layer (`UpdateTravelZ`). All transfers rise vertically, cross at `TravelZ`, then descend. Maximum ≈ Z 172 mm with the demo points. |
| Reach at the top of the stack | Entry point `main1`: moves through the highest positions of the cycle without parts at `Power Low`. Run it once before the first real run. |
| Thickness error accumulates over 19 layers (0.05 mm per part → ~1 mm at the top), both on the stack and in the 10-part infeeds | `TOKEN_H` / `BLOCK_H` should be measured as *height of 10 stacked parts ÷ 10*. `RELEASE_GAP` 1.5 mm (raised from 0.3 mm in the lab) avoids pressing on the stack. |
| A tall stack is less stable | Slower final approach above layer 10 (`TALL_SPEEDS`), slow retract after release, block orientation constant. |

## Settings to check in the lab
- `STACK_BASE`: the dedicated point `Stack_Base` (final version). It must exist in the project's `Points.pts` with Tool 1 active.
- `TOKEN_H`, `BLOCK_H`: measure 10 stacked parts with the caliper and divide by 10.
- `N_TOKENS`, `N_BLOCKS`: 10 each; must equal the parts actually loaded.
- `CLEAR_Z`: if `main1` reports an out-of-range position, reduce it (minimum ≈ 20 mm) or move the stack base closer to the robot.

## Expected release heights (6 mm parts)
Layer *n* is released at `StackZ` = 6·*n* mm above `STACK_BASE` (+1.5 mm gap): layer 0 (block) 0 mm, layer 1 (token) 6 mm, …, layer 19 (token) 114 mm. Final printed height: 120 mm.

## Test results
**Final version (exam, December 2026):** the committed `Main.prg` is the final lab-tested program. Changes from the 2026-12-10 version: the stack is built on a dedicated point `Stack_Base` instead of `Tray_Token`, and the `AlignBlock` / `AlignToken` calls are commented out (parts go straight from the infeed to the stack, which saves time; the infeed already holds the parts in a repeatable position). The alignment functions remain in the file. The `Points.pts` with `Stack_Base` is on the lab PC and still has to be committed.

**2026-12-10, Epson C3-A600S / RC180:** full 10 + 10 stack completed on the real robot with the current `Main.prg`. Lab values: `VAC_SETTLE` 0.8 s, `TOKEN_H` / `BLOCK_H` 6 mm, `RELEASE_GAP` 1.5 mm, `Speed 70`, `Accel 50, 50`, `AccelS 800` (5000 only during the alignment push), pick 0.5 mm below the nominal infeed level. Details in the [process log](../docs/process-log.md#2026-12-10-lab-session-tasks-1-and-2-validated-on-the-robot).
