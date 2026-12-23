# Weintek panel for the ABCD towers, v3 (second screen "TOWERS_ABCD", opened with TOWER SETUP)

Panel side of [`task3-tower-build-disassembly/TowerABCD/`](../../task3-tower-build-disassembly/TowerABCD/). The operator chooses which towers to build (**TW1..TW4**), the composition and height of each one, starts the build, sees the four towers grow on the screen, and disassembles them when wanted. All screen texts are in English.

## Communication: Modbus TCP (final version, 2026-12-20)

The first ABCD versions used the same route as the Tower panel ([`README.md`](README.md)): a text protocol on controller port #201 read by an EBPro Free Protocol macro. In the lab the 65-character `PANEL` reply made the panel drop and reopen the socket, so the final version uses **Modbus TCP** instead:

| Item | Setting |
|------|---------|
| Panel (Weintek MT8072iP, 192.168.50.2) | EBPro device **MODBUS Server** (Ethernet), System Parameters > Model: port **502**, unit **1**. The panel is passive. |
| Controller (RC180, 192.168.50.3) | Task `HmiModbus` in `TowerABCD/Main.prg` (`#define USE_MODBUS_HMI`) is the Modbus client on port #201, opened by `SetNet` to 192.168.50.2:502, one cycle every 0.1 s |
| Address mapping | holding register 4x *n*+1 = `LW-n`, coil 0x *n*+1 = `LB-n` (same LB / LW addresses as in the tables below) |
| Link supervision | the controller increments the heartbeat `LW-360` every cycle; the panel macro [`tower_abcd_watchdog_macro.txt`](tower_abcd_watchdog_macro.txt) (every 1 s) clears COMM `LB-200` after 3 s without change |
| Fallback | comment `#define USE_MODBUS_HMI` to return to the text protocol (`HmiServer`, TCP 2001) and the macro [`tower_abcd_macro.txt`](tower_abcd_macro.txt) |

Verified in the lab on 2026-12-20: COMM OK, RESET and SEND TOWERS accepted, tower status shown on the panel. The `.emtp` / `.exob` in this folder are the Modbus version.


| File | Purpose |
|------|---------|
| [`TowerPanelABCD.emtp`](TowerPanelABCD.emtp) / [`.exob`](TowerPanelABCD.exob) | EBPro V6.10.02.497 project and compiled download file (final Modbus version) |
| [`tower_abcd_watchdog_macro.txt`](tower_abcd_watchdog_macro.txt) | Macro of the final Modbus version: link watchdog only |
| [`tower_abcd_macro.txt`](tower_abcd_macro.txt) | Macro `TowerABCD` v3 of the text-protocol version (tower selection, composition, panel-side checks, English messages, tower status, PANEL decoding) |
| [`ABCD_PROTOCOL.md`](ABCD_PROTOCOL.md) | Commands `TOWERS`, `DISASM`, `AUTODIS` and the 65-character `PANEL` line (v2) |
| [`abcd_mock.py`](abcd_mock.py) | Controller stand-in that runs the TowerABCD v2 job logic (power cut included) |
| [`abcd_panel_emulator.py`](abcd_panel_emulator.py) | Python copy of the macro; `--selftest` runs 59 scripted checks against the mock |
| [`screen_abcd.png`](screen_abcd.png) | v1 planning drawing (top view); the as-built screen is described below |

The Tower project and `TowerPanel.emtp` stay unchanged. The ABCD panel only talks to the TowerABCD program, so download the panel project that matches the program on the controller.

## Naming convention

| Panel | Controller | Position (Local 0, from `Stack_Base`, final lab values) | Build order | Disassembly order |
|-------|-----------|----------------------------------------|-------------|-------------------|
| TW1 | corner A | (0, 0) mm = `Stack_Base` | 1st | 4th |
| TW2 | corner B | (-55, 0) mm | 2nd | 3rd |
| TW3 | corner C | (-55, +55) mm | 3rd | 2nd |
| TW4 | corner D | (0, +55) mm | 4th | 1st |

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

## Screen 10 (main screen): tower status and messages (v3)

The main screen shows every tower in one row: a status lamp and a text with the recipe and the progress.

| Status lamp LW-390..393 | Meaning |
|---|---|
| 0 NO TOWER | tower not in the job |
| 1 TO BUILD | recipe sent, nothing placed yet |
| 2 DISASSEMBLED | taken apart (parts back in the infeeds or the tray) |
| 3 BUILT | all parts placed |
| 4 DISASSEMBLING | being taken apart (part in transfer or partly removed) |
| 5 BUILDING | being built (part in transfer or partly placed) |

The tower text (LW-440 + 8c, 7 words shown) reads e.g. `TW1 TBTBT 3/5` (recipe, parts placed / parts) or `TW2 OFF`.

**Operator messages** (LW-420, shown on screen 10 and screen 11; lamp LB-205 MESSAGE / ERROR on screen 10). SEND TOWERS and DISASSEMBLE always react, and the macro checks the request before it sends anything:

| Situation | Message (nothing is sent) |
|---|---|
| no PANEL reply | `No connection to the controller` |
| controller not IDLE | `Robot busy: wait until it is IDLE` |
| towers standing (phase BUILT) | `Towers already built: DISASSEMBLE first` |
| job stopped half way | `Towers in progress: START or RESET` |
| job ended in the tray (DONE) | `Job done: press RESET for a new job` |
| CUSTOM with another letter | `TW2: use only T and B` (t / b are accepted) |
| CUSTOM longer than 5 | `TW1: max 5 parts per tower` |
| tower ON with an empty recipe | `TW3 is ON but its recipe is empty` |
| all towers OFF | `No tower selected` |
| more tokens / blocks than left in the infeeds | `Not enough tokens: need 12, have 10` |
| DISASSEMBLE when nothing is built | `Nothing to disassemble: build first` |

Accepted commands give `Towers accepted: press START` or `Disassembling: TW4 first`. Controller refusals are translated (`Controller: not enough tokens`, ... for the tray mode limits), anything else shows the controller reply as it is. The raw reply stays in LW-400.

## Addresses

| Address | Type | Meaning | Object on screen 11 |
|---------|------|---------|--------|
| LB-100..102 | bit | START / STOP / RESET | Set Bit |
| LB-107..110 | bit | presets above | Set Bit, enabled by LB-201 |
| LB-111 | bit | SEND TOWERS: `TOWERS <TW1>,<TW2>,<TW3>,<TW4>` | Set Bit, always enabled (macro checks) |
| LB-112 | bit | DISASSEMBLE (`DISASM`) | Set Bit, confirmation, always enabled (macro checks) |
| LB-113 / LB-114 | bit | AUTO-DIS ON / AUTO-DIS OFF (`AUTODIS 1/0`) | Set Bit |
| LB-120..123 | bit | TW1..TW4 selected | Toggle switch "TWn OFF / TWn ON" |
| LB-130..133 | bit | recipe field of TWn editable (selected, CUSTOM, towers may be changed) | written by the macro |
| LB-200 / 201 / 202 | bit | comm OK / towers may be changed (IDLE + EMPTY) / may be disassembled (IDLE + BUILT) | enable bits |
| LB-203 / 204 | bit | auto-disassemble on / disassembly goes to the infeeds | written by the macro |
| LB-205 | bit | operator message is an error | Bit lamp MESSAGE / ERROR (screen 10) |
| LW-210 / 213 / 216 / 219 | ASCII, 3 words | recipe of TW1..TW4 (composed by the macro unless CUSTOM) | ASCII input |
| LW-230..233 | word | composition pattern of TW1..TW4 | Multi-state switch, 5 states |
| LW-234..237 | word | height of TW1..TW4 (1..5) | Numeric input |
| LW-238 | word | 4545 once the defaults are loaded | none |
| LW-240 / 241 | word | tokens / blocks needed by the selected towers | none (optional numeric) |
| LW-500 + 6c + l | word | tower lamp, tower c (0 = TW1), layer l 0..4 (bottom = 0) | Word lamp, 6 states |
| LW-301..305, 316..321, 332..334, 341, 350..357, 360, 400 | word | status words as in [`README.md`](README.md) | top row lamps, message line |
| LW-370..374, LW-376 | word | screen 10 tower = the active tower, LW-376 its index | Word lamps on screen 10 |
| LW-380..383 | word | parts placed at TW1..TW4 | none (optional numeric) |
| LW-390..393 | word | status of TW1..TW4 (table above) | Word lamp, 6 states (screen 10) |
| LW-394..397 | word | job summary: towers in the job, towers built, parts on the towers, parts in the job | Numeric (screen 10, JOB SUMMARY) |
| LW-400..419 | ASCII | raw reply of the last command | none |
| LW-420..439 | ASCII | operator message | ASCII display (screens 10 and 11) |
| LW-440 + 8c | ASCII | tower text, e.g. `TW1 TBTBT 3/5` | ASCII display, 7 words (screen 10) |
| LW-600..664 | word | raw PANEL digits (diagnostics) | none |

Word-lamp states for the tower lamps: 0 nothing planned (`-`), 1 token planned, 2 block planned, 3 TOKEN OK, 4 BLOCK OK, 5 `>> MOVING`.

## As built (2026-12-20, v3c appearance pass)

Both screens are 800 × 480. All buttons in the bottom row of both screens are 122 × 45 at Y = 420, X = 10 / 140 / 270 / 400 / 530 / 660.

Screen 11 (`TOWERS_ABCD`), tower columns TW1..TW4 at a pitch of 150 px (X = 12 / 162 / 312 / 462), so the recipe field of one tower no longer touches the toggle of the next one:
- Top row: COMM, state, mode and phase lamps; function key **MAIN SCREEN** → screen 10.
- Row Y = 78: per tower the composition switch and the height input.
- Five tower lamps per column (layer 1 at the bottom), 122 × 36.
- Row Y = 310: per tower the toggle switch TWn and the recipe field.
- Message line LW-420.
- Right column: header **PRESETS**, then ALT x5, SOLID x5, ALT x3, TW1+TW3 (light blue) and **SEND TOWERS** (green).
- Bottom row: START (green), STOP (red), RESET (yellow), DISASSEMBLE (orange, font 12), AUTO-DISASM ON, AUTO-DISASM OFF (light blue, two lines, font 12).

Screen 10 (main screen): top row, error lamp LW-357 and last error number LW-356. Below them two blocks on the same rows (Y = 145 / 190 / 235 / 280, height 40):
- **JOB SUMMARY** (left, X 15..265): `Towers built` LW-395 / LW-394, `Parts placed` LW-396 / LW-397, `Stock T / B` LW-350 / LW-351 (2-digit numerics, X 150 and 215, width 50), `Jobs done` LW-352 (32-bit, width 115). Layers built (LW-304), parts moved (LW-354) and failed polls (LW-360) are not shown on screen 10 (the macro still writes them).
- **TOWER STATUS** (X 301..588): status lamps LW-390..393 (130 × 40) and tower texts LW-440/448/456/464 (155 × 40, X 433).
- Message line LW-420 with the MESSAGE / ERROR lamp LB-205.
- Function key **TOWER SETUP** → screen 11 (was "TOWERS ABCD"); bottom button **CLEAR COUNT** (was "CLR CNT").

### Six-state lamp pictures

The EBPro library pictures ("Lamp - Standard") and the system shapes have only **2 states**, so states 2..5 of a 6-state word lamp were drawn with no picture at all. Two project pictures with 6 states were added (source PNGs in [`lamp_pictures/`](lamp_pictures), 240 × 80, imported with *Picture Library > Project > Add new picture > New...*), all labels black:

| State | Tower layer lamps LW-500.. (screen 11) | Tower status lamps LW-390..393 (screen 10) |
|---|---|---|
| 0 | `-` light grey | NO TOWER, light grey |
| 1 | token planned, pale yellow | TO BUILD, light cyan |
| 2 | block planned, pale blue | DISASSEMBLED, white |
| 3 | TOKEN OK, amber | BUILT, green |
| 4 | BLOCK OK, blue | DISASSEMBLING, orange |
| 5 | `>> MOVING`, dark orange | BUILDING, yellow |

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
- **Verified (2026-12-20, container)**: `abcd_panel_emulator.py --selftest` passes 61/61 against `abcd_mock.py` (v3 messages and tower status included).
- **Verified (2026-12-20, Rubén's PC)**: TowerABCD v2 *Rebuild* in RC+ 5.4.7 (virtual controller Sim_T3): no errors. Macro `TowerABCD` v3 and the whole `TowerPanelABCD.emtp` compiled in EBPro: 0 errors, 0 warnings (last compile after the v3c appearance pass). Earlier versions are kept on the Desktop as `TowerPanelABCD_v1.emtp` and `TowerPanelABCD_v2.emtp`.
- **Not verified**: download to the MT8072iP (the panel still holds `TowerPanel`), communication with the RC180 using the 65-character PANEL line, the job on the real robot.
