# Weintek panel for the ABCD towers, v2 (second screen "TOWERS ABCD")

Panel side of [`task3c-tower-disassembly/TowerABCD/`](../../task3c-tower-disassembly/TowerABCD/). The operator chooses which towers to build (**TW1..TW4**), the composition and height of each one, starts the build, sees the four towers grow on the screen, and disassembles them when wanted. Same route as the Tower panel ([`README.md`](README.md)): EBPro Free Protocol device `RC180`, one periodic macro, controller port #201. All screen texts are in English.

| File | Purpose |
|------|---------|
| [`TowerPanelABCD.emtp`](TowerPanelABCD.emtp) / [`.exob`](TowerPanelABCD.exob) | EBPro V6.10.02.497 project and compiled download file (v2) |
| [`tower_abcd_macro.txt`](tower_abcd_macro.txt) | Macro `TowerABCD` v2 (tower selection, composition, PANEL decoding) |
| [`ABCD_PROTOCOL.md`](ABCD_PROTOCOL.md) | Commands `TOWERS`, `DISASM`, `AUTODIS` and the 65-character `PANEL` line (v2) |
| [`abcd_mock.py`](abcd_mock.py) | Controller stand-in that runs the TowerABCD v2 job logic (power cut included) |
| [`abcd_panel_emulator.py`](abcd_panel_emulator.py) | Python copy of the macro; `--selftest` runs 50 scripted checks against the mock |
| [`screen_abcd.png`](screen_abcd.png) | v1 planning drawing (top view); the as-built screen is described below |

The Tower project and `TowerPanel.emtp` stay unchanged. The ABCD panel only talks to the TowerABCD program, so download the panel project that matches the program on the controller.

## Naming convention

| Panel | Controller | Position (Local 4, from `Stack_Base`) | Build order | Disassembly order |
|-------|-----------|----------------------------------------|-------------|-------------------|
| TW1 | corner A | (-30, -30) mm | 1st | 4th |
| TW2 | corner B | (+30, -30) mm | 2nd | 3rd |
| TW3 | corner C | (+30, +30) mm | 3rd | 2nd |
| TW4 | corner D | (-30, +30) mm | 4th | 1st |

A recipe is written bottom part first with `T` (token) and `B` (block), at most 5 parts per tower; all towers together at most 10 tokens and 10 blocks.

## Composition patterns (multi-state switch per tower, LW-230..233)

| Value | Label | Recipe for height 5 |
|------:|-------|---------------------|
| 0 | ALT-T | `TBTBT` (token at the bottom, alternating) |
| 1 | ALT-B | `BTBTB` (block at the bottom, alternating) |
| 2 | ALL-T | `TTTTT` |
| 3 | ALL-B | `BBBBB` |
| 4 | CUSTOM | typed by the operator in the recipe field |

The height (1..5, numeric input LW-234..237) cuts the pattern. A tower that is OFF sends `-`.

## Presets (load the selection only; SEND TOWERS still has to be pressed)

| Button | Address | Selection | Parts |
|--------|---------|-----------|-------|
| ALT x5 | LB-107 | TW1..TW4 ON, ALT-T / ALT-B / ALT-T / ALT-B, 5 layers (also the power-on default) | 10 T + 10 B |
| SOLID x5 | LB-108 | TW1..TW4 ON, ALL-T / ALL-B / ALL-T / ALL-B, 5 layers | 10 T + 10 B |
| ALT x3 | LB-109 | TW1..TW4 ON, ALT-T / ALT-B / ALT-T / ALT-B, 3 layers | 6 T + 6 B |
| TW1+TW3 | LB-110 | TW1 and TW3 only, ALT-T, 5 layers | 6 T + 4 B |

## Addresses

| Address | Type | Meaning | Object on screen 11 |
|---------|------|---------|--------|
| LB-100..102 | bit | START / STOP / RESET | Set Bit |
| LB-107..110 | bit | presets above | Set Bit, enabled by LB-201 |
| LB-111 | bit | SEND TOWERS: `TOWERS <TW1>,<TW2>,<TW3>,<TW4>` | Set Bit, enabled by LB-201 |
| LB-112 | bit | DISASSEMBLE (`DISASM`) | Set Bit, enabled by LB-202 |
| LB-113 / LB-114 | bit | AUTO-DIS ON / AUTO-DIS OFF (`AUTODIS 1/0`) | Set Bit |
| LB-120..123 | bit | TW1..TW4 selected | Toggle switch "TWn OFF / TWn ON" |
| LB-130..133 | bit | recipe field of TWn editable (selected, CUSTOM, towers may be changed) | written by the macro |
| LB-200 / 201 / 202 | bit | comm OK / towers may be changed (IDLE + EMPTY) / may be disassembled (IDLE + BUILT) | enable bits |
| LB-203 / 204 | bit | auto-disassemble on / disassembly goes to the infeeds | written by the macro |
| LW-210 / 213 / 216 / 219 | ASCII, 3 words | recipe of TW1..TW4 (composed by the macro unless CUSTOM) | ASCII input |
| LW-230..233 | word | composition pattern of TW1..TW4 | Multi-state switch, 5 states |
| LW-234..237 | word | height of TW1..TW4 (1..5) | Numeric input |
| LW-238 | word | 4545 once the defaults are loaded | none |
| LW-240 / 241 | word | tokens / blocks needed by the selected towers | none (optional numeric) |
| LW-500 + 6c + l | word | tower lamp, tower c (0 = TW1), layer l 0..4 (bottom = 0) | Word lamp, 6 states |
| LW-301..305, 316..321, 332..334, 341, 350..357, 360, 400 | word | status words as in [`README.md`](README.md) | top row lamps, message line |
| LW-370..374, LW-376 | word | screen 10 tower = the active tower, LW-376 its index | Word lamps on screen 10 |
| LW-380..383 | word | parts placed at TW1..TW4 | none (optional numeric) |
| LW-600..664 | word | raw PANEL digits (diagnostics) | none |

Word-lamp states for the tower lamps: 0 nothing planned (`-`), 1 token planned, 2 block planned, 3 TOKEN OK, 4 BLOCK OK, 5 `>> MOVING`.

## As built (2026-12-20, v2)

Screen 11 (`TOWERS_ABCD`, 800 × 480), columns TW1..TW4 at X = 10 / 140 / 270 / 400:
- Top row: COMM, state, mode and phase lamps; function key **MAIN SCREEN** → screen 10.
- Row Y = 78: per tower the composition switch (W 83) and the height input (36 × 36).
- Five tower lamps per column (layer 1 at the bottom).
- Row Y = 310: per tower the toggle switch TWn (X col, 50 × 40) and the recipe field (X col + 54, 79 × 40).
- Message line LW-400.
- Right column: presets ALT x5, SOLID x5, ALT x3, TW1+TW3, then SEND TOWERS.
- Bottom row: START, STOP, RESET, DISASSEMBLE, AUTO-DIS ON, AUTO-DIS OFF.

Screen 10 keeps its status page and the single-tower SEQ field. Its function key is **TOWERS ABCD** → screen 11. The old v1 presets and the 6th tower lamp were removed (5 lamps LW-370..374 remain).

*Project > Compile*: "Build succeeded", 0 errors, 0 warnings. Fonts: Bahnschrift makes the compile fail, so every label uses Arial (set it for **every state**).

## Test without the robot

```bash
cd electrical/hmi-weintek
python abcd_panel_emulator.py --selftest            # 50 scripted checks, own mock
python abcd_mock.py --fresh --part-time 0.5         # terminal 1 (or --host 0.0.0.0 for the real panel)
python abcd_panel_emulator.py --demo                # terminal 2
```
EBPro *Online simulation*: start `abcd_mock.py`, point device `RC180` temporarily at 127.0.0.1:2001, restore 192.168.50.3 before downloading.

## Verified / not verified
- **Verified (2026-12-20, container)**: `abcd_panel_emulator.py --selftest` passes 50/50 against `abcd_mock.py`.
- **Verified (2026-12-20, Rubén's PC)**: TowerABCD v2 *Rebuild* in RC+ 5.4.7 (virtual controller Sim_T3): no errors. Macro `TowerABCD` v2 and the whole `TowerPanelABCD.emtp` compiled in EBPro: 0 errors. The v1 project is kept on the Desktop as `TowerPanelABCD_v1.emtp`.
- **Not verified**: download to the MT8072iP (the panel still holds `TowerPanel`), communication with the RC180 using the 65-character PANEL line, the job on the real robot.
