# Task 0: simulation run scripts

Three complete RC+ projects, one per task, for the **RC+ Simulator only**. Each is a copy of the lab program with the motion left unchanged and a few simulation switches added, so the simulated path is the path the real robot will run.

| Project | Based on | Entry point | Changes from the lab program |
|---|---|---|---|
| [`SimTask1/`](SimTask1/) | `task1-pick-and-place/PickPlace` (lab version of 2026-12-10: tray slots along X, −30 / +30 mm) | `main` | Step captions, cycle timer, `SimAttach` / `SimDetach` hooks |
| [`SimTask2/`](SimTask2/) | `task2-stacking/Stacking` (lab version of 2026-12-10, 10 + 10 parts) | `main1` (reach check), then `main` | Same additions |
| [`SimTask3/`](SimTask3/) | `task3b-sorting-by-type/Sorting` (2026-12-10 version: tray slots along X as in Task 1, Task 1/2 lab lessons; lab I/O box, modes, recovery, HMI; identification by declared order) | `main` | `SIM_NO_SENSOR` on, `SCAN_TRAY` off, `SIM_RESET_TRAY` (clears the tray status, memory bits and preserved copy, at start so the run can be repeated), plus the same additions. `ID_BY_SEQUENCE` is already the default; `USE_IO_BOX` and `USE_HMI` stay off, so `main` runs one cycle at once |

**Never copy these projects to the lab USB.** On the real robot the switches would ignore the vacuum sensor and the probe result.

## Switches at the top of each `Main.prg`

| Switch | Default | Effect |
|---|---|---|
| `SIM_VIDEO` | on | Prints `[pick]` / `[release]` lines and the cycle time (`Tmr(0)`) in the Run window. Good caption material |
| `SIM_OBJECTS` | off | Runs the `SimSet` lines in `SimAttach` / `SimDetach` so the parts follow the nozzle. Turn on only after filling in those lines (see [`../layout/layout-spec.md`](../layout/layout-spec.md) §5) |
| `SIM_RESET_TRAY` (Task 3) | on | `ResetTray` at start |
| `PART_SEQ` (Task 3) | `"BTTBTB"` | Must match the parts placed in the Task 3 layout (bottom first) |

Speed: the programs keep the lab values validated on 2026-12-10 (Task 1: `Speed 100`, `SpeedS 2000`; Task 2: `Speed 70`, `SpeedS 500`, `AccelS 800`; Task 3: `Speed 30`, `SpeedS 500`, `AccelS 800`, not yet run on the robot), so the cycle time printed in the simulator is an estimate of the real one. Speed the footage up in the video editor, not in the program.

## Running

1. Copy the project folder to the PC with RC+ and open the `.sprj` (**Project > Open**). If RC+ refuses the renamed project, use **Project > Import** or create a new project and add `Main.prg` and `Points.pts`.
2. Select the virtual controller, then **Project > Rebuild**. Fix any build error and report it in the project thread.
3. Build the layout of that task from [`../layout/layout-spec.md`](../layout/layout-spec.md).
4. **Run Window (F5)**, function `main` (Task 2: `main1` first). Watch the Simulator window.

Expected Run window output (Task 3, abbreviated):

```
Tray status reset: all slots vacant
Self-check...
Self-check OK
Tray  Token: [ ][ ][ ]   Block: [ ][ ][ ]
Declared loading order (bottom first): BTTBTB
Level 5: BLOCK
Picking level 5, attempt 1
    [pick]    T3_L5_Block
Aligning block
    [release] T3_L5_Block at Align_Block
    [pick]    T3_L5_Block
Placing block in tray slot 0
    [release] T3_L5_Block at Tray_Block slot 0
...
===== Task 3 sorting report =====
Tokens sorted this run : 3
Blocks sorted this run : 3
Empty feeder levels    : 0
Tray  Token: [X][X][X]   Block: [X][X][X]
Task 3 cycle time: ... s
```

## When the lab programs change

These are copies. If a lab `Main.prg` or `Points.pts` changes before recording, copy the new file in and re-apply the simulation additions (the diff against the lab file is small: compare with `git diff --no-index`).
