# Work process log

One entry per session. Record what was done, the values changed and the problems found, with photos in `/media`.

## 2026-11-29: Planning and repository setup (offline)
- Agreed plan: prepare the programs offline, then use lab session 1 for calibration, pick and place and stacking, lab session 2 for the custom function and a full rehearsal, and commit everything before the final class.
- Created the repository structure and three RC+ projects based on the course `PickPlaceDEMO`.
- Task 1: demo restructured; constants (`#define`) for tool, vacuum output, part heights and tray pitch.
- Task 2: alternating block/token stack with a slow final approach.
- Task 3 (chosen custom function): vacuum-sensor pick verification with one retry and a run report.
- Open questions for the lab: nozzle tool number, pressure-sensor input bit, actual part thicknesses, stack base location.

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
