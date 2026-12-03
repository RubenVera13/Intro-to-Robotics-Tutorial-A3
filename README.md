# Intro to Robotics Tutorial A3: Epson robot tasks

Three programs for the Epson robot (Epson RC+ 5.4.7, SPEL+), using a **vacuum nozzle** as end effector:

| Task | Folder | What it does |
|------|--------|--------------|
| 1 | [`task1-pick-and-place`](task1-pick-and-place/) | Infeed stack → alignment fixture → tray slots |
| 2 | [`task2-stacking`](task2-stacking/) | Builds one interleaved stack of 10 blocks and 10 tokens (20 parts) |
| 3 | [`task3-custom-function`](task3-custom-function/) | Pick and place with vacuum-sensor verification, retry and run report |

## Repository structure

```
.
├── README.md                    <- you are here
├── docs/
│   ├── workcell-setup.md        <- cell layout, nozzle TCP offset, points, I/O map
│   └── process-log.md           <- dated log of every lab session
├── task1-pick-and-place/
│   ├── README.md
│   └── PickPlace/               <- complete RC+ 5 project (open PickPlace.sprj)
├── task2-stacking/
│   ├── README.md
│   └── Stacking/                <- complete RC+ 5 project (open Stacking.sprj)
├── task3-custom-function/
│   ├── README.md
│   └── Custom/                  <- complete RC+ 5 project (open Custom.sprj)
├── reference/PickPlaceDEMO/     <- original course demo, unchanged
└── media/                       <- photos and GIFs of the runs
```

## How to run a task

1. Copy the task's project folder (for example `task1-pick-and-place/PickPlace/`) to the lab PC.
2. In RC+ 5: **Project > Open** and select the `.sprj` file. If RC+ refuses the renamed project, use **Project > Import** on the same folder, or create a new project and add `Main.prg` and `Points.pts` to it.
3. **Project > Rebuild**, check the points against [`docs/workcell-setup.md`](docs/workcell-setup.md), then run `main` from the Run window, first at low power.

All three projects share the same taught points (`Points.pts`). When a point is re-taught in the lab, copy the updated `Points.pts` into all three project folders and note it in the [process log](docs/process-log.md).

## Team

- Rubén
- _(add team members)_
