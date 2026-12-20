# Task 0: Simulation layout and video (Tasks 1–3)

**Deliverable (W13 brief, 10 points):** simulation model and layout of Task 1, Task 2 and Task 3, built in the Epson RC+ Simulator, with a video, uploaded **before 12/11**.

| | |
|---|---|
| Software | Epson RC+ 5.0 v5.4.7 Simulator, virtual controller |
| Controller / robot | RC180 / **Epson C3-A600S** (6-axis, 600 mm) |
| Video | Draft of Tasks 1–2: [`video/Task0_simulation_tasks1-2.mp4`](video/Task0_simulation_tasks1-2.mp4) (2 min 15 s, Task 2 at 3x) |
| Status | Tasks 1 and 2 built and recorded in the Simulator. Task 3 recording pending |

| Task 1 layout | Task 2 / Task 3 layout |
|---|---|
| ![Task 1 top view](layout/layout-top-task1.svg) | ![Task 2/3 top view](layout/layout-top.svg) |

_Drawings generated from Points.pts. The RC+ screenshots replace them once the layouts are built._

## Contents

| Path | What it is |
|---|---|
| [`layout/layout-spec.md`](layout/layout-spec.md) | Every simulator object (table, tray, feeder, alignment fixture, parts, nozzle) with size and position for each task layout, plus the checks before recording |
| [`layout/layout-objects.csv`](layout/layout-objects.csv) | The same objects as a table (centre and bottom Z, rotation, collision flag, colour) |
| [`layout/make_layout.py`](layout/make_layout.py) | Regenerates the CSV and the top views of Tasks 1 and 2 from `Points.pts`. Re-run it after re-teaching points or measuring parts |
| [`layout/make_layout_task3.py`](layout/make_layout_task3.py) | The same for Task 3 (tower): [`layout-objects-task3.csv`](layout/layout-objects-task3.csv), [`layout-top-task3.svg`](layout/layout-top-task3.svg), from `TowerABCD/Points.pts` (Local 4 points converted to the base frame) |
| [`scripts/`](scripts/) | `SimTask1`, `SimTask2`, `SimTask3`: complete RC+ projects of the three tasks with simulation switches (captions, cycle timer; for Task 3 no I/O box or panel, and Local 4 defined in the program). **Simulator only**; re-sync them when a lab program changes |
| [`video/recording-guide.md`](video/recording-guide.md) | Step-by-step guide: build the layout, set up the screen, shot list, recording, assembly, upload |
| [`video/build_video.py`](video/build_video.py) | Assembles the final MP4 from the recordings and the cards (ffmpeg) |
| `video/*-card.png` | Title, task and end cards (1920 × 1080) |

The planning document with the software choice and the schedule is [`../docs/simulation-plan.md`](../docs/simulation-plan.md).

## How the layout matches the real cell

The objects are positioned from the taught points, so the simulated motion is the real motion:

- A taught point is the nozzle tip on the top face of a part. The tray pocket floor (Z −3.73), the feeder base (Z 5.6) and the table top (Z −9.73) follow from `Tray_Token`, `Infeed_*` and the measured part thickness.
- Task 1 picks 3 tokens and 3 blocks from the feeder, aligns each part and places it in the tray, with the slots along X (tokens toward −X, blocks toward +X, pitch 30 mm).
- Task 2 builds one 20-part, 120 mm stack (block first) in tray slot 0; the travel plane rises with the stack.
- Task 3 (tower build and disassembly, `TowerABCD`): `SimTask3` builds the four default towers TW1–TW4 (5 parts each, 10 tokens + 10 blocks) around `Stack_Base` and takes them apart back to the infeeds. Layout: [`layout-top-task3.svg`](layout/layout-top-task3.svg). Recording still to be made.

Values marked **MEASURE** (token diameter, tray pocket depth, nozzle size, Tool 1) are placeholders until they are measured in the lab.

## Open items

- [ ] Confirm the manipulator model and Tool 1 offset; enter them in the virtual controller.
- [ ] Confirm whether RC+ 5.4.7 supports `SimSet` (parts following the nozzle); see `layout-spec.md` §5. Static parts are the fallback.
- [ ] Build the three layouts and save the screenshots.
- [ ] Record, assemble, upload, and add the link above.
