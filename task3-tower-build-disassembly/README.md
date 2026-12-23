# Task 3 (selected): Tower build and disassembly

This is the team's customized Task 3. The folder holds two RC+ 5 projects:

| Project | Status | What it does |
|---------|--------|--------------|
| [`TowerABCD/`](TowerABCD/) (open `TowerABCD.sprj`) | **Final exam version** | Up to four towers (TW1 to TW4) at the corners of a square around `Stack_Base`, chosen on the Weintek touch panel (which towers, composition, height up to 5 parts, 10 tokens + 10 blocks in total), built and optionally disassembled back to the infeeds. Panel link over Modbus TCP. See [Variant ABCD](#variant-abcd-towers-at-the-four-corners-of-a-perimeter-v2) below and [`../electrical/hmi-weintek/README_ABCD.md`](../electrical/hmi-weintek/README_ABCD.md). |
| [`Tower/`](Tower/) (open `Tower.sprj`) | First version, compiled on the lab RC180 on 2026-12-19 | One tower on `Stack_Base` from a recipe of up to 6 parts, disassembled into the tray. The sections below describe it; TowerABCD keeps the same motion, status memory and operator controls. |

Both projects carry the points taught in the lab (`Points.pts`). In `Tower/`, `Stack_Base` = P9 in Local 4; in `TowerABCD/` the final lab points (2026-12-22) `Infeed_Token`, `Infeed_Block` and `Stack_Base` are in Local 0, taught with Tool 1.

## Concept
The operator types a **tower recipe** on the HMI, for example `BTBTBT` (block, token, block, ... bottom part first). One START then:

1. **Build.** Each part is taken from the top of its infeed stack (`Infeed_Block` or `Infeed_Token`) and stacked on `Stack_Base` in the order of the recipe.
2. **Disassemble.** The tower is taken apart from the top down, in reverse order. Each part is aligned in its fixture and placed in the next vacant pocket of its tray column.

Every finished step is saved in controller memory that survives a STOP, a fault, an E-stop and a power cut. After an interruption the robot knows the exact layer, asks the operator to put back one named part, and finishes the job without repeating or skipping a part. This is the W13 requirement "use memory to save status" (feeder, fixture, tray).

The cell has **no vacuum sensor**, so the gripper runs open-loop with the lab-proven timings.

| Recipe rule | Reason |
|-------------|--------|
| 1 to 6 parts, `B` and `T` only | The tray has 3 token + 3 block pockets |
| At most 3 tokens and 3 blocks | Infeed stock (`N_TOKENS`, `N_BLOCKS` = 3, as in Task 1) and tray pockets |
| Block at the bottom recommended | Flat square face, most stable base (Task 2) |

## Motion carried over from the final Task 1 / Task 2 programs
Only values and sequences that ran on the robot are used. Build = the Task 2 chain (infeed → stack), disassembly = the Task 1 chain (fixture → tray).

| Item | Value | Source |
|------|-------|--------|
| Vacuum settle time | `VAC_SETTLE` 0.8 s | Tasks 1 and 2 |
| Infeed pick | `+Z(level × 6 − 0.5)`, retract `+X(-1)` (token) / `+X(-1) +Y(1)` (block) | Task 2 final |
| Tower place | `Stack_Base`, slow last 15 mm at `SpeedS 50`, release 1.5 mm above the computed top; tokens at the U of `Stack_Base`, blocks at the U of `Align_Block` | Task 2 final |
| Tower pick | Mirror of the place: same U, slow last 15 mm, 1 mm below the computed top | Task 2 place + Task 1 pick depth |
| Alignment before the tray | `AlignToken` / `AlignBlock` unchanged, `AccelS 5000` during the token push | Task 1 final |
| Tray | tokens −30 mm X, blocks +30 mm X, blocks at U −50° | Task 1 final |
| Travel plane | `TravelZ` = highest object (full infeeds, finished tower, fixtures, tray) + 50 mm; rise vertically, cross with `Go`, descend | Task 2 |
| AUTO speeds | `Speed 70`, `Accel 50, 50`, `SpeedS 500`, `AccelS 800` | Task 2 |
| MANUAL speeds | Power Low, `Speed 10`, `SpeedS 100`, `AccelS 1000` | Task 2 `main1` |

The block orientation is consistent. The block is stacked at the U of `Align_Block`, as in Task 2, and picked back at the same U. The nozzle then turns to the U of `Infeed_Block` in the fixture, so the block reaches the fixture exactly as in Task 1.

Switches: `ALIGN_ON_BUILD` (off, as in Task 2) aligns before stacking; `ALIGN_ON_DISASSEMBLY` (on, as in Task 1) aligns before the tray; `PAUSE_WHEN_BUILT` (off) stops AUTO at the finished tower until the next START, which is useful to present it. Otherwise the tower is shown for `SHOW_TIME` = 3 s.

## Status memory
All of the following are `Global Preserve` variables (`bClearGlobalPreserves=False` in `Tower.sprj`), written at the moment each step is committed:

| Variable | Meaning |
|----------|---------|
| `gJobPhase` | `EMPTY` → `BUILD` → `BUILT` → `DISASM` → `DONE` |
| `gLayers` | parts on the tower now |
| `gSeqCode()`, `gSeqLen` | recipe (last one sent by the HMI) |
| `gTokLeft`, `gBlkLeft` | parts left in each infeed |
| `gTraySave()` | the 6 tray pockets (also memory bits 0–2 and 8–10) |
| `gStepBusy`, `gStepPhase`, `gStepLayer` | a part is in transfer, and which one |
| `gCycles`, `gPartsMoved` | counters; they **survive RESET** and are cleared only by *Clear counters* on the HMI or `main3` |
| `gLastErr` | last error |

Memory bits mirror the status for the I/O Monitor (Memory tab): tray pockets 0–2 / 8–10, tower layers 24–29, requests and states 16–21.

**Commit rule.** A step is committed only after the part has been released at its destination: on the tower (`gLayers + 1`, infeed − 1) or in the tray (`gLayers − 1`, pocket occupied). Until then `gStepBusy = 1`. An interrupted step therefore always leaves the saved status one part behind the real cell, and one action by the operator makes them agree again:

| Interrupted while | Operator puts that part back on | Then |
|-------------------|---------------------------------|------|
| building layer *n* | top of its infeed stack (from the nozzle, the floor or the tower) | RESET, START: layer *n* is built again |
| removing layer *n* | top of the tower (from the nozzle, the fixture or the tray) | RESET, START: layer *n* is removed again |

The Run window and the HMI (`STATE=RECOVER`) name the layer and the part type.

**Self-diagnosis.** Before each run, `SelfCheck` verifies that the saved status describes a possible cell. Every part that left an infeed must be either on the tower or in the tray, and every counter must be in range. If not, the run stops with error 8008 and RESET starts a new job.

## Operator controls
Lab I/O box and Weintek touch panel ([`../electrical/README.md`](../electrical/README.md)). Same input bits, same `#define` switches (`USE_IO_BOX`, `USE_BUZZER`, `USE_LAMPS`, `USE_AIR_SWITCH`, `USE_HMI`).

| Control | Action |
|---------|--------|
| START | starts or continues the job; in MANUAL, one part per press |
| STOP | stops after the current part; the job continues with the next START |
| RESET (idle) | **new job**: the operator has removed any tower, emptied the tray and refilled both infeeds; counters kept |
| RESET (fault / recover) | acknowledges; the job continues from the saved status |
| AUTO / MANUAL | can be changed between parts |
| Buzzer | 1 beep AUTO / job done, 2 beeps MANUAL / job already done, 3 beeps every 2 s fault or recovery |

Weintek touch panel: [`../electrical/hmi-weintek/`](../electrical/hmi-weintek/) (same server, extra `PANEL` command).

Without the I/O box and the HMI, `main` runs the job once and ends. `main2` starts a new job and `main3` clears everything; neither moves the robot.

## Flowchart
```
power-on: restore status bits from Global Preserve
   step in transfer? ── yes ──→ RECOVER: "put <part> back on <infeed|tower>" → RESET
IDLE: START = run, RESET = new job
run: SelfCheck (status consistent, air) ── fail ──→ error 8008
   PHASE EMPTY → check recipe (error 8006) → BUILD
   loop:
     BUILT? → (AUTO) show 3 s → DISASM
     STOP requested? → end of run, status kept → IDLE
     MANUAL? → wait for START
     BUILD : pick top of infeed → [align] → place on tower → commit (layers+1)
             layers = recipe length → BUILT
     DISASM: free pocket? (error 8002) → pick top of tower → align → tray → commit (layers−1)
             layers = 0 → DONE, cycles+1
   DONE → report, 1 beep → IDLE (RESET for a new job)
any error → FAULT (vacuum off, 3 beeps / 2 s) → RESET → IDLE, job kept
```

## Lab procedure
**Before the lab.** Copy the lab `Points.pts` that contains **`Stack_Base`** (the final Task 2 points) into `Tower/`. The `Points.pts` in this repository does not have that point yet, and the build fails with an undefined point until it does. If it is not available, teach `Stack_Base` in Robot Manager (Tool 1, nozzle down, a part held, part bottom touching the base surface).

1. **Open and build.** Open `Tower.sprj`, *Project > Rebuild*. Check the build output.
2. **Initialise.** Run `main3` once: empty job, default recipe `BTBTBT`, counters 0.
3. **Reach check.** Run `main1` (Power Low, no part). It visits the travel plane over every station, the top of a 6-layer tower and every tray pocket. On "out of range", lower `CLEAR_Z` or move `Stack_Base` closer; the farthest point taught so far is 556.9 mm from the robot axis.
4. **Dry run in MANUAL.** Load 3 tokens and 3 blocks and empty the tray. Select MANUAL, then press START once per part through the whole job, watching every tower pick and tray place.
5. **AUTO run.** RESET (new job), START. Expected: 6-layer tower, 3 s pause, disassembly into the tray, report with `Completed cycles 1`, `Parts moved 12`.
6. **Recipe from the HMI.** Send `BTB`, RESET, START. Expected: 3-layer tower, then 2 blocks + 1 token in the tray.
7. **Status memory demo.** During the build, press the E-stop as the robot carries a part. Release, reset the controller, run `main`. Expected: the recovery message names the layer. Put the part back as instructed, RESET, START: the job finishes with the correct tray map and counters.
8. **Power cut demo.** Same as 7, switching the controller off during disassembly.
9. **STOP and mode change.** STOP mid-build, change to MANUAL, START one part, change to AUTO, START: the job finishes.

Record the results (and any changed values) in [`../docs/process-log.md`](../docs/process-log.md).

## Test results
| Date | Test | Result |
|------|------|--------|
| 2026-12-19 | HMI + mock controller (scripted: recipe checks, AUTO, MANUAL, STOP, RESET, power cut, recovery, counters) | passed |
| | Build in RC+ 5.4.7 | _pending_ |
| | Reach check `main1` | _pending_ |
| | Full job on the robot | _pending_ |
| | E-stop / power-cut recovery on the robot | _pending_ |

## Variant ABCD: towers at the four corners of a perimeter (v2)

Project: [`TowerABCD/`](TowerABCD/) (open `TowerABCD.sprj`). Same cell, motion, status memory and operator controls as `Tower/`, which stays unchanged. Panel: [`../electrical/hmi-weintek/README_ABCD.md`](../electrical/hmi-weintek/README_ABCD.md) (second screen "TOWERS_ABCD", opened with the TOWER SETUP key, fully in English).

```
   +Y   TW3 ----- TW4        Stack_Base = TW1 (tower A), outer corner of the
    ^    |  base   |         99 x 99 mm base plate, far from the robot;
    |   TW2 ----- TW1        tower position = Stack_Base + (DX, DY), Local 0
 -X <---+                    square of 55 mm side (CORNER_x_DX/DY)
```

**Naming.** The four towers are **TW1..TW4**, built in that order at corners A..D (TW1 = A = `Stack_Base` at (0, 0), TW2 = B at (-55, 0), TW3 = C at (-55, +55), TW4 = D at (0, +55) mm, in Local 0). The towers go toward -X because +X from `Stack_Base` was out of reach (FAULT 4007, 2026-12-21). A recipe is written bottom part first with `T` (token) and `B` (block), e.g. `TBTBT`.

1. **Choose.** On screen 2 the operator switches each tower ON or OFF (TW1..TW4 toggles), picks its composition (ALT-T, ALT-B, ALL-T, ALL-B or CUSTOM) and its height (1..5 layers), or presses a preset (ALT x5, SOLID x5, ALT x3, TW1+TW3). The panel writes the recipes and SEND TOWERS sends `TOWERS TBTBT,BTBTB,TBTBT,BTBTB` (`-` = tower off). Limits: at most **5 parts per tower** and, all towers together, **10 tokens and 10 blocks** (20 parts).
2. **Build.** START builds TW1, then TW2, TW3, TW4, each tower bottom up (final Task 2 infeed pick and tower place).
3. **Built.** The run stops with the towers standing (screen 2 shows every layer). DISASSEMBLE (or START) takes them apart; RESET starts a new job instead. With AUTO-DIS ON (`AUTODIS 1`) the towers are shown 3 s and taken apart in the same run.
4. **Disassemble.** TW4 first, each tower top down. Default (v2): back on top of the infeed stacks (`#define DISASM_TO_INFEED`), after which the cell is ready for the next job without refilling. Comment the define out to disassemble into the tray through the fixtures (needs `Tray_Block` re-taught for the vertical tray).

| Changed item | Tower | TowerABCD v2 |
|--------------|-------|-----------|
| Recipe | `gSeqCode(5)`, one tower | `gCSeq(23)` = 4 towers × stride 6 (5 layers used), `gCLen(3)`, `gCLay(3)` (Global Preserve) |
| Parts | 3 tokens + 3 blocks | `N_TOKENS 10`, `N_BLOCKS 10`, `MAX_LAYERS 5`, `MAX_PARTS 20` |
| Interrupted step | layer | tower + layer (`gStepCorner`, `gStepLayer`); the recovery message names both |
| After the build | AUTO continues after 3 s | stops at BUILT unless `gAutoDis = 1` (preserved, HMI) |
| Memory bits of the towers | 24–29 | 24–47 (tower c layer l = 24 + 6c + l) |
| HMI commands | | `TOWERS a,b,c,d`, `DISASM`, `AUTODIS 0/1`; `SEQ x` = TW1 only |
| PANEL line | 42 characters | 65 characters, v2 ([ABCD_PROTOCOL.md](../electrical/hmi-weintek/ABCD_PROTOCOL.md)) |
| `INIT_MARK` | 4242 | 4545: the first start re-initialises the preserved status |

**Final lab values (TowerABCD, RC180, 2026-12-22).** Set on the robot and committed as they are in the controller project:

| Setting | Value | Note |
|---------|-------|------|
| `TOKEN_H` / `BLOCK_H` | 5.55 mm | measured parts are thinner than the nominal 6 mm |
| `INFEED_PICK_DZ` | 0 mm | pick at the computed top of the infeed stack |
| `TOWER_PICK_DZ` | 1.0 mm | disassembly pick 1 mm above the computed tower top |
| `RELEASE_GAP` | 3.0 mm | place 3 mm above the computed top |
| Tower square | 55 mm, toward -X / +Y from `Stack_Base` | on the 99 x 99 mm base plate |
| `Infeed_Token` / `Infeed_Block` / `Stack_Base` | Local 0, Tool 1; Z = top of ONE part | `Points.pts` |
| HMI link | Modbus TCP, panel = EBPro MODBUS Server 192.168.50.2:502 | [`README_ABCD.md`](../electrical/hmi-weintek/README_ABCD.md) |

**Lab steps.** Copy `TowerABCD/` to `C:\EpsonRC50\Projects\`, open, *Rebuild*. Run `main3` once, then `main1` (Power Low, no part): it visits the four positions at the travel plane and 15 mm above a 5-layer tower at each. Check that the nozzle holder clears the other towers; if not, enlarge the square (`CORNER_x_DX/DY`) or move `Stack_Base`. First full job in MANUAL with preset ALT x3 (6 T + 6 B), then ALT x5 (10 T + 10 B). Load 10 tokens and 10 blocks in the infeeds.

| Date | Test | Result |
|------|------|--------|
| 2026-12-20 | v1: panel emulator + controller mock, 34 scripted checks | passed |
| 2026-12-20 | v1: build in RC+ 5.4.7 (Sim_T3) and EBPro compile | passed, 0 errors |
| 2026-12-20 | v2: panel emulator + controller mock, 50 scripted checks (defaults, 20-part build and disassembly to the infeeds, selection, patterns, limits, CUSTOM, presets, SEQ, AUTODIS, MANUAL, tray mode, power cut) | passed |
| 2026-12-20 | v2: Rebuild in RC+ 5.4.7 (Sim_T3) | passed, no errors |
| 2026-12-20 | v2: EBPro macro and whole `TowerPanelABCD.emtp` compiled | passed, 0 errors, 0 warnings |
| 2026-12-20 | v3 panel: tower status on the main screen, English operator messages, panel-side checks (emulator 59 checks; EBPro compile) | passed, 0 errors |
| 2026-12-20 | v3 screen 10: compact JOB SUMMARY (towers built, parts placed, tokens/blocks left, jobs done), status block moved off the right edge (emulator 61 checks; EBPro compile) | passed, 0 errors |
| 2026-12-20 | v3c appearance: tower columns at 150 px pitch, uniform bottom rows, own 6-state lamp pictures (library ones have only 2 states), renamed TOWER SETUP / Stock T / B / CLEAR COUNT (EBPro compile) | passed, 0 errors, 0 warnings |
| | Download to the MT8072iP | _pending (needs Rubén's OK)_ |
| | Reach check `main1` (four positions) | _pending_ |
| | Full job on the robot | _pending_ |
