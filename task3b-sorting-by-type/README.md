# Task 3 (variant B): Sorting by type

Project: [`Sorting/`](Sorting/) (open `Sorting.sprj` in RC+ 5). This is an alternative to the vacuum-verified Task 3 in `Custom/`, which is unchanged.

## Concept
Tokens and blocks are loaded **together, in random order, in one mixed infeed stack**. For every part, from the top of the stack down, the robot identifies the type and sends the part to the matching alignment fixture and tray column:

| Type | Fixture | Tray column | Counter |
|------|---------|-------------|---------|
| Token (round) | `Align_Token` | `Tray_Token` + slot × `TRAY_PITCH_Y` | `NToken` |
| Block (square) | `Align_Block` | `Tray_Block` + slot × `TRAY_PITCH_Y` | `NBlock` |

### Identification: the vacuum corner probe
Both parts are 6 mm thick, so a height measurement cannot separate them. Instead, before the real pick the nozzle touches down at an XY offset `PROBE_R` from the stack centre, in the direction `PROBE_ANG` of a block corner. At that point the nozzle sits **on the corner of a square block** but **beside a round token**:

- vacuum sensor on (`VAC_IN` = 1 within `PROBE_TIMEOUT`) → **block**
- no vacuum → **token** (or an empty level, which the centred pick that follows detects and counts as empty)

The vacuum is then switched off, the robot lifts, and the normal centred pick follows (with the one retry from Task 3). Only existing hardware is used: the nozzle and its pressure sensor.

**Geometry condition.** With token diameter `D`, block side `S` and nozzle cup radius `r` (all in mm), the probe point must be off the token and fully on the block:

```
D/2 + r  <  PROBE_R  <=  √2 · (S/2 − r)
```

Example: `D = S = 30`, `r = 2` → 17 < `PROBE_R` ≤ 18.4, so `PROBE_R = 18`. If the window is empty (token much larger than the block, or a wide cup), the probe cannot work; use the fallback below.

**Requirements.** The blocks must lie in the magazine with a consistent orientation (the magazine walls normally ensure this), and both part types must fit the same magazine.

### Fallback: operator-declared order
If the probe proves unreliable, uncomment `#define ID_BY_SEQUENCE` and set `PART_SEQ` to the loading order, **bottom part first**, one character per level: `B` block, `T` token, `-` empty. Example: `"BTTBTB"`. The rest of the program is identical.

## Flowchart (per infeed level, top level first)
```
           ┌─────────── IdentifyPart(level) ───────────┐
           │  probe at corner offset, vacuum on        │
           │  VAC_IN within PROBE_TIMEOUT?             │
           └──────── yes: BLOCK ── no: TOKEN ──────────┘
                          │              │
              tray column full? ── yes ──→ Retract_Safe, Error 8002
                          │ no
                 centred pick (+1 retry 0.5 mm lower)
                          │
               sensor OK? ── no ──→ empty level, NMissing + 1, next level
                          │ yes
            Align_Block / Align_Token
                          │
               sensor OK? ── no ──→ Retract_Safe, Error 8001
                          │ yes
     Tray_Block slot NBlock / Tray_Token slot NToken, counter + 1
```
End of run: report of tokens sorted, blocks sorted and empty levels.

## Parameters to measure in the lab
Values marked **PLACEHOLDER** in `Main.prg` must be measured before the first run.

| Parameter | Current value | How to obtain it |
|-----------|--------------:|------------------|
| Token diameter `D` | **PLACEHOLDER** (30 mm assumed) | Calipers |
| Block side `S` | **PLACEHOLDER** (30 mm assumed) | Calipers |
| Nozzle cup radius `r` | **PLACEHOLDER** (2 mm assumed) | Calipers on the suction cup |
| Part thickness `PART_H` | 6.0 mm | Calipers; tokens and blocks must be equal |
| `PROBE_R` | **PLACEHOLDER** 18.0 mm | From the geometry condition above |
| `PROBE_ANG` | **PLACEHOLDER** 45° | Jog (Tool 1) from the stack centre to over a block corner; angle of that direction in World XY (0° = +X) |
| `PROBE_DZ` | 0.0 mm | Raise slightly (+0.3) if the probe pushes the block; lower (−0.3) if a block reads as token |
| `VAC_IN` | **PLACEHOLDER** 13 | I/O Monitor, with and without a part on the nozzle |
| `PROBE_TIMEOUT` | 0.6 s | Time the sensor needs to switch on; check with a block |
| Mixed infeed point | `Infeed_Block` | Bottom part of the mixed stack. To use another magazine, teach a point `Infeed_Mixed` and change `#define INFEED_MIXED` |
| `N_LEVELS` | 6 | Parts in the mixed stack |
| `TRAY_SLOTS` | 3 | Slots per tray column; a 4th part of one type stops the run with error 8002 |

### Dry test of the probe (before the full run)
1. Power Low. Place **one block** at level 0 and run `main` with `N_LEVELS` = 1: the Run window must print `Level 0: BLOCK`.
2. Repeat with **one token**: it must print `Level 0: TOKEN`.
3. If either is wrong, adjust `PROBE_R`, `PROBE_ANG` or `PROBE_DZ` and repeat. Note the final values in `docs/workcell-setup.md`.

## Test plan
| # | Loading order (bottom → top) | Expected result |
|---|-----------------------------|-----------------|
| 1 | `BBBTTT` | 3 tokens, 3 blocks sorted, 0 empty |
| 2 | `TBTBTB` | 3 tokens, 3 blocks sorted, 0 empty |
| 3 | Random (roll a die, record it) | 3 + 3 sorted, each part in its column |
| 4 | 5 parts only (top level empty) | top level reported empty, 5 sorted |
| 5 | 4 blocks + 2 tokens | stops with error 8002 before the 4th block is picked |
| 6 | One block rotated ~45° in the magazine | probe may read it as a token: shows the method's limit |
| 7 | Same orders with `ID_BY_SEQUENCE` | identical results without probing |

## Simulator
Uncomment both `SIM_NO_SENSOR` and `ID_BY_SEQUENCE` to run the program in the RC+ simulator.

## Test results
_(fill in after the lab session)_
