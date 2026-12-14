# Task 0: RC+ Simulator layout specification

This sheet describes every object to place in the Epson RC+ Simulator for the Task 1, Task 2 and Task 3 layouts, with sizes and positions derived from the taught points in `Points.pts`. The numbers come from [`make_layout.py`](make_layout.py), which writes [`layout-objects.csv`](layout-objects.csv) and the top views [`layout-top-task1.svg`](layout-top-task1.svg) (Task 1) and [`layout-top.svg`](layout-top.svg) (Tasks 2 and 3). When points are re-taught or parts are measured, change the constants at the top of the script, run it again, and copy the new values.

All three layouts use the same 2 × 3 tray with the slots along X; they differ only in the parts loaded and the feeder wall.

| Task 1 | Tasks 2 and 3 (Task 3 mixed-feeder wall shown) |
|---|---|
| ![Task 1 top view](layout-top-task1.svg) | ![Task 2/3 top view](layout-top.svg) |

## 1. Robot, tool and points

| Item | Setting | Source / status |
|---|---|---|
| Virtual controller | **Setup > PC to Controller Communications > Add**, type *virtual*, then select it in the Connection list | `docs/simulation-plan.md` §2.1 |
| Robot model | **Epson C3-A600S** (ProSix C3, 6-axis, 600 mm), the lab robot, on an RC180 controller (RC+ 5.0 v5.4.7). Select it when adding the virtual controller; if the list only offers the C3 family without the brake suffix, pick the C3 600 mm standard (S) model | Confirmed from the model plate, 2026-12-06 |
| Robot base | World origin (0, 0, 0), no rotation. Z = 0 is the plane the points are taught in | |
| Tool 1 (nozzle TCP) | Copy the Tool 1 values of the lab controller (**Robot Manager > Tools**) | **MEASURE**; the programs use `Tool 1` (`TOOL_NOZZLE`) |
| Points | Each simulation project in [`../scripts/`](../scripts/) already contains the shared `Points.pts`; check it loads in **Robot Manager > Points** | Re-taught in the lab on 2026-12-10 with Tool 1 (W = 0 for nozzle down) |
| Hand | `Nozzle` cylinder, Ø 8 × 60 mm, attached to the flange so its tip coincides with Tool 1 | **MEASURE** diameter and length |

## 2. Conventions

- All positions are in the world (robot base) frame, in mm and degrees.
- `centre_x/y/z` is the **geometric centre** of the object. `bottom_z` is the Z of its bottom face.
- **Check the reference point once** before entering the table: add a test box of 100 × 100 × 100 mm at position (0, 0, 0). If it extends 50 mm below the robot base plane, RC+ places objects by their centre: use `centre_z`. If it sits on the plane, RC+ uses the bottom face: use `bottom_z`. Delete the test box.
- A taught point is the nozzle tip touching the **top face** of a part. A part at infeed level *n* therefore has its top face at `point Z + n × 6 mm`.
- Derived heights with the points re-taught on 2026-12-10: tray pocket floor Z = −2.40, tray top Z = 1.60, **table top Z = −8.40**.
- In RC+ 7 the object properties are named PositionX/Y/Z, RotationX/Y/Z, Width/Depth/Height (or SizeX/Y/Z), Color and Collision Check; RC+ 5.4 may label them differently. The CSV column order follows the same sequence.

## 3. Fixed objects (identical in all three layouts)

| Object | Type | Size X × Y × Z (mm) | Centre X, Y, Z | Collision | Notes |
|---|---|---|---|---|---|
| `Table` | box | 400 × 500 × 20 | 500, 50, −18.4 | yes | Work plane |
| `Tray` | box | 100.24 × 68.87 × 10 | 457.14, 167.94, −3.4 | yes | 2 × 3 pockets along X; pocket floor Z −2.4 |
| `Infeed_Base` | box | 34.69 × 64.56 × 3.49 | 388.61, 83.03, −6.66 | yes | One base for both stacks (they are only 27 mm apart); top = bottom face of level 0 |
| `Align_Base` | box | 36.89 × 68.53 × 5.28 | 385.99, 243.68, −5.76 | yes | One base for both fixture pockets; the token pocket floor is 0.5 mm higher than the block pocket (insert) |
| `Align_WallX` | box | 4 × 68.53 × 10 | 402.44, 243.68, 1.88 | yes | Stop wall on +X for both parts (the alignment pushes +X) |
| `Align_Block_WallY` | box | 30 × 4 × 10 | 389.94, 217.41, 1.88 | yes | Stop wall on −Y for the block (push −Y) |
| `Nozzle` | cylinder | Ø 8 × 60 | on the flange | yes | Hand, see §1 |

Tray slots run **along X** in all three tasks (as taught and run in the lab on 2026-12-10): token slots at `Tray_Token` X +0, −30, −60 mm (X 487.3, 457.3, 427.3 at Y 153.5) and block slots at `Tray_Block` X +0, +30, +60 mm (X 427.0, 457.0, 487.0 at Y 182.4). Task 1 and Task 3B use the same settings (`TOKEN_PITCH_X/Y` = −30 / 0, `BLOCK_PITCH_X/Y` = +30 / 0); Task 2 builds its stack on token slot 0. The farthest slot is 520 mm from the robot axis, within reach; see [`docs/workcell-setup.md`](../../docs/workcell-setup.md#reach-check-c3-a600s). If `Tray_Token` and `Tray_Block` are re-taught again, re-run `make_layout.py`.

## 4. Objects per layout

The infeed wall height follows the number of parts loaded in that task (stack height + 5 mm), so that the `Go` moves at `CLEAR_Z` above the current level clear it. Parts are layout objects with collision check **off** (they touch the nozzle by design). Colours: tokens red, blocks yellow.

### Task 1 layout (pick and place, 3 + 3 parts)

| Object | Type | Size (mm) | Centre X, Y | Centre Z |
|---|---|---|---|---|
| `Infeed_BackWall` | box | 4 × 64.56 × 23 | 403.96, 83.03 | 6.59 |
| `T1_Token1` … `T1_Token3` | cylinder | Ø 20 × 6 | 389.26, 97.31 | −1.79, 4.21, 10.21 |
| `T1_Block1` … `T1_Block3` | box | 20 × 24 × 6 | 391.46, 70.76 | −1.91, 4.09, 10.09 |

The robot picks the top part first (level 2 = `T1_Token3`) and places it in tray slot 2. For the exam the tray position is assigned on the day: only `Tray_Token` and `Tray_Block` change.

### Task 2 layout (stacking, 10 + 10 parts)

| Object | Type | Size (mm) | Centre X, Y | Centre Z |
|---|---|---|---|---|
| `Infeed_BackWall` | box | 4 × 64.56 × 65 | 403.96, 83.03 | 27.59 |
| `T2_Token1` … `T2_Token10` | cylinder | Ø 20 × 6 | 389.26, 97.31 | −1.79 + 6 × (n − 1) |
| `T2_Block1` … `T2_Block10` | box | 20 × 24 × 6 | 391.46, 70.76 | −1.91 + 6 × (n − 1) |

The stack is built in tray token slot 0 (`STACK_BASE = Tray_Token`, X 487.3, Y 153.5), 20 parts and 120 mm high. Run `main1` (reach check) once before `main`.

### Task 3 layout (Task 3B sorting by type, mixed feeder)

| Object | Type | Size (mm) | Centre X, Y | Centre Z |
|---|---|---|---|---|
| `Infeed_WallY` | box | 30 × 4 × 41 | 391.46, 56.26 | 15.59 |
| `T3_L0_Block` | box | 20 × 24 × 6 | 391.46, 70.76 | −1.91 |
| `T3_L1_Token` | cylinder | Ø 20 × 6 | 391.46, 70.76 | 4.09 |
| `T3_L2_Token` | cylinder | Ø 20 × 6 | 391.46, 70.76 | 10.09 |
| `T3_L3_Block` | box | 20 × 24 × 6 | 391.46, 70.76 | 16.09 |
| `T3_L4_Token` | cylinder | Ø 20 × 6 | 391.46, 70.76 | 22.09 |
| `T3_L5_Block` | box | 20 × 24 × 6 | 391.46, 70.76 | 28.09 |

The mixed stack follows `PART_SEQ = "BTTBTB"` (bottom first), the same string as in `SimTask3`. Do not place the token parts of Tasks 1 and 2 in this layout. The wall is on −Y instead of +X so that the optional vacuum corner probe (`PROBE_DX`/`PROBE_DY` ≈ +7/+9 mm, off by default since PR #7) would not hit it: it puts the 8 mm nozzle past the +X edge of the block. When the 3D-printed mixed feeder exists, replace these primitives with its STEP/STL file.

## 5. Making the parts follow the nozzle (SimSet)

SPEL+ has a `SimSet` statement ("sets the object settings, operations, and robot motions of simulator") and a `SimGet` function ([SPEL+ command summary](https://download.epson.biz/robots/us/data/html/SPEL/en/020/020-010/020-010-010.html)). The [RC+ 7.5.1 release notes](https://files.support.epson.com/far/docs/epsonrc_751_releasenotes.pdf) refer to its **Pick, Place and SetParent** properties, which attach an object to the hand and release it. I could not open the full language reference to confirm the exact syntax, and RC+ 5.4 may not have the statement at all, so the simulation programs keep it switched off:

1. In RC+, press F1 or open **Help > SPEL+ Language Reference > SimSet**. If it is missing, skip to step 4.
2. Copy the example that uses **Pick** into `SimAttach` and the one that uses **Place** into `SimDetach`, at the lines marked `>>> SimSet ... <<<` in each `Main.prg`. The object names to use are in `obj$` / `HeldObj$` and match the names in §4. If `SimSet` only accepts a literal object name, not a string variable, use a `Select obj$` … `Case` … `Send` block with one line per part.
3. Uncomment `#define SIM_OBJECTS`, rebuild, and run Task 1 first.
4. **If SimSet is not available**, leave the parts static. The nozzle path, the `[pick]` / `[release]` lines in the Run window and the video captions still show the sequence, which satisfies "build the layout and make a video".

## 6. Checks before recording

- [ ] All fixed objects placed; collision check on for table, tray, bases and walls.
- [ ] Each task runs to the end with no collision warning (Task 2: `main1` first).
- [ ] The nozzle tip touches the top face of the right part at every pick (zoom in on the first pick of each task). If it stops above or inside the part, the Tool 1 offset or the reference point (§2) is wrong.
- [ ] Screenshots `layout-top.png` and `layout-iso.png` saved in this folder.
