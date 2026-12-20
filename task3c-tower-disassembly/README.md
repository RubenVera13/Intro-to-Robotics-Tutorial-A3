# Task 3 (variant C): Tower build and disassembly

Project: [`Tower/`](Tower/) (open `Tower.sprj` in RC+ 5). This is a sensor-free alternative to the sorting task in [`../task3b-sorting-by-type/`](../task3b-sorting-by-type/), which is unchanged.

## Concept
The operator types a **tower recipe** on the PC HMI, for example `BTBTBT` (block, token, block, ... bottom part first). One START then:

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
Same I/O box, buzzer, stack light and HMI layer as the sorting task ([`../electrical/README.md`](../electrical/README.md)). Same input bits, same `#define` switches (`USE_IO_BOX`, `USE_BUZZER`, `USE_LAMPS`, `USE_AIR_SWITCH`, `USE_HMI`).

| Control | Action |
|---------|--------|
| START | starts or continues the job; in MANUAL, one part per press |
| STOP | stops after the current part; the job continues with the next START |
| RESET (idle) | **new job**: the operator has removed any tower, emptied the tray and refilled both infeeds; counters kept |
| RESET (fault / recover) | acknowledges; the job continues from the saved status |
| AUTO / MANUAL | can be changed between parts |
| Buzzer | 1 beep AUTO / job done, 2 beeps MANUAL / job already done, 3 beeps every 2 s fault or recovery |

PC HMI: [`../electrical/hmi-tower/`](../electrical/hmi-tower/) (recipe entry, tower drawing, tray map, counters, diagnostics). Weintek touch panel: [`../electrical/hmi-weintek/`](../electrical/hmi-weintek/) (same server, extra `PANEL` command).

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

## Variant ABCD: towers at the four corners of a perimeter

Project: [`TowerABCD/`](TowerABCD/) (open `TowerABCD.sprj`). Same cell, motion, status memory and operator controls as `Tower/`, which stays unchanged. Panel: [`../electrical/hmi-weintek/README_ABCD.md`](../electrical/hmi-weintek/README_ABCD.md) (second screen "Torres ABCD").

```
        D ------- C          Stack_Base = centre of the perimeter
        |    +    |          corner = Stack_Base + (DX, DY) in Local 4
        A ------- B          default square, 60 mm side (CORNER_x_DX/DY)
```

1. **Choose.** On the panel the operator types one recipe per corner (bottom part first, `B`/`T`, empty = no tower) or presses a preset, then ENVIAR TORRES (`TOWERS BT,T,-,BB`). All towers together: 1 to 6 parts, at most 3 tokens and 3 blocks.
2. **Build.** START builds corner A, then B, C, D, each tower bottom up (final Task 2 infeed pick and tower place).
3. **Built.** The run stops with the towers standing (screen 2 shows every layer). DESARMAR (or START) takes them apart; RESET starts a new job instead (remove the towers by hand and refill the infeeds). With AUTO-DESARMAR on (`AUTODIS 1`) the towers are shown 3 s and taken apart in the same run.
4. **Disassemble.** Corner D first, each tower top down, into the tray through the fixtures (final Task 1), or with `#define DISASM_TO_INFEED` back on top of the infeed stacks, after which the cell is ready for the next job without refilling.

| Changed item | Tower | TowerABCD |
|--------------|-------|-----------|
| Recipe | `gSeqCode(5)`, one tower | `gCSeq(23)` = 4 corners × 6 layers, `gCLen(3)`, `gCLay(3)` (Global Preserve) |
| Interrupted step | layer | corner + layer (`gStepCorner`, `gStepLayer`); the recovery message names both |
| After the build | AUTO continues after 3 s | stops at BUILT unless `gAutoDis = 1` (preserved, HMI) |
| Memory bits of the towers | 24–29 | 24–47 (corner c layer l = 24 + 6c + l) |
| HMI commands | | `TOWERS a,b,c,d`, `DISASM`, `AUTODIS 0/1`; `SEQ x` = tower at A only |
| PANEL line | 42 characters | 67 characters ([ABCD_PROTOCOL.md](../electrical/hmi-weintek/ABCD_PROTOCOL.md)) |
| `INIT_MARK` | 4242 | 4343: the first start re-initialises the preserved status |

**Lab steps.** Copy `TowerABCD/` to `C:\EpsonRC50\Projects\`, open, *Rebuild*. Run `main3` once, then `main1` (Power Low, no part): it visits the four corners at the travel plane and 15 mm above a 6-layer tower at each. Check that the nozzle holder clears the other corners; if not, enlarge the square (`CORNER_x_DX/DY`) or move `Stack_Base`. First full job in MANUAL with towers `BT,T,-,BB`. Disassembly into the tray needs `Tray_Block` re-taught for the vertical tray (open item); until then use `DISASM_TO_INFEED` or only build.

| Date | Test | Result |
|------|------|--------|
| 2026-12-20 | Panel emulator + controller mock, 34 scripted checks (recipes, limits, build, DISASM, AUTODIS, MANUAL, STOP, to-infeed, power cut and recovery) | passed |
| 2026-12-20 | Build in RC+ 5.4.7 (Rebuild against virtual controller Sim_T3) | passed, no errors |
| 2026-12-20 | EBPro: macro `TowerABCD` + project `TowerPanelABCD.emtp` with screen 11 compiled | passed, 0 errors |
| | Reach check `main1` (four corners) | _pending_ |
| | Full job on the robot | _pending_ |
