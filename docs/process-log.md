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

## Lab session 1: _(date)_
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
