# Task 0: simulation run scripts

Three complete RC+ projects, one per task, for the **RC+ Simulator only**. Each is a copy of the lab program with the motion left unchanged and a few simulation switches added, so the simulated path is the path the real robot will run.

| Project | Based on | Entry point | Changes from the lab program |
|---|---|---|---|
| [`SimTask1/`](SimTask1/) | `task1-pick-and-place/PickPlace` (repo version, tray pitch along Y) | `main` | Step captions, cycle timer, `SimAttach` / `SimDetach` hooks. The `#define` comments are moved to their own lines, as in Tasks 2 and 3B |
| [`SimTask2/`](SimTask2/) | `task2-stacking/Stacking` from PR #2 (10 + 10 parts) | `main1` (reach check), then `main` | Same additions |
| [`SimTask3/`](SimTask3/) | `task3b-sorting-by-type/Sorting` | `main` | `SIM_NO_SENSOR` and `ID_BY_SEQUENCE` on, `SCAN_TRAY` off, `SIM_RESET_TRAY` (clears the tray bits at start so the run can be repeated), `SIM_SHOW_PROBE` (performs the corner-probe motion before each part), plus the same additions |

**Never copy these projects to the lab USB.** On the real robot the switches would ignore the vacuum sensor and the probe result.

## Switches at the top of each `Main.prg`

| Switch | Default | Effect |
|---|---|---|
| `SIM_VIDEO` | on | Prints `[pick]` / `[release]` lines and the cycle time (`Tmr(0)`) in the Run window. Good caption material |
| `SIM_OBJECTS` | off | Runs the `SimSet` lines in `SimAttach` / `SimDetach` so the parts follow the nozzle. Turn on only after filling in those lines (see [`../layout/layout-spec.md`](../layout/layout-spec.md) §5) |
| `SIM_RESET_TRAY` (Task 3) | on | `ResetTray` at start |
| `SIM_SHOW_PROBE` (Task 3) | on | Corner-probe motion without the sensor read; the part type comes from `PART_SEQ` |
| `PART_SEQ` (Task 3) | `"BTTBTB"` | Must match the parts placed in the Task 3 layout (bottom first) |

Speed: the programs keep the lab values (`Power High`, `Speed 30`, `SpeedS 500`), so the cycle time printed in the simulator is an estimate of the real one. Speed the footage up in the video editor, not in the program.

## Running

1. Copy the project folder to the PC with RC+ and open the `.sprj` (**Project > Open**). If RC+ refuses the renamed project, use **Project > Import** or create a new project and add `Main.prg` and `Points.pts`.
2. Select the virtual controller, then **Project > Rebuild**. Fix any build error and report it in the project thread.
3. Build the layout of that task from [`../layout/layout-spec.md`](../layout/layout-spec.md).
4. **Run Window (F5)**, function `main` (Task 2: `main1` first). Watch the Simulator window.

Expected Run window output (Task 3, abbreviated):

```
Tray status reset: all slots vacant
Tray  Token: [ ][ ][ ]   Block: [ ][ ][ ]
Probing level 5 (simulated: type taken from PART_SEQ)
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
