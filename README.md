# Intro to Robotics Tutorial A3: Epson robot final exam

Team A3's work for the Epson part of the W13 final exam: three robot programs for an **Epson C3-A600S** 6-axis robot on an **RC180 controller** (Epson RC+ 5.0, v5.4.7, SPEL+) with a **vacuum nozzle** end effector, the simulation layout and video, and the mechanical and electrical design of the customized Task 3.

> **Graders:** the [grading map](#grading-map) below links every scored deliverable to its folder.

## Grading map

Epson exam weighting (70 % of the final exam), from the W13 brief.

| Item | Points | Deliverable | Where in this repository | Status |
|------|-------:|-------------|--------------------------|--------|
| **Task 0** Simulation | 10 | Model and layout for Tasks 1, 2, 3, and a video (due **12/11**) | [`task0-simulation/`](task0-simulation/), plan in [`docs/simulation-plan.md`](docs/simulation-plan.md) | Tasks 1–2 recorded ([draft video](task0-simulation/video/Task0_simulation_tasks1-2.mp4)), Task 3 pending |
| **Task 1** Pick and place | 10 + 10 | Cycle time (ranked) and code | [`task1-pick-and-place/`](task1-pick-and-place/) | final lab-tested code committed, [video](https://youtube.com/shorts/xtuRv4Cfico) |
| **Task 2** Stacking | 10 + 10 | Cycle time (ranked) and code: interleaved stack, 10 tokens + 10 blocks | [`task2-stacking/`](task2-stacking/) | final lab-tested code committed, [video](https://youtu.be/awt5ldn32R8) |
| **Task 3** Customized function | 30 | Robot program with memory-based status (feeder, fixture, tray) | [`task3b-sorting-by-type/`](task3b-sorting-by-type/) (selected), [`task3c-tower-disassembly/`](task3c-tower-disassembly/) (sensor-free alternative), [`task3-custom-function/`](task3-custom-function/) (alternative) | code updated with the final Task 1/2 motion values, lab test pending |
| ↳ Robot gripper | 10 | Vacuum nozzle, pick verification, part identification | [`task3b-sorting-by-type/README.md`](task3b-sorting-by-type/README.md), [`docs/workcell-setup.md`](docs/workcell-setup.md) | |
| ↳ Mechanical (ME) | 10 | 3D-printed parts: CAD source, STEP, STL, drawings | [`mechanical/`](mechanical/) | in progress |
| ↳ Electrical (EE) | 10 | I/O map, wiring diagram, operator buttons, HMI/GUI | [`electrical/`](electrical/) | done, lab test pending |
| **GitHub** | 20 | README, Task 0 layout, Task 1–3 code, ME files, EE files, process log | this README, [`docs/process-log.md`](docs/process-log.md) | |

Cycle time is ranked across groups (1st 10, 2nd 8, 3rd 6, 4th–8th 4 points). Tasks 1 and 2 share 20 minutes including alignment; the Task 1 tray location is assigned at the exam, so only `Tray_Token` and `Tray_Block` are re-taught.

## The tasks

| Task | Folder | What it does |
|------|--------|--------------|
| 0 | [`task0-simulation`](task0-simulation/) | RC+ Simulator layout of the work cell and recorded video of Tasks 1–3 |
| 1 | [`task1-pick-and-place`](task1-pick-and-place/) | Infeed stack → alignment fixture → tray slots |
| 2 | [`task2-stacking`](task2-stacking/) | Builds one interleaved stack of 10 blocks and 10 tokens (20 parts) |
| 3 (selected) | [`task3b-sorting-by-type`](task3b-sorting-by-type/) | Sorting by type: mixed feeder with a declared loading order (settable from the HMI), tokens and blocks sent to separate tray columns, tray status kept in robot memory |
| 3 (alternative C) | [`task3c-tower-disassembly`](task3c-tower-disassembly/) | Tower build and disassembly: a recipe typed on the HMI is stacked on `Stack_Base`, then taken apart in reverse into the tray; every step saved in `Global Preserve` memory, with recovery after E-stop or power cut |
| 3 (alternative) | [`task3-custom-function`](task3-custom-function/) | Pick and place with vacuum-sensor verification, retry and run report |

## Repository structure

```
.
├── README.md                     <- you are here (grading map, how to run)
├── task0-simulation/             <- TASK 0: simulator layout, run scripts, video link
├── task1-pick-and-place/
│   └── PickPlace/                <- TASK 1: RC+ 5 project (open PickPlace.sprj)
├── task2-stacking/
│   └── Stacking/                 <- TASK 2: RC+ 5 project (open Stacking.sprj)
├── task3b-sorting-by-type/
│   └── Sorting/                  <- TASK 3 (selected): RC+ 5 project (open Sorting.sprj)
├── task3c-tower-disassembly/
│   └── Tower/                    <- TASK 3 (alternative C): RC+ 5 project (open Tower.sprj)
├── task3-custom-function/
│   └── Custom/                   <- TASK 3 (alternative): RC+ 5 project (open Custom.sprj)
├── mechanical/                   <- ME: CAD source, STEP, STL, drawings of 3D-printed parts
├── electrical/                   <- EE: I/O map, wiring diagram, HMI/GUI (hmi/ sorting, hmi-tower/ tower PC, hmi-weintek/ tower touch panel)
├── docs/
│   ├── workcell-setup.md         <- cell layout, nozzle TCP offset, taught points, robot I/O
│   ├── simulation-plan.md        <- Task 0 plan: simulator, layout, shot list, schedule
│   └── process-log.md            <- PROCESS LOG: dated entry for every session
├── reference/PickPlaceDEMO/      <- original course demo, unchanged
└── media/                        <- photos, screenshots and GIFs of the runs
```

Every task folder has its own `README.md` with the flow, the settings to verify in the lab, and a test-results section.

## How to run a task

1. Copy the task's project folder (for example `task1-pick-and-place/PickPlace/`) to the lab PC.
2. In RC+ 5: **Project > Open** and select the `.sprj` file. If RC+ refuses the renamed project, use **Project > Import** on the same folder, or create a new project and add `Main.prg` and `Points.pts` to it.
3. **Project > Rebuild**, check the points against [`docs/workcell-setup.md`](docs/workcell-setup.md), then run `main` from the Run window, first at low power.

All task projects share the same taught points (`Points.pts`). When a point is re-taught in the lab, copy the updated `Points.pts` into every project folder and note it in the [process log](docs/process-log.md).

To run a program in the RC+ Simulator instead of on the robot, see the simulation switches in [`docs/simulation-plan.md`](docs/simulation-plan.md) and revert them before the lab.

The simulator projects in [`task0-simulation/scripts/`](task0-simulation/scripts/) are copies of the lab programs with the same motion plus simulation switches (captions, cycle timer, no-sensor mode for Task 3), so their `Main.prg` differs from the lab version on purpose. The differences are listed in [`task0-simulation/scripts/README.md`](task0-simulation/scripts/README.md). Never copy them to the robot.

## Videos

| Video | Link |
|-------|------|
| Task 0: simulation of Tasks 1–2 (draft, Task 3 pending) | [`task0-simulation/video/Task0_simulation_tasks1-2.mp4`](task0-simulation/video/Task0_simulation_tasks1-2.mp4) (2 min 15 s, Task 2 at 3x) |
| Task 1: lab run (real robot, 2026-12-10) | [youtube.com/shorts/xtuRv4Cfico](https://youtube.com/shorts/xtuRv4Cfico) |
| Task 2: lab run (real robot, 2026-12-10) | [youtu.be/awt5ldn32R8](https://youtu.be/awt5ldn32R8) |
| Task 3: lab run | _(add link)_ |

Videos are linked, not committed, to keep the repository small (files over ~50 MB do not belong in git).

## Team

Roles for the evaluation:

| Member | Role | Main material |
|--------|------|---------------|
| Ruben Vera | Mechanical | [`mechanical/`](mechanical/) |
| Rafael Pereira | User interface | [`electrical/hmi/`](electrical/hmi/) |
| Emmanuel Acosta | Electrical | [`electrical/`](electrical/) |
| Ivan Arce | GitHub | this README, [`docs/process-log.md`](docs/process-log.md) |
| Mauricio Olmedo | Robot | [`task1-pick-and-place/`](task1-pick-and-place/), [`task2-stacking/`](task2-stacking/), [`task3b-sorting-by-type/`](task3b-sorting-by-type/) |

## Tools

Epson C3-A600S 6-axis manipulator, RC180 robot controller, Epson RC+ 5.0 v5.4.7 (SPEL+), EPSON RC+ Simulator. Course material: AMR UPTU Robot Lab W4–W7, W05 Challenge, W13 final-exam brief.
