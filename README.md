# Intro to Robotics Tutorial A3: Epson robot final exam

Team A3's work for the Epson part of the W13 final exam: three robot programs for an **Epson C3-A600S** 6-axis robot on an **RC180 controller** (Epson RC+ 5.0, v5.4.7, SPEL+) with a **vacuum nozzle** end effector, the simulation layout and video, and the mechanical and electrical design of the customized Task 3.

## The tasks

| Task | Folder | What it does |
|------|--------|--------------|
| 0 | [`task0-simulation`](task0-simulation/) | RC+ Simulator layout of the work cell and recorded video |
| 1 | [`task1-pick-and-place`](task1-pick-and-place/) | Infeed stack → alignment fixture → tray slots |
| 2 | [`task2-stacking`](task2-stacking/) | One interleaved stack of 10 blocks and 10 tokens (20 parts) on `Stack_Base` |
| 3 | [`task3-tower-build-disassembly`](task3-tower-build-disassembly/) | The operator chooses up to four towers (TW1–TW4, at the corners of a square), their composition and height on the Weintek touch panel; the robot builds them and can take them apart again. Every step is saved in `Global Preserve` memory, so the job continues without repeating or skipping a part after STOP, E-stop or a power cut |

## Repository structure

```
.
├── README.md                        <- you are here (overview, how to run)
├── task0-simulation/                <- TASK 0: simulator layout, simulator projects, video
├── task1-pick-and-place/
│   └── PickPlace/                   <- TASK 1: RC+ 5 project (open PickPlace.sprj)
├── task2-stacking/
│   └── Stacking/                    <- TASK 2: RC+ 5 project (open Stacking.sprj)
├── task3-tower-build-disassembly/
│   ├── TowerABCD/                   <- TASK 3 final: RC+ 5 project (open TowerABCD.sprj)
│   └── Tower/                       <- TASK 3 first version (one tower)
├── mechanical/                      <- ME: STL files of the printed parts
├── electrical/                      <- EE: I/O map, wiring diagram, Weintek touch panel (hmi-weintek/)
├── docs/
│   ├── workcell-setup.md            <- cell layout, nozzle TCP offset, taught points, robot I/O
│   ├── simulation-plan.md           <- Task 0 plan: simulator, layout, shot list
│   └── process-log.md               <- PROCESS LOG: dated entry for every session
├── reference/PickPlaceDEMO/         <- original course demo, unchanged
└── media/                           <- photos and screenshots of the runs
```

Every task folder has its own `README.md` with the flow, the settings to verify in the lab, and a test-results section.

## How to run a task

1. Copy the task's project folder (for example `task1-pick-and-place/PickPlace/`) to the lab PC.
2. In RC+ 5: **Project > Open** and select the `.sprj` file. If RC+ refuses the renamed project, use **Project > Import** on the same folder, or create a new project and add `Main.prg` and `Points.pts` to it.
3. **Project > Rebuild**, check the points against [`docs/workcell-setup.md`](docs/workcell-setup.md), then run `main` from the Run window, first at low power.

### Task 3 (TowerABCD) with the touch panel

1. Controller: Setup > Controller > Configuration, **Control Device = PC**. Controller IP 192.168.50.3, panel 192.168.50.2, same subnet. Local 4 must be defined as taught in the lab (all tower positions are relative to `Stack_Base` in Local 4).
2. Panel: open [`electrical/hmi-weintek/TowerPanelABCD.emtp`](electrical/hmi-weintek/TowerPanelABCD.emtp) in EasyBuilder Pro 6.10, **Compile**, then **Download** to the MT8072iP (Ethernet, 192.168.50.2).
3. RC+: open `task3-tower-build-disassembly/TowerABCD/TowerABCD.sprj`, **Rebuild**. Run `main3` once (clears the saved status), then `main1` at Power Low (reach check of the four tower positions, no part).
4. Load 10 tokens and 10 blocks in the infeeds and run `main`. The Run window shows "HMI: Modbus link to the panel open" and the COMM lamp on the panel turns on.
5. On the panel: TOWER SETUP (screen 11), choose the towers, their composition and height, **SEND TOWERS**; back on screen 10, MANUAL for the first job (one part per START), then AUTO. **DISASSEMBLE** takes the towers apart again.
6. After a STOP from the Run window, an E-stop or a power cut, start `main` again: the panel shows RECOVER and names the part to put back; RESET, then START.

Tasks 1 and 2 and the Task 3 projects use the same point names (`Points.pts`). `Stack_Base` (P9, Local 4) is used by Task 2 and Task 3; `TowerABCD/Points.pts` holds the points re-taught on 2026-12-20. When a point is re-taught in the lab, copy the updated `Points.pts` into the project folders that use it and note it in the [process log](docs/process-log.md).

To run a program in the RC+ Simulator instead of on the robot, see the simulation switches in [`docs/simulation-plan.md`](docs/simulation-plan.md) and revert them before the lab.

The simulator projects in [`task0-simulation/scripts/`](task0-simulation/scripts/) are copies of the lab programs with the same motion plus simulation switches (captions, cycle timer, no-sensor mode for Task 3), so their `Main.prg` differs from the lab version on purpose. `SimTask3` is the tower program without the I/O box and panel; it builds the default towers and takes them apart in one run. The differences are listed in [`task0-simulation/scripts/README.md`](task0-simulation/scripts/README.md). Never copy them to the robot.

## Videos

| Video | Link |
|-------|------|
| Task 0: simulation of Tasks 1–2 | [`task0-simulation/video/Task0_simulation_tasks1-2.mp4`](task0-simulation/video/Task0_simulation_tasks1-2.mp4) (2 min 15 s, Task 2 at 3x) |
| Task 1: lab run (real robot, 2026-12-10) | [youtube.com/shorts/xtuRv4Cfico](https://youtube.com/shorts/xtuRv4Cfico) |
| Task 2: lab run (real robot, 2026-12-10) | [youtu.be/awt5ldn32R8](https://youtu.be/awt5ldn32R8) |
| Task 3: lab run | _(add link)_ |

Videos are linked, not committed, to keep the repository small (files over ~50 MB do not belong in git).

## Known limitations

- **Task 3 has not yet completed a full job on the real robot.** The program compiles on the lab RC180, the panel link works (COMM, RESET, SEND TOWERS), and the motion reuses the lab-proven Task 1 and Task 2 sequences, but a complete build and disassembly is still to be run.
- **Disassembly into the tray** (`DISASM_TO_INFEED` off) is untested; `Tray_Block` must be re-taught for the tray as it now stands. The default puts the parts back on the infeeds.
- **No vacuum sensor** on the cell: picks are open-loop. A dropped part is not detected; the operator stops the job and uses the recovery.
- **Buzzer unused**: OUT 9 drives a cylinder on the lab cell, so the audible feedback is off; the panel shows state and messages instead.
- **Local 4** is defined on the lab controller, not in the program. The simulator copy (`SimTask3`) defines an approximate Local 4 derived from points taught in both frames.
- **Task 0, Task 3:** the simulator project and the layout are ready (`SimTask3`, `layout-top-task3.svg`); the recording is still to be made.

## Team

Roles for the evaluation:

| Member | Role | Main material |
|--------|------|---------------|
| Ruben Vera | Mechanical | [`mechanical/`](mechanical/) |
| Rafael Pereira | User interface | [`electrical/hmi-weintek/`](electrical/hmi-weintek/README_ABCD.md) |
| Emmanuel Acosta | Electrical | [`electrical/`](electrical/) |
| Ivan Arce | GitHub | this README, [`docs/process-log.md`](docs/process-log.md) |
| Mauricio Olmedo | Robot | [`task1-pick-and-place/`](task1-pick-and-place/), [`task2-stacking/`](task2-stacking/), [`task3-tower-build-disassembly/`](task3-tower-build-disassembly/) |

## Tools

Epson C3-A600S 6-axis manipulator, RC180 robot controller, Epson RC+ 5.0 v5.4.7 (SPEL+), EPSON RC+ Simulator. Course material: AMR UPTU Robot Lab W4–W7, W05 Challenge, W13 final-exam brief.
