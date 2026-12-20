# Intro to Robotics Tutorial A3: Epson robot final exam

Team A3's work for the Epson part of the W13 final exam: three robot programs for an **Epson C3-A600S** 6-axis robot on an **RC180 controller** (Epson RC+ 5.0, v5.4.7, SPEL+) with a **vacuum nozzle** end effector, the simulation layout and video, and the mechanical and electrical design of the customized Task 3.

> **Graders:** the [grading map](#grading-map) below links every scored deliverable to its folder.

## Grading map

Epson exam weighting (70 % of the final exam), from the W13 brief.

| Item | Points | Deliverable | Where in this repository | Status |
|------|-------:|-------------|--------------------------|--------|
| **Task 0** Simulation | 10 | Model and layout for Tasks 1, 2, 3, and a video | [`task0-simulation/`](task0-simulation/) (layout, simulator projects, [video](task0-simulation/video/Task0_simulation_tasks1-2.mp4)), plan in [`docs/simulation-plan.md`](docs/simulation-plan.md) | Tasks 1–2 recorded; Task 3 simulation pending |
| **Task 1** Pick and place | 10 + 10 | Cycle time (ranked) and code | [`task1-pick-and-place/`](task1-pick-and-place/) | final lab-tested code, [video](https://youtube.com/shorts/xtuRv4Cfico) |
| **Task 2** Stacking | 10 + 10 | Cycle time (ranked) and code: interleaved stack, 10 tokens + 10 blocks | [`task2-stacking/`](task2-stacking/) | final lab-tested code, [video](https://youtu.be/awt5ldn32R8) |
| **Task 3** Customized function | 30 | Robot program with memory-based status (feeder, fixture, tray) | [`task3-tower-build-disassembly/`](task3-tower-build-disassembly/) (final project `TowerABCD/`) | compiled on the lab RC180 and linked to the touch panel (2026-12-20); full robot run pending |
| ↳ Robot gripper | 10 | Vacuum nozzle, open-loop pick and place with lab-tuned timings, recovery after E-stop or power cut | [`task3-tower-build-disassembly/README.md`](task3-tower-build-disassembly/README.md), [`docs/workcell-setup.md`](docs/workcell-setup.md) | |
| ↳ Mechanical (ME) | 10 | 3D-printed parts: STL as printed, CAD source, STEP, drawings | [`mechanical/`](mechanical/) ([printed parts](mechanical/README.md#printed-and-used-in-the-cell)) | |
| ↳ Electrical (EE) | 10 | I/O map, wiring diagram, operator buttons, HMI/GUI | [`electrical/`](electrical/) ([final configuration](electrical/README.md#0-final-task-3-tower-build-and-disassembly-what-is-used-at-the-exam)), Weintek panel in [`electrical/hmi-weintek/`](electrical/hmi-weintek/README_ABCD.md) | panel and Modbus link tested in the lab |
| **GitHub** | 20 | README, Task 0 layout, Task 1–3 code, ME files, EE files, process log | this README, [`docs/process-log.md`](docs/process-log.md) | |

Cycle time is ranked across groups (1st 10, 2nd 8, 3rd 6, 4th–8th 4 points). Tasks 1 and 2 share 20 minutes including alignment; the Task 1 tray location is assigned at the exam, so only `Tray_Token` and `Tray_Block` are re-taught.

## The tasks

| Task | Folder | What it does |
|------|--------|--------------|
| 0 | [`task0-simulation`](task0-simulation/) | RC+ Simulator layout of the work cell and recorded video |
| 1 | [`task1-pick-and-place`](task1-pick-and-place/) | Infeed stack → alignment fixture → tray slots |
| 2 | [`task2-stacking`](task2-stacking/) | One interleaved stack of 10 blocks and 10 tokens (20 parts) on `Stack_Base` |
| 3 | [`task3-tower-build-disassembly`](task3-tower-build-disassembly/) | The operator chooses up to four towers (TW1–TW4, at the corners of a square), their composition and height on the Weintek touch panel; the robot builds them and can take them apart again. Every step is saved in `Global Preserve` memory, so the job continues without repeating or skipping a part after STOP, E-stop or a power cut |
| 3 (not selected) | [`task3-alternatives`](task3-alternatives/) | Earlier Task 3 designs kept as design history: sorting by type, vacuum-check with retry |

## Repository structure

```
.
├── README.md                        <- you are here (grading map, how to run)
├── task0-simulation/                <- TASK 0: simulator layout, simulator projects, video
├── task1-pick-and-place/
│   └── PickPlace/                   <- TASK 1: RC+ 5 project (open PickPlace.sprj)
├── task2-stacking/
│   └── Stacking/                    <- TASK 2: RC+ 5 project (open Stacking.sprj)
├── task3-tower-build-disassembly/
│   ├── TowerABCD/                   <- TASK 3 final: RC+ 5 project (open TowerABCD.sprj)
│   └── Tower/                       <- TASK 3 first version (one tower)
├── task3-alternatives/              <- Task 3 designs that were not selected
├── mechanical/                      <- ME: printed STL files, CAD source, STEP, drawings
├── electrical/                      <- EE: I/O map, wiring diagram, Weintek panel (hmi-weintek/), PC HMIs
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

Tasks 1 and 2 and the Task 3 projects use the same point names (`Points.pts`). `Stack_Base` (P9, Local 4) is used by Task 2 and Task 3; `TowerABCD/Points.pts` holds the points re-taught on 2026-12-20. When a point is re-taught in the lab, copy the updated `Points.pts` into the project folders that use it and note it in the [process log](docs/process-log.md).

To run a program in the RC+ Simulator instead of on the robot, see the simulation switches in [`docs/simulation-plan.md`](docs/simulation-plan.md) and revert them before the lab.

The simulator projects in [`task0-simulation/scripts/`](task0-simulation/scripts/) are copies of the lab programs with the same motion plus simulation switches (captions, cycle timer, no-sensor mode for Task 3), so their `Main.prg` differs from the lab version on purpose. The differences are listed in [`task0-simulation/scripts/README.md`](task0-simulation/scripts/README.md). Never copy them to the robot.

## Videos

| Video | Link |
|-------|------|
| Task 0: simulation of Tasks 1–2 | [`task0-simulation/video/Task0_simulation_tasks1-2.mp4`](task0-simulation/video/Task0_simulation_tasks1-2.mp4) (2 min 15 s, Task 2 at 3x) |
| Task 1: lab run (real robot, 2026-12-10) | [youtube.com/shorts/xtuRv4Cfico](https://youtube.com/shorts/xtuRv4Cfico) |
| Task 2: lab run (real robot, 2026-12-10) | [youtu.be/awt5ldn32R8](https://youtu.be/awt5ldn32R8) |
| Task 3: lab run | _(add link)_ |

Videos are linked, not committed, to keep the repository small (files over ~50 MB do not belong in git).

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
