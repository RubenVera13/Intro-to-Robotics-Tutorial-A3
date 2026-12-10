# Work process log

One entry per session. Record what was done, the values changed and the problems found, with photos in `/media`.

## 2026-11-29: Planning and repository setup (offline)
- Agreed plan: prepare the programs offline, then use lab session 1 for calibration, pick and place and stacking, lab session 2 for the custom function and a full rehearsal, and commit everything before the final class.
- Created the repository structure and three RC+ projects based on the course `PickPlaceDEMO`.
- Task 1: demo restructured; constants (`#define`) for tool, vacuum output, part heights and tray pitch.
- Task 2: alternating block/token stack with a slow final approach.
- Task 3 (chosen custom function): vacuum-sensor pick verification with one retry and a run report.
- Open questions for the lab: nozzle tool number, pressure-sensor input bit, actual part thicknesses, stack base location.

## 2026-12-03: Task 2 extended to 10 blocks + 10 tokens (offline)
- Final-exam brief (W13) specifies Task 2 as *interfolding, token × 10, block × 10*; the program previously stacked 3 + 3.
- `N_TOKENS` / `N_BLOCKS` = 10. One interleaved stack of 20 parts (120 mm with 6 mm parts).
- New travel plane `TravelZ` (highest object + `CLEAR_Z`, updated after every layer) so transfers cannot sweep through the tall stack or the 60 mm infeeds.
- Slower final approach from layer 10 (`TALL_SPEEDS`), release 0.3 mm above the computed top (`RELEASE_GAP`).
- New entry `main1`: reach check of the highest positions at low power.
- To do in the lab: measure 10 stacked parts ÷ 10 for `TOKEN_H` / `BLOCK_H`; run `main1`.

## 2026-12-10: Lab session, Tasks 1 and 2 validated on the robot
**Robot:** Epson C3-A600S, RC180 controller, RC+ 5.4.7. Task 1 (3 + 3 parts) and Task 2 (10 + 10 stack) both ran to completion. The `Main.prg` files in `task1-pick-and-place/PickPlace` and `task2-stacking/Stacking` are the versions that ran today.

Fixes made in the lab:
- **Points re-taught with Tool 1 active.** `TLSet(1)` has W = 180, so points taught with Tool 0 did not match the nozzle TCP used by the programs (`Tool TOOL_NOZZLE`).
- **`Retract_Safe` re-taught nozzle-down.**
- **Pick height offset:** the pick goes slightly below the nominal infeed level so the nozzle seals on the part, including the bottom part (Task 1: `-1` mm, Task 2: `-0.5` mm in `PickToken` / `PickBlock`).
- **`VAC_SETTLE` raised** from 0.5 s to 0.8 s for a reliable grip and release.
- **Alignment push:** new push sequence with a short `Wait 0.2` after vacuum off and a lower `AccelS 5000` during the push, so the token no longer bounces in the fixture. Blocks keep the infeed U angle (`:U(CU(Infeed_Block))`) in the fixture.
- **`RELEASE_GAP` raised** from 0.3 mm to 1.5 mm (Task 2) so the nozzle no longer presses on the stack.
- **Lower accelerations in Task 2** (`Speed 70`, `Accel 50, 50`, `AccelS 800`) to reduce vibration of the table and the stack.
- `TOKEN_H` / `BLOCK_H` set to 6 mm.

After the session: the re-taught `Points.pts` (Tool 1) was copied into every task project and the Task 0 sim projects, `docs/workcell-setup.md` (point table, reach check) and the Task 0 layout (`make_layout.py`) were updated. Task 1 tray offsets use `TOKEN_PITCH_X/Y` / `BLOCK_PITCH_X/Y` again (same −30 / +30 mm), so at the exam only the two tray points and these settings change.

## 2026-12-10: Task 3B tray matched to the taught cell (offline)
Task 3B (`task3b-sorting-by-type/Sorting`) still used a 2 × 3 tray with the slots along Y (`TRAY_PITCH_Y = -30`), which did not match the tray taught for Task 1 (rows along X, Y 153.5 / 182.4). Changes, not yet run on the robot:
- Tray slots now use the Task 1 settings `TOKEN_PITCH_X/Y` = −30 / 0 and `BLOCK_PITCH_X/Y` = +30 / 0 (placing and `ScanTray`). Farthest slot 520 mm.
- Lab lessons from Tasks 1 and 2: pick at `PICK_DZ` = −0.5 mm (retry −1.0 mm), `VAC_SETTLE` 0.8 s, the Task 2 alignment push sequences (entered with `Move`, push at `AccelS 5000`, blocks keep the infeed U angle), normal `AccelS 800`; tray scan 0.5 mm below the taught tray point (`TRAY_SCAN_DZ`).
- `SimTask3` rebuilt from the new program; Task 0 layout uses one tray (slots along X) for all three tasks; `layout-spec.md` tables regenerated from the 2026-12-10 points.


**Goal:** calibrate, run Task 1 and Task 2.
- [ ] Verify the Tool 1 offset of the vacuum nozzle
- [ ] Re-teach points, update `docs/workcell-setup.md` and copy `Points.pts` to all three projects
- [ ] Measure token and block thickness
- [ ] Task 1 at low power, then at normal speed
- [ ] Task 2 at low power, then at normal speed

**Notes / changes / problems:**

## Lab session 2: _(date)_
**Goal:** Task 3 and full rehearsal.
- [ ] Find the pressure-sensor input bit and set `VAC_IN`
- [ ] Test Task 3: normal run, empty infeed level, part removed by hand during transport
- [ ] Run Tasks 1, 2 and 3 end to end
- [ ] Photos / GIFs into `/media`

**Notes / changes / problems:**

## Final class: _(date)_
- Results of the three runs:
