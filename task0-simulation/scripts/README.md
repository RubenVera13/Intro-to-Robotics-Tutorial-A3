# Task 0: simulation run scripts

Three complete RC+ projects, one per task, for the **RC+ Simulator only**. Each is a copy of the lab program with the motion left unchanged and a few simulation switches added, so the simulated path is the path the real robot will run.

| Project | Based on | Entry point | Changes from the lab program |
|---|---|---|---|
| [`SimTask1/`](SimTask1/) | `task1-pick-and-place/PickPlace` (lab version of 2026-12-10: tray slots along X, −30 / +30 mm) | `main` | Step captions, cycle timer, `SimAttach` / `SimDetach` hooks |
| [`SimTask2/`](SimTask2/) | `task2-stacking/Stacking` (lab version of 2026-12-10, 10 + 10 parts) | `main1` (reach check), then `main` | Same additions |
| [`SimTask3/`](SimTask3/) | `task3-tower-build-disassembly/TowerABCD` (2026-12-20, Modbus version, lab points) | `main` (then `main1` for the reach check) | `USE_IO_BOX`, `USE_HMI`, `USE_MODBUS_HMI` off, so `main` builds the default towers and disassembles them in one run; `SIM_FRESH_START` (new job at every run), `SIM_VIDEO` (cycle time), `SIM_LOCAL4` (defines Local 4: `Local 4, XY(491.72, -91.90, 72.27, 89.29)`, derived from the infeed points taught in Local 0 on 2026-12-19 and in Local 4 on 2026-12-20). Not yet built in RC+: report any error on the `Local` line |

**Never copy these projects to the lab USB.** On the real robot the switches would ignore the vacuum sensor and the probe result.

## Switches at the top of each `Main.prg`

| Switch | Default | Effect |
|---|---|---|
| `SIM_VIDEO` | on | Prints `[pick]` / `[release]` lines and the cycle time (`Tmr(0)`) in the Run window. Good caption material |
| `SIM_OBJECTS` | off | Runs the `SimSet` lines in `SimAttach` / `SimDetach` so the parts follow the nozzle. Turn on only after filling in those lines (see [`../layout/layout-spec.md`](../layout/layout-spec.md) §5) |

Speed: the programs keep the lab values validated on 2026-12-10 (Task 1: `Speed 100`, `SpeedS 2000`; Task 2: `Speed 70`, `SpeedS 500`, `AccelS 800`), so the cycle time printed in the simulator is an estimate of the real one. Speed the footage up in the video editor, not in the program.

## Running

1. Copy the project folder to the PC with RC+ and open the `.sprj` (**Project > Open**). If RC+ refuses the renamed project, use **Project > Import** or create a new project and add `Main.prg` and `Points.pts`.
2. Select the virtual controller, then **Project > Rebuild**. Fix any build error and report it in the project thread.
3. Build the layout of that task from [`../layout/layout-spec.md`](../layout/layout-spec.md).
4. **Run Window (F5)**, function `main` (Task 2: `main1` first). Watch the Simulator window.

## When the lab programs change

These are copies. If a lab `Main.prg` or `Points.pts` changes before recording, copy the new file in and re-apply the simulation additions (the diff against the lab file is small: compare with `git diff --no-index`).
