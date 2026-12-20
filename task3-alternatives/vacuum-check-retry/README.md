# Task 3: Custom function: vacuum-verified pick and place

Project: [`Custom/`](Custom/) (open `Custom.sprj` in RC+ 5).

## Concept
The Task 1 cycle normally assumes every pick succeeds. This version uses the **vacuum pressure sensor** to confirm that a part is actually on the nozzle and reacts when it is not:

| Situation | Reaction |
|-----------|----------|
| No part sensed after a pick | Vacuum off, retry once 0.5 mm lower (`RETRY_DZ`) |
| Still no part | Level counted as *missing*, robot continues with the next level |
| Part lost after alignment | Vacuum off, move to `Retract_Safe`, stop with user error 8001 |
| End of run | Report of parts placed and parts missing |

This addresses the course's challenge task "explore the status by vacuum pressure gauge (sensor): check feeder, fixture and tray status".

## Flowchart (per part)
```
Pick → sensor OK? ── yes ──→ Align → sensor OK? ── yes ──→ Place → placed + 1
          │ no                          │ no
       Retry lower                   Retract_Safe, Error 8001
          │
     sensor OK? ── no ──→ missing + 1, next part
```

## Settings to check in the lab
- `VAC_IN`: input bit of the pressure sensor (currently a **placeholder**, 13). Check it in the I/O Monitor with a part held and without one.
- `VAC_TIMEOUT`: time allowed for the sensor to switch on (1.0 s).
- `SIM_NO_SENSOR`: uncomment to run in the RC+ simulator, where the sensor never switches on.

## Test plan
1. Normal run with all parts: 6 placed, 0 missing.
2. Remove one part from the infeed: that level is reported missing and the run continues.
3. Remove a part from the nozzle by hand after alignment: the robot stops safely with error 8001.

## Test results
_(fill in after lab session 2)_
