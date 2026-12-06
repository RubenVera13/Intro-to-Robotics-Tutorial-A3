# Intro to Robotics Tutorial A3: Epson robot tasks

Programs for the Epson robot (Epson RC+ 5.4.7, SPEL+), using a **vacuum nozzle** as end effector:

| Task | Folder | What it does |
|------|--------|--------------|
| 0 | [`task0-simulation`](task0-simulation/) | RC+ Simulator layout of Tasks 1–3, simulation run scripts, video kit |
| 1 | [`task1-pick-and-place`](task1-pick-and-place/) | Infeed stack → alignment fixture → tray slots |
| 2 | [`task2-stacking`](task2-stacking/) | Builds one alternating stack of blocks and tokens |
| 3 | [`task3-custom-function`](task3-custom-function/) | Pick and place with vacuum-sensor verification, retry and run report |
| 3B | [`task3b-sorting-by-type`](task3b-sorting-by-type/) | Sorting by type: mixed infeed, part identified with a vacuum corner probe, tokens and blocks sent to separate tray columns |

## Repository structure

```
.
├── README.md                    <- you are here
├── docs/
│   ├── workcell-setup.md        <- cell layout, nozzle TCP offset, points, I/O map
│   ├── process-log.md           <- dated log of every lab session
│   └── simulation-plan.md       <- Task 0 plan: simulator layout, video, schedule to 12/11
├── task1-pick-and-place/
│   ├── README.md
│   └── PickPlace/               <- complete RC+ 5 project (open PickPlace.sprj)
├── task2-stacking/
│   ├── README.md
│   └── Stacking/                <- complete RC+ 5 project (open Stacking.sprj)
├── task3-custom-function/
│   ├── README.md
│   └── Custom/                  <- complete RC+ 5 project (open Custom.sprj)
├── task3b-sorting-by-type/
│   ├── README.md
│   └── Sorting/                 <- complete RC+ 5 project (open Sorting.sprj)
├── reference/PickPlaceDEMO/     <- original course demo, unchanged
└── media/                       <- photos and GIFs of the runs
```

## How to run a task

1. Copy the task's project folder (for example `task1-pick-and-place/PickPlace/`) to the lab PC.
2. In RC+ 5: **Project > Open** and select the `.sprj` file. If RC+ refuses the renamed project, use **Project > Import** on the same folder, or create a new project and add `Main.prg` and `Points.pts` to it.
3. **Project > Rebuild**, check the points against [`docs/workcell-setup.md`](docs/workcell-setup.md), then run `main` from the Run window, first at low power.

All task projects share the same taught points (`Points.pts`). When a point is re-taught in the lab, copy the updated `Points.pts` into all project folders and note it in the [process log](docs/process-log.md).

## Team

- Rubén
- _(add team members)_
