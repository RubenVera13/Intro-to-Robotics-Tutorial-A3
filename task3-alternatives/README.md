# Task 3: alternatives that were not selected

These two Task 3 designs were developed before the team chose the tower task ([`../task3-tower-build-disassembly/`](../task3-tower-build-disassembly/)). They are kept to document the design process; they are **not** the graded Task 3 program.

| Folder | Idea | Why it was not selected |
|--------|------|-------------------------|
| [`sorting-by-type/`](sorting-by-type/) | Mixed feeder of tokens and blocks, each part sent to its own tray column; tray status in `Global Preserve` memory; lab I/O box and PC HMI | Needs a declared loading order: the cell has no vacuum sensor (confirmed 2026-12-19), and a vacuum corner probe cannot tell a Ø20 token from a 20 × 24 block (see [`../mechanical/drawings/probe_check.txt`](../mechanical/drawings/probe_check.txt)) |
| [`vacuum-check-retry/`](vacuum-check-retry/) | Task 1 pick and place with vacuum-sensor pick verification, one retry and a run report | Also depends on the missing vacuum sensor |

The 3D-printed parts in [`../mechanical/`](../mechanical/), the wiring diagram in [`../electrical/wiring/`](../electrical/wiring/) and the PC HMI in [`../electrical/hmi/`](../electrical/hmi/) were designed for the sorting task. The I/O box wiring and operator buttons are the same in the tower task.
