# Mechanical design: 3D-printed parts for Task 3

W13 brief: "mechanical 3D-printed parts", 10 points of Task 3.

## Printed and used in the cell

These two parts were 3D-printed and used by the team in the lab (STL files as printed):

| Part | File | Size (X × Y × Z) | Preview |
|------|------|------------------|---------|
| Storage box lid, 100 × 100 mm | [`printed/storage_box_lid_100x100.stl`](printed/storage_box_lid_100x100.stl) | 100 × 100 × 10 mm | ![lid](printed/storage_box_lid_100x100.png) |
| Flat plate | [`printed/plate_100x100x2.stl`](printed/plate_100x100x2.stl) | 100 × 100 × 2.1 mm | ![plate](printed/plate_100x100x2.png) |

## Parts handled by the robot

The tower task stacks the course's official parts (drawings in the course material):

| Part | Dimensions | Source |
|------|-----------|--------|
| Token | Ø20 −0.35/−0.45 mm (mean 19.6), 6 ± 0.03 mm thick, C1 chamfer | Token Drawing ("Cylinder") |
| Block | 20 × 24 −0.35/−0.45 mm, 4 × R4 corners, 6 ± 0.03 mm thick, C1 chamfer | Block Drawing |
| Alignment-infeed fixture | 72 × 48 × 10 mm, M6 at (6, 40) and (66, 10) | Alignment-Infeed Fixture Drawing |
| Part rack (tray) | 110 × 60 × 10 mm, 3 token + 3 block pockets, pitch 30 mm, 2 × M6 100 mm apart | Part Tray Drawing |

A tower of 5 parts is 30 mm high; with 10 tokens and 10 blocks the robot builds at most four towers of 5 parts at the corners of a 55 mm square on a 99 × 99 mm base plate (see [`../task3-tower-build-disassembly/`](../task3-tower-build-disassembly/)).

## Printing
| Setting | Recommendation |
|---------|----------------|
| Material | PETG or PLA |
| Layer height | 0.2 mm |
| Orientation | flat on the large face, no supports |
| Elephant's foot | enable compensation (≈0.15 mm) |
