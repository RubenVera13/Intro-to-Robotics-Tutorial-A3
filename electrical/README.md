# Electrical design (EE): I/O, wiring and HMI for Task 3

**Deliverable (10 points, part of Task 3):** I/O assignment, wiring diagram, operator buttons and HMI/GUI.

The robot-side I/O table (vacuum output, pressure-sensor input) is kept in [`../docs/workcell-setup.md`](../docs/workcell-setup.md#io-map); this folder documents the complete electrical design.

## Folder layout

| Folder | Contents |
|--------|----------|
| `wiring/` | Wiring diagram (PDF/PNG and source) |
| `hmi/` | HMI/GUI: RC+ operator form or TCP/IP PC application |

## Contents (to be filled in)

| Item | Status |
|------|--------|
| I/O map: Start, Stop, Reset, Auto/Manual, indicators, vacuum, sensor | pending |
| Wiring diagram | pending |
| HMI/GUI and how to run it | pending |
| Behaviour on unexpected events (power cut, pneumatic loss, E-stop) and recovery from robot memory | pending |

The SPEL+ code that reads the buttons lives in the Task 3 project, [`../task3b-sorting-by-type/Sorting/`](../task3b-sorting-by-type/Sorting/).
