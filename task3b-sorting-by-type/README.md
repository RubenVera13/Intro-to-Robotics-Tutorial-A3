# Task 3 (variant B): Sorting by type

Project: [`Sorting/`](Sorting/) (open `Sorting.sprj` in RC+ 5). This is an alternative to the vacuum-verified Task 3 in `Custom/`, which is unchanged.

## Concept
Tokens and blocks are loaded **together, in random order, in one mixed feeder**, and the feeder does not have to be full. For every level, from the top down, the robot identifies the part, sends it to the matching alignment fixture and places it in the next **vacant** pocket of the matching tray column:

| Type | Fixture | Tray column | Status bits (robot memory) |
|------|---------|-------------|----------------------------|
| Token (round) | `Align_Token` | `Tray_Token` + slot × `TRAY_PITCH_Y` | `MEM_TOKEN` … +2 |
| Block (20 × 24 mm) | `Align_Block` | `Tray_Block` + slot × `TRAY_PITCH_Y` | `MEM_BLOCK` … +2 |

### Identification: the vacuum corner probe
Both parts are 6 mm thick, so a height measurement cannot separate them. Instead, before the real pick the nozzle touches down at an offset (`PROBE_DX`, `PROBE_DY`) from the feeder centre, **just inside a block corner**. At that point the nozzle cup is sealed by a block but hangs beside a round token:

- vacuum sensor on (`VAC_IN` = 1 within `PROBE_TIMEOUT`) → **block**
- no vacuum → **token**, or an empty level. The centred pick that follows finds nothing on an empty level, counts it, and the robot moves to the next height level (the "timeout → next level" idea from the W05 slides).

With `PROBE_TWO_CORNERS` (on by default) the diagonally opposite corner (−`PROBE_DX`, −`PROBE_DY`) is probed as well, and the part counts as a **block only if both corners seal**. A token can float a few millimetres in the block-sized feeder pocket and cover one corner, but not both (the worst-case analysis is in [`../mechanical/`](../mechanical/), `drawings/probe_check.txt`: one corner fails for a Ø18 mm token, two corners work up to about Ø19 mm).

The vacuum is then switched off, the robot lifts, and the normal centred pick follows (with the one retry from Task 3).

### Probe geometry (must be checked with the real parts)
In the block frame the corner lies at (10, 12) mm. With nozzle cup radius `r`, margin `m` ≈ 0.5 mm and token diameter `D`, the probe point (10 − r − m, 12 − r − m) must lie outside the token:

```
√((10 − r − m)² + (12 − r − m)²)  >  D/2 + r
```

| Cup radius r | Probe point | Distance | Works if token diameter D < |
|-------------:|------------:|---------:|----------------------------:|
| 1.0 mm | (8.5, 10.5) | 13.5 mm | 25 mm |
| 1.5 mm | (8.0, 10.0) | 12.8 mm | 22.6 mm |
| 2.0 mm | (7.5, 9.5) | 12.1 mm | 20.2 mm |

So the probe works when the token is clearly smaller than the 24 mm block side. **If the token is as wide as the block, the probe cannot separate them**; then use the fallback below. `PROBE_DX`/`PROBE_DY` are given in WORLD coordinates, so take them from the robot by jogging: they already include the block orientation in the feeder.

**Requirements.** The blocks must lie in the feeder with a consistent orientation, and both part types must fit the same feeder. A 3D-printed mixed feeder (round-and-rectangle magazine) does both and is the natural mechanical element for this task.

### Fallback: operator-declared order
Uncomment `#define ID_BY_SEQUENCE` and set `PART_SEQ` to the loading order, **bottom part first**, one character per level: `B` block, `T` token, `-` empty. Example: `"BTTBTB"`.

### Tray status in robot memory
The occupied / vacant state of the six tray pockets is kept in memory bits (`MemOn`/`MemSw`, I/O Monitor → Memory). Each part goes to the first vacant pocket of its column, and the bits stay set between runs.
- `SCAN_TRAY` (on by default): at start, the nozzle touches every pocket with vacuum on and rebuilds the bits. A part already in the tray reads as occupied.
- A full column stops the run with **error 8002** *before* the part is picked, so it stays in the feeder.
- A tray map such as `Token: [X][ ][ ]   Block: [X][X][ ]` is printed at start and end.

### Operator controls, HMI and recovery (Task 3 electrical)
The full I/O map, wiring diagram, state machine and PC HMI are in [`../electrical/`](../electrical/README.md). In short:
- **I/O box** (`USE_IO_BOX`): START (green), STOP (red, NC), RESET (orange), AUTO/MANUAL key switch (`USE_MODE_SWITCH`). A parallel task (`IoTask`) latches the presses into memory request bits, so a short press is never missed while the robot moves.
- **AUTO** runs the whole feeder per START. **MANUAL** is step mode at Power Low: one feeder level per START.
- **STOP** ends the cycle after the current part; the tray bits are kept, so the next START continues in the vacant pockets.
- **RESET** clears the tray status when idle, or acknowledges a fault.
- **Stack light** (`USE_LAMPS`): yellow ready, green running, red blinking fault.
- **PC HMI** over TCP/IP (`USE_HMI`): same buttons, tray map, counters and diagnostics ([`../electrical/hmi/`](../electrical/hmi/)).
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
   IdentifyPart: corner probe(s) ── both corners seal: BLOCK / otherwise: TOKEN
   FreeSlot(type) ── column full ──→ Retract_Safe, Error 8002
   centred pick (+1 retry 0.5 mm lower)
      └─ nothing held ──→ empty level, next level
   Align_Block / Align_Token
      └─ part lost ──→ Retract_Safe, Error 8001
   place in vacant pocket, set memory bit
end: report (tokens, blocks, empty levels) + tray map → IDLE
any error → FAULT (vacuum off, red lamp) → RESET → IDLE
```

## Course criteria (W13, Task 3) and where they are covered
| Criterion (W13 slides) | Covered by |
|------------------------|-----------|
| Tools: vacuum nozzle with pressure sensor used to check objects | Corner probe identification, pick verification, tray scan |
| Feeder: mixed tokens and blocks | Single mixed feeder, part type detected per level |
| Feeder: unfulfilled feeder (checking quantity) | Empty levels detected and skipped; count in the report |
| Fixture: detect the block (20 × 24) | Corner probe uses the 20 × 24 corner; orientation must be fixed by the feeder |
| Tray: keep status in robot memory (occupied / vacancy) | Memory bits `MEM_TOKEN`, `MEM_BLOCK`; `FreeSlot`, `ScanTray` |
| Explore cells status with the pressure gauge (feeder, tray) | `ProbeCorner` (feeder), `ScanTray` (tray) |
| I/O, HMI, GUI | I/O box START / STOP / RESET + AUTO/MANUAL, stack light, PC HMI over TCP/IP: [`../electrical/`](../electrical/README.md) |
| Option: auto / manual | AUTO = full feeder per START; MANUAL = step mode at Power Low |
| Option: response to unexpected issues (power cut, pneumatic loss, E-stop) | Pick retry; errors 8001 part lost, 8002 tray full, 8003 air lost; fault state with RESET; tray status in `Global Preserve` survives a power cut; interrupted cycle reported at restart |
| Option: reset function, self-diagnosis | RESET clears the tray status or acknowledges a fault; sensor self-check (8004), lamp test, tray scan, tray map and run report |
| Mechanical element (3D-printed parts) | **Not in the code**: print a mixed feeder for tokens and blocks, and put the CAD/STL files in the repository |

## Parameters to measure in the lab
| Parameter | Current value | How to obtain it |
|-----------|--------------:|------------------|
| Token diameter `D` | **PLACEHOLDER** | Calipers. Check it against the probe-geometry table |
| Block size | 20 × 24 mm (W05 slides) | Confirm with calipers |
| Nozzle cup radius `r` | **PLACEHOLDER** | Calipers on the suction cup |
| Part thickness `PART_H` | 6.0 mm | Calipers; tokens and blocks must be equal |
| `PROBE_DX`, `PROBE_DY` | **PLACEHOLDER** 7.1, 9.1 mm | Jog (Tool 1) from the feeder centre to just inside a block corner; enter the X/Y difference |
| `PROBE_DZ` | 0.0 mm | Raise slightly (+0.3) if the probe pushes the part; lower (−0.3) if a block reads as a token |
| `VAC_IN` | **PLACEHOLDER** 13 | I/O Monitor, with and without a part on the nozzle |
| `PROBE_TIMEOUT` | 0.6 s | Time the sensor needs to switch on with a block |
| Mixed feeder point | `Infeed_Block` | Bottom part of the mixed stack. For another feeder, teach `Infeed_Mixed` and change `#define INFEED_MIXED` |
| `N_LEVELS` | 6 | Height of the mixed feeder in parts |
| `BTN_START`, `BTN_RESET`, `BTN_STOP`, `SEL_AUTO` | **PLACEHOLDER** 0, 1, 2, 3 | I/O Monitor while pressing each button / turning the key ([`../electrical/`](../electrical/README.md#7-commissioning-in-the-lab)) |
| `LAMP_GREEN`, `LAMP_YELLOW`, `LAMP_RED` | **PLACEHOLDER** 9, 10, 11 | `On n` in the Command window |
| `AIR_OK_IN` | **PLACEHOLDER** 4 | Only if an air pressure switch is fitted |
| `MEM_TOKEN`, `MEM_BLOCK` | 0, 8 | Any free memory bits |

### Dry test of the probe (before the full run)
1. Power Low. Place **one block** at level 0, set `N_LEVELS` = 1 and run: the Run window must print `Level 0: BLOCK`.
2. Repeat with **one token**: it must print `Level 0: TOKEN`.
3. If either is wrong, adjust `PROBE_DX`, `PROBE_DY` or `PROBE_DZ`. Note the final values in `docs/workcell-setup.md`.
4. Put one token in tray pocket 0 and run: the first tray map must show `Token: [X][ ][ ]`.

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
| 7b | MANUAL mode, START per level | one level per START, green lamp blinking between steps |
| 7c | Abort the program mid-cycle, run `main` again | warning with the interrupted level; tray map restored |
| 7d | Token pushed against the +X/+Y wall of the feeder pocket | reads TOKEN: only one corner seals (two-corner probe) |
| 8 | One block turned 90° in the feeder | probe may misread it: shows the method's limit |
| 9 | Same orders with `ID_BY_SEQUENCE` | identical results without probing |

## Simulator
Uncomment both `SIM_NO_SENSOR` and `ID_BY_SEQUENCE` to run in the RC+ simulator (the tray scan then reads every pocket as vacant).

## Test results
_(fill in after the lab session)_
