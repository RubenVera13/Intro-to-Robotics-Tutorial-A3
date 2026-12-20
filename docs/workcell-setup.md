# Work cell setup

Fill in the values measured in the lab. Items marked **VERIFY** are assumptions taken from the course demo.

## Robot and software
- Robot: **Epson C3-A600S** (ProSix C3, 6-axis, 600 mm arm length to the P point, standard model with brakes on J2, J3 and J5), read from the model plate
- Controller: Epson **RC180**
- Controller software: Epson RC+ 5.0 (v5.4.7)
- End effector: vacuum nozzle

## Reach check (C3-A600S)
The 600 mm arm length is measured from the Joint #1 axis to the **P point** (intersection of the J4/J5/J6 axes). With the nozzle pointing straight down (W = ±180°) the P point is directly above the TCP, so a target is out of range when its horizontal distance √(X² + Y²) exceeds 600 mm; near the table the usable radius is smaller, because the P point then sits well below the shoulder (J2). With the points re-taught on 2026-12-10 the whole cell lies within 520 mm of the robot axis.

| Target | X, Y (mm) | Radius (mm) | Assessment |
|--------|-----------|------------:|------------|
| Infeed_Token / Infeed_Block | 389.3, 97.3 / 391.5, 70.8 | 401.2 / 397.8 | OK |
| Align_Token / Align_Block | 387.5, 257.9 / 389.9, 231.9 | 465.5 / 453.7 | OK |
| Tray_Token slots 0–2 (Task 1, pitch −30 along X) | 487.3 → 427.3, 153.5 | 510.9 → 454.1 | OK |
| Tray_Block slots 0–2 (Task 1, pitch +30 along X) | 427.0 → 487.0, 182.4 | 464.3 → 520.0 | OK |
| Task 2 stack (at Tray_Token, up to Z 120) | 487.3, 153.5 | 510.9 | OK, ran on 2026-12-10 |

**At the exam** the tray position is assigned on the day: keep every pocket within about **560 mm** of the robot axis, and teach slot 0 and the last slot of each row with Tool 1 (`Tray_Token`/`P8`, `Tray_Block`/`P12`). The Task 1 program computes the pitch vectors from those points, so the tray may be rotated; see the [Task 1 README](../task1-pick-and-place/README.md). Confirm by jogging to the farthest pocket before running.

The earlier analysis with the 2023 demo points (block slot 2 at 616.5 mm, out of range) no longer applies.

## Coordinate systems
| Frame | Definition | Value |
|-------|-----------|-------|
| World (Local 0) | Robot base | default |
| Local 1 | _(if used)_ | |
| Tool 0 | J6 flange | default |
| Tool 1 (vacuum nozzle) | Nozzle tip offset from J6 | `TLSet(1)` has W = 180 (confirmed in the lab 2026-12-10); X, Y, Z offsets: read from Robot Manager > Tools |

## Taught points (Points.pts)
| No. | Label | X | Y | Z | U | V | W | Use |
|----:|-------|---:|---:|---:|---:|---:|---:|-----|
| P0 | HOME | 0 | 350 | 505 | 90 | 0 | 0 | Home |
| P2 | Infeed_Token | 389.264 | 97.312 | 1.213 | 0 | 0 | 0 | Bottom token of the infeed stack |
| P3 | Infeed_Block | 391.458 | 70.756 | 1.090 | 0 | 0 | 0 | Bottom block of the infeed stack |
| P4 | Align_Token | 387.548 | 257.943 | 3.396 | 0 | 0 | 0 | Token alignment fixture |
| P5 | Align_Block | 389.940 | 231.914 | 2.877 | 0 | 0 | 0 | Block alignment fixture |
| P6 | Tray_Token | 487.257 | 153.506 | 3.596 | 0.001 | 0 | 0 | First token tray slot; also the default stack base (Task 2) |
| P7 | Tray_Block | 427.014 | 182.372 | 2.953 | 0.001 | 0 | 0 | First block tray slot |
| P10 | Retract_Safe | 350.732 | 258.670 | 137.810 | 0 | 0 | 0 | Safe position at start and end (nozzle down) |
| P11 | Retract_Align | 0 | 0 | 0 | 0 | 0 | 0 | Not taught; not used by any program |
| P13 | P_0 | −35.866 | 228.802 | 322.275 | 56.607 | −61.024 | −180 | Local 1; not used by any program |

Re-taught in the lab on **2026-12-10** with **Tool 1** active (file timestamp 2026/12/10 02:17). `TLSet(1)` has W = 180, so with Tool 1 selected a nozzle-down pose reads W = 0; points taught with Tool 0 (W = ±180, the 2023 demo values) do not match the programs, which all run `Tool TOOL_NOZZLE` = 1. The same `Points.pts` is in every task project (`reference/PickPlaceDEMO` keeps the original demo file).

## Part and layout parameters (the `#define` values at the top of each Main.prg)
| Parameter | Value | Notes |
|-----------|------:|-------|
| Token thickness `TOKEN_H` | 6.0 mm | measure |
| Block thickness `BLOCK_H` | 6.0 mm | measure |
| Parts per infeed stack | Task 1 / 3: 3 tokens, 3 blocks; Task 2: 10 tokens, 10 blocks | Task 2 infeeds are 60 mm tall |
| Tray slot pitch | X −0.05 mm, Y −30.0 mm | |
| Approach height `CLEAR_Z` | 50 mm | |
| Task 2 travel plane `TravelZ` | highest object + `CLEAR_Z` | ≈ Z 116 mm at the start, ≈ Z 172 mm at the last layer (demo points); check with `main1` |
| Task 2 final stack height | 120 mm (20 × 6 mm) | |

## I/O map
| Signal | Type | Bit | Notes |
|--------|------|----:|-------|
| Vacuum on/off | Output | 8 | from demo |
| Vacuum pressure sensor (part held) | Input | 13 | **PLACEHOLDER**, set `VAC_IN` in Task 3 |
| Cylinder Y out / in | Input | 8 / 9 | IOLabels.dat (not used) |
| Cylinder X in / out | Input | 10 / 11 | IOLabels.dat (not used) |
| Gripper open | Input | 12 | IOLabels.dat (not used with the nozzle) |
| Lab I/O box: green START / red STOP / blue AUTO / white MANUAL / orange RESET | Input | 0 / 4 / 5 / 6 / 7 (pins 2, 6, 7, 8, 9) | Course remote-input numbers; **VERIFY** cable positions. Control Device = PC |
| Air pressure switch (optional) | Input | 16 (pin 35) | Task 3, optional, not fitted |
| I/O box buzzer (yellow wire) | Output | 9 (pin 30) | not used: OUT 9 drives a cylinder in the lab cell |

Complete Task 3 electrical design (I/O box, memory bits, wiring diagram, HMI): [`electrical/README.md`](../electrical/README.md).
