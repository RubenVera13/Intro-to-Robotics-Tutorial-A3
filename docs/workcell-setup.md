# Work cell setup

Fill in the values measured in the lab. Items marked **VERIFY** are assumptions taken from the course demo.

## Robot and software
- Robot: **Epson C3-A600S** (ProSix C3, 6-axis, 600 mm arm length to the P point, standard model with brakes on J2, J3 and J5), read from the model plate
- Controller: Epson **RC180**
- Controller software: Epson RC+ 5.0 (v5.4.7)
- End effector: vacuum nozzle

## Reach check (C3-A600S)
The 600 mm arm length is measured from the Joint #1 axis to the **P point** (intersection of the J4/J5/J6 axes). With the nozzle pointing straight down (W = ±180°) the P point is directly above the TCP, so a target is out of range when its horizontal distance √(X² + Y²) exceeds 600 mm; near the table the usable radius is smaller, because the P point then sits well below the shoulder (J2). The farthest point actually taught on this robot is `Tray_Block` at **556.9 mm**.

| Target | X, Y (mm) | Radius (mm) | Assessment |
|--------|-----------|------------:|------------|
| Infeed_Token / Infeed_Block | 468.7, −83.8 / 469.8, −109.2 | 476.1 / 482.4 | OK |
| Align_Token / Align_Block | 469.6, 219.1 / 470.4, 194.3 | 518.2 / 509.0 | OK |
| Tray_Token slots 0–2 (Task 1, pitch X −30) | 519.7 → 459.7, 67.2 | 524.0 → 464.6 | OK |
| Task 2 stack (at Tray_Token, up to Z 120) | 519.7, 67.2 | 524.0 | OK |
| Tray_Block slot 0 (taught) | 552.6, 69.4 | 556.9 | OK, taught on the robot |
| Tray_Block slot 1 (Task 1, pitch X +30) | 582.6, 69.4 | 586.7 | **Marginal**: beyond anything taught; check in the simulator and by jogging |
| Tray_Block slot 2 (Task 1, pitch X +30) | 612.6, 69.4 | **616.5** | **Out of range**: the P point would have to be 16.5 mm beyond the 600 mm arm length |
| Tray slots, Task 3 / 3B (pitch Y −30) | 552.6 → 552.5, 69.4 → 9.4 | 556.9 → 552.6 | OK |

**Consequence for Task 1:** with the demo points, the block row cannot run 60 mm further in +X. When the tray is placed and re-taught at the exam, keep every pocket within about **560 mm** of the robot axis (the demo's proven radius): place the tray at least 60 mm closer to the robot, or orient it so the slots run along Y (as in Task 3), and re-teach `Tray_Token`/`Tray_Block` (and the pitch signs) accordingly. Confirm by jogging to the farthest pocket before running.

## Coordinate systems
| Frame | Definition | Value |
|-------|-----------|-------|
| World (Local 0) | Robot base | default |
| Local 1 | _(if used)_ | |
| Tool 0 | J6 flange | default |
| Tool 1 (vacuum nozzle) | Nozzle tip offset from J6 | X = _, Y = _, Z = _ (**VERIFY** that Tool 1 is the nozzle) |

## Taught points (Points.pts)
| No. | Label | X | Y | Z | U | Use |
|----:|-------|---:|---:|---:|---:|-----|
| P0 | HOME | 0 | 350 | 505 | 90 | Home |
| P2 | Infeed_Token | 468.691 | -83.799 | 11.600 | 0 | Bottom token of the infeed stack |
| P3 | Infeed_Block | 469.841 | -109.232 | 11.610 | -43.675 | Bottom block of the infeed stack |
| P4 | Align_Token | 469.589 | 219.135 | 11.911 | 0 | Token alignment fixture |
| P5 | Align_Block | 470.411 | 194.307 | 10.488 | -43.675 | Block alignment fixture |
| P6 | Tray_Token | 519.699 | 67.168 | 2.268 | 0 | First token tray slot; also the default stack base (Task 2) |
| P7 | Tray_Block | 552.564 | 69.375 | 2.258 | -133.675 | First block tray slot |
| P10 | Retract_Safe | 350 | 0 | 405 | 0 | Safe position at start and end |

Values are from the demo (taught 2023). Re-teach and update this table in lab session 1.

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
| Air pressure switch (optional) | Input | 16 (pin 35) | Task 3B, not fitted yet |
| I/O box buzzer (yellow wire) | Output | 9 (pin 30) | **PLACEHOLDER**, Task 3B |

Complete Task 3 electrical design (I/O box, memory bits, wiring diagram, HMI): [`electrical/README.md`](../electrical/README.md).
