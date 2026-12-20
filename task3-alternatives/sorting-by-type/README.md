# Task 3 (variant B): Sorting by type

Project: [`Sorting/`](Sorting/) (open `Sorting.sprj` in RC+ 5). This is an alternative to the vacuum-verified Task 3 in `Custom/`, which is unchanged.

## Concept
Tokens and blocks are loaded **together, in any order, in one mixed feeder**, and the feeder does not have to be full. For every level, from the top down, the robot takes the part type from the declared loading order, sends it to the matching alignment fixture and places it in the next **vacant** pocket of the matching tray column:

| Type | Fixture | Tray column | Status bits (robot memory) |
|------|---------|-------------|----------------------------|
| Token (round) | `Align_Token` | `Tray_Token` + slot × (`TOKEN_PITCH_X`, `TOKEN_PITCH_Y`) | `MEM_TOKEN` … +2 |
| Block (20 × 24 mm) | `Align_Block` | `Tray_Block` + slot × (`BLOCK_PITCH_X`, `BLOCK_PITCH_Y`), `U` + `BLOCK_PLACE_DU` | `MEM_BLOCK` … +2 |

### Motion carried over from the final Task 1 / Task 2 programs
The motion layer uses only values and sequences that ran on the robot in the final Task 1 and Task 2 programs:

| Item | Value in Task 3 | Source |
|------|-----------------|--------|
| Vacuum settle time | `VAC_SETTLE` 0.8 s | Tasks 1 and 2 |
| Pick depth | `PICK_DZ` −1 mm below the nominal level (retry another −0.5 mm) | Task 1 |
| Pick retract | `+X(-1)` for tokens, `+X(-1) +Y(1)` for blocks | Task 1 |
| Alignment pushes | `AlignToken` / `AlignBlock` copied unchanged, `AccelS 5000` during the token push | Task 1 final |
| Tray pitch | tokens −30 mm X, blocks +30 mm X, blocks at `U` −50° | Task 1 final |
| Travel plane | `TravelZ` = highest object (full mixed feeder, fixtures, tray) + `CLEAR_Z`; every transfer rises vertically, crosses with `Go`, descends | Task 2 |
| AUTO speeds | `Speed 70`, `Accel 50, 50`, `SpeedS 500`, `AccelS 800` | Task 2 (20 parts, no drop) |
| MANUAL speeds | Power Low, `Speed 10`, `SpeedS 100`, `AccelS 1000` | Task 2 `main1` |
| Point names | `Infeed_Block` (mixed feeder), `Infeed_Token` (only its U), `Align_Token`, `Align_Block`, `Tray_Token`, `Tray_Block`, `Retract_Safe` | all tasks |

Task 3 is not timed, so the slower Task 2 speeds are used. If the Task 3 tray sits in another orientation than in Task 1, re-teach `Tray_Token` / `Tray_Block` on slot 0 and change the four pitch constants.

### Identification: declared loading order (default)
The operator declares the loading order, **bottom part first**, one character per level: `B` block, `T` token, `-` empty. The default is `#define PART_SEQ "BTTBTB"`; with the PC HMI the order can be changed before each cycle without rebuilding (command `SEQ`, field *Loading order* in [`../electrical/hmi/`](../../electrical/hmi/)). The order in use is printed at the start of each cycle.

The vacuum sensor still checks every pick: a level declared as a part but found empty is counted as empty (the "timeout → next level" idea from the W05 slides), and a part lost after alignment stops the cell with error 8001.

**Why not a sensor-based identification?** Both parts are 6 mm thick, so height cannot separate them. A vacuum "corner probe" (touch down just inside a block corner: a block seals the cup, a round token does not) was the first design and is still in the code. With the official part drawings it cannot work: the token is Ø20 mm and the block 20 × 24 mm with **R4 corners and a 1 mm top chamfer**, so the token lies inside the block outline and there is no point that a block always covers and a token never does. The worst-case analysis in [`../mechanical/drawings/probe_check.txt`](../../mechanical/) gives negative margins for one and for two opposite probe points with any nozzle cup of Ø2 mm or more. `ID_BY_SEQUENCE` is therefore the default.

### Optional: vacuum corner probe
Comment out `#define ID_BY_SEQUENCE` to use the probe instead, only if the parts in use differ more than the official ones (for example a clearly smaller token). Before the pick the nozzle touches down at (`PROBE_DX`, `PROBE_DY`) from the feeder centre with the vacuum on: vacuum → block, no vacuum → token or empty level. With `PROBE_TWO_CORNERS` the opposite corner is probed too, and the part counts as a block only if both seal. Check the geometry first with `mechanical/cad/probe_check.py` and the measured token, block and cup sizes. `PROBE_DX`/`PROBE_DY` are in WORLD coordinates; take them from the robot by jogging.

**Feeder requirements.** Both part types must fit the same feeder, and the blocks must lie with a consistent orientation. The 3D-printed mixed feeder in [`../mechanical/`](../../mechanical/) does both.

### Tray status in robot memory
The occupied / vacant state of the six tray pockets is kept in memory bits (`MemOn`/`MemSw`, I/O Monitor → Memory). Each part goes to the first vacant pocket of its column, and the bits stay set between runs.
- `SCAN_TRAY` (on by default): at start, the nozzle touches every pocket with vacuum on and rebuilds the bits. A part already in the tray reads as occupied.
- A full column stops the run with **error 8002** *before* the part is picked, so it stays in the feeder.
- A tray map such as `Token: [X][ ][ ]   Block: [X][X][ ]` is printed at start and end.

### Operator controls, HMI and recovery (Task 3 electrical)
The full I/O map, wiring diagram, state machine and PC HMI are in [`../electrical/`](../../electrical/README.md). In short:
- **Lab I/O box** (`USE_IO_BOX`), the five-button box from the W6/W7 lab: green START (IN 0), red STOP (IN 4), blue AUTO (IN 5), white MANUAL (IN 6), orange RESET (IN 7), buzzer (`USE_BUZZER`, OUT 9 placeholder). Control Device must be **PC**, not Remote I/O. A parallel task (`IoTask`) latches the presses into memory request bits, so a short press is never missed while the robot moves.
- **AUTO** runs the whole feeder per START. **MANUAL** is step mode at Power Low: one feeder level per START.
- **STOP** ends the cycle after the current part; the tray bits are kept, so the next START continues in the vacant pockets.
- **RESET** clears the tray status when idle, or acknowledges a fault.
- **Buzzer:** 1 beep AUTO / cycle end, 2 beeps MANUAL, 3 beeps every 2 s fault. An external stack light is optional (`USE_LAMPS`).
- **PC HMI** over TCP/IP (`USE_HMI`): same buttons, tray map, counters and diagnostics ([`../electrical/hmi/`](../../electrical/hmi/)).
- **Unexpected events:** air pressure switch (`USE_AIR_SWITCH`, error 8003), self-check of the vacuum sensor before each cycle (error 8004), and a fault state that waits for RESET instead of ending the program. The tray status is mirrored in `Global Preserve` variables, so it survives a power cut; after a power cut or E-stop during a cycle the next start reports the interrupted feeder level.

Without the I/O box and the HMI (all switches commented out), `main` runs one cycle at once and stops on an error, exactly as before.

The emergency stop remains the hardware E-stop.

## Flowchart
```
restore tray bits from Global Preserve, report an interrupted cycle
IDLE: wait for START (RESET = clear tray status)
START → self-check (sensor, air) → ScanTray → print tray map
for each feeder level, top first:
   STOP requested? ── yes ──→ end of cycle, back to IDLE
   MANUAL? ── wait for START (one step)
   air OK? ── no ──→ error 8003
   IdentifyPart: declared order (B / T / -)  [option: corner probe]
   FreeSlot(type) ── column full ──→ Retract_Safe, Error 8002
   centred pick 1 mm below nominal (+1 retry 0.5 mm lower)
      └─ nothing held ──→ empty level, next level
   Align_Block / Align_Token
      └─ part lost ──→ Retract_Safe, Error 8001
   place in vacant pocket, set memory bit
end: report (tokens, blocks, empty levels) + tray map → IDLE
any error → FAULT (vacuum off, 3 beeps every 2 s) → RESET → IDLE
```

## Course criteria (W13, Task 3) and where they are covered
| Criterion (W13 slides) | Covered by |
|------------------------|-----------|
| Tools: vacuum nozzle with pressure sensor used to check objects | Pick verification (empty level, part lost), tray scan, sensor self-check; corner probe as an option |
| Feeder: mixed tokens and blocks | Single mixed feeder, part type detected per level |
| Feeder: unfulfilled feeder (checking quantity) | Empty levels detected and skipped; count in the report |
| Fixture: detect the block (20 × 24) | Separate block fixture `Align_Block`; part type from the declared order (a vacuum probe cannot separate the official parts, see above) |
| Tray: keep status in robot memory (occupied / vacancy) | Memory bits `MEM_TOKEN`, `MEM_BLOCK`; `FreeSlot`, `ScanTray` |
| Explore cells status with the pressure gauge (feeder, tray) | Pick check per feeder level (empty levels), `ScanTray` (tray) |
| I/O, HMI, GUI | Lab I/O box START / STOP / RESET / AUTO / MANUAL + buzzer, PC HMI over TCP/IP: [`../electrical/`](../../electrical/README.md) |
| Option: auto / manual | AUTO = full feeder per START; MANUAL = step mode at Power Low |
| Option: response to unexpected issues (power cut, pneumatic loss, E-stop) | Pick retry; errors 8001 part lost, 8002 tray full, 8003 air lost; fault state with RESET; tray status in `Global Preserve` survives a power cut; interrupted cycle reported at restart |
| Option: reset function, self-diagnosis | RESET clears the tray status or acknowledges a fault; sensor self-check (8004), buzzer test, tray scan, tray map and run report |
| Mechanical element (3D-printed parts) | Mixed feeder, alignment fixture and tray in [`../mechanical/`](../../mechanical/) |

## Parameters to measure in the lab
| Parameter | Current value | How to obtain it |
|-----------|--------------:|------------------|
| `PART_SEQ` | `"BTTBTB"` | Loading order of the exam feeder, bottom first (or set it from the HMI) |
| Part thickness `PART_H` | 6.0 mm | Calipers; tokens and blocks must be equal |
| `VAC_IN` | **PLACEHOLDER** 13 | I/O Monitor, with and without a part on the nozzle. If no vacuum sensor is wired, uncomment `SIM_NO_SENSOR` (tray scan and self-check are then skipped) |
| Tray pitches | −30 / +30 mm X, `BLOCK_PLACE_DU` −50° | From the final Task 1; check against the Task 3 tray position |
| `PROBE_DX`, `PROBE_DY`, `PROBE_DZ`, `PROBE_TIMEOUT` | 7.1, 9.1, 0.0 mm, 0.6 s | Only for the optional corner probe |
| Mixed feeder point | `Infeed_Block` | Bottom part of the mixed stack. For another feeder, teach `Infeed_Mixed` and change `#define INFEED_MIXED` |
| `N_LEVELS` | 6 | Height of the mixed feeder in parts |
| `BTN_START`, `BTN_STOP`, `BTN_AUTO`, `BTN_MANUAL`, `BTN_RESET` | 0, 4, 5, 6, 7 (course remote-input numbers) | Confirm in the I/O Monitor while pressing green, red, blue, white, orange ([`../electrical/`](../../electrical/README.md#8-commissioning-in-the-lab)) |
| `BUZZER_OUT` | **PLACEHOLDER** 9 | `On 9` in the Command window; find the output of the yellow wire |
| `AIR_OK_IN` | 16 | Only if an air pressure switch is fitted |
| `MEM_TOKEN`, `MEM_BLOCK` | 0, 8 | Any free memory bits |

### Dry test (before the full run)
1. Power Low, MANUAL mode if the I/O box is used. Load the feeder exactly as `PART_SEQ` says and check that the Run window prints the same order.
2. Leave one declared level empty: the robot must report it as an empty level and continue.
3. Put one token in tray pocket 0 and run: the first tray map must show `Token: [X][ ][ ]`.

## Test plan
| # | Setup (feeder bottom → top) | Expected result |
|---|-----------------------------|-----------------|
| 1 | `BBBTTT`, tray empty | 3 tokens and 3 blocks sorted, map full |
| 2 | `TBTBTB`, tray empty | same as 1 |
| 3 | Random order (roll a die, record it) | each part in its column |
| 4 | 4 parts only (feeder not full) | 2 empty levels reported, 4 parts sorted |
| 5 | 1 token already in tray pocket 0, `TTBB` | scan marks pocket 0; tokens go to pockets 1 and 2 |
| 6 | 4 blocks + 2 tokens | error 8002 before the 4th block is picked |
| 7 | Press STOP mid-cycle, then START (I/O box) | cycle ends after the current part; next run continues in the vacant pockets |
| 7b | MANUAL (white), green per level | one level per green press |
| 7c | Abort the program mid-cycle, run `main` again | warning with the interrupted level; tray map restored |
| 7d | HMI: `SEQ TBTB--`, load 4 parts accordingly, START | 2 tokens + 2 blocks sorted, no rebuild needed |
| 8 | Feeder loaded differently from the declared order | parts go to the wrong column: shows why the order must be declared carefully |

## Simulator
Uncomment `SIM_NO_SENSOR` (and keep `ID_BY_SEQUENCE`) to run in the RC+ simulator (the tray scan then reads every pocket as vacant).

## Test results
_(fill in after the lab session)_
