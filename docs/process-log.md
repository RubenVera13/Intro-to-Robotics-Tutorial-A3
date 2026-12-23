# Work process log

One entry per session. Record what was done, the values changed and the problems found, with photos in `/media`.

## 2026-11-29: Planning and repository setup (offline)
- Agreed plan: prepare the programs offline, then use lab session 1 for calibration, pick and place and stacking, lab session 2 for the custom function and a full rehearsal, and commit everything before the final class.
- Created the repository structure and three RC+ projects based on the course `PickPlaceDEMO`.
- Task 1: demo restructured; constants (`#define`) for tool, vacuum output, part heights and tray pitch.
- Task 2: alternating block/token stack with a slow final approach.
- Task 3 (chosen custom function): vacuum-sensor pick verification with one retry and a run report.
- Open questions for the lab: nozzle tool number, pressure-sensor input bit, actual part thicknesses, stack base location.

## 2026-12-03: Task 2 extended to 10 blocks + 10 tokens (offline)
- Final-exam brief (W13) specifies Task 2 as *interfolding, token × 10, block × 10*; the program previously stacked 3 + 3.
- `N_TOKENS` / `N_BLOCKS` = 10. One interleaved stack of 20 parts (120 mm with 6 mm parts).
- New travel plane `TravelZ` (highest object + `CLEAR_Z`, updated after every layer) so transfers cannot sweep through the tall stack or the 60 mm infeeds.
- Slower final approach from layer 10 (`TALL_SPEEDS`), release 0.3 mm above the computed top (`RELEASE_GAP`).
- New entry `main1`: reach check of the highest positions at low power.
- To do in the lab: measure 10 stacked parts ÷ 10 for `TOKEN_H` / `BLOCK_H`; run `main1`.

## 2026-12-10: Lab session, Tasks 1 and 2 validated on the robot
**Robot:** Epson C3-A600S, RC180 controller, RC+ 5.4.7. Task 1 (3 + 3 parts) and Task 2 (10 + 10 stack) both ran to completion. The `Main.prg` files in `task1-pick-and-place/PickPlace` and `task2-stacking/Stacking` are the versions that ran today.

Fixes made in the lab:
- **Points re-taught with Tool 1 active.** `TLSet(1)` has W = 180, so points taught with Tool 0 did not match the nozzle TCP used by the programs (`Tool TOOL_NOZZLE`).
- **`Retract_Safe` re-taught nozzle-down.**
- **Pick height offset:** the pick goes slightly below the nominal infeed level so the nozzle seals on the part, including the bottom part (Task 1: `-1` mm, Task 2: `-0.5` mm in `PickToken` / `PickBlock`).
- **`VAC_SETTLE` raised** from 0.5 s to 0.8 s for a reliable grip and release.
- **Alignment push:** new push sequence with a short `Wait 0.2` after vacuum off and a lower `AccelS 5000` during the push, so the token no longer bounces in the fixture. Blocks keep the infeed U angle (`:U(CU(Infeed_Block))`) in the fixture.
- **`RELEASE_GAP` raised** from 0.3 mm to 1.5 mm (Task 2) so the nozzle no longer presses on the stack.
- **Lower accelerations in Task 2** (`Speed 70`, `Accel 50, 50`, `AccelS 800`) to reduce vibration of the table and the stack.
- `TOKEN_H` / `BLOCK_H` set to 6 mm.

After the session: the re-taught `Points.pts` (Tool 1) was copied into every task project and the Task 0 sim projects, `docs/workcell-setup.md` (point table, reach check) and the Task 0 layout (`make_layout.py`) were updated. Task 1 tray offsets use `TOKEN_PITCH_X/Y` / `BLOCK_PITCH_X/Y` again (same −30 / +30 mm), so at the exam only the two tray points and these settings change.

## 2026-12-14: Task 1 rotated-tray support
The Task 1 tray location is assigned at the exam and may not be aligned with the X or Y axis. The fixed pitch constants (`TOKEN_PITCH_X/Y`, `BLOCK_PITCH_X/Y`) were replaced by pitch vectors computed from two taught points per row (`Tray_Token`/`P8`, `Tray_Block`/`P12`), with a 30 ± 3 mm sanity check before any motion. Alternatives considered: entering the pitch by hand from jogged coordinates (slower and error-prone at the exam), and a `Local` coordinate system (more syntax to verify without a compiler). Not yet compiled or run on the robot.

## 2026-12-18: Final Task 1 / Task 2 code, Task 3 motion update
- **Task 1 and Task 2:** the final lab-tested `Main.prg` files (exam version) are committed. Task 1 uses fixed tray pitches again (−30 / +30 mm along X, blocks placed at `U` −50°) instead of the rotated-tray calculation of 2026-12-14, and its alignment pushes were re-tuned in the lab. Task 2 builds the stack on a new point `Stack_Base` and skips the alignment fixture.
- **Task 3 (sorting by type):** the motion layer now uses the lab-proven values: pick 1 mm below nominal, `VAC_SETTLE` 0.8 s, Task 1 alignment sequences, Task 1 tray pitches and block U offset, Task 2 travel plane and Task 2 speeds in AUTO. If no vacuum sensor is wired, `SIM_NO_SENSOR` now also skips the tray scan. Not yet compiled or run on the robot.
- Still to commit: the lab `Points.pts` containing `Stack_Base`.

## 2026-12-19: Task 3 alternative C, tower build and disassembly
The cell has no vacuum sensor, so a sensor-free Task 3 was added next to the sorting task (unchanged): [`task3-tower-build-disassembly/`](../task3-tower-build-disassembly/).
- The operator types a tower recipe on the HMI (`B`/`T`, up to 6 parts). The robot stacks it on `Stack_Base` with the final Task 2 motion, then takes it apart in reverse, through the alignment fixtures into the tray, with the final Task 1 motion.
- Status memory: job phase, tower height, infeed stock, tray pockets, recipe, step-in-transfer flag and the cycle / part counters are `Global Preserve` variables, committed after every part. After an E-stop or power cut the program names the one part to put back and continues without repeating or skipping a part. Counters survive RESET. A self-check rejects an impossible saved status (error 8008).
- Same I/O box, buzzer, stack light and TCP/IP HMI layer as the sorting task; new PC HMI (later replaced by the Weintek panel and removed from the repository) with a tower drawing and a mock controller that rehearses a power cut.
- Verified: HMI against the mock (scripted test). Not yet compiled or run on the robot; it needs the lab `Points.pts` with `Stack_Base`.

## 2026-12-19: tower HMI on the Weintek touch panel
The lab touch panel (W05 slide 19) is a Weintek HMI, which cannot run the Python HMI. Added [`electrical/hmi-weintek/`](../electrical/hmi-weintek/): an EasyBuilder Pro build guide, screen layout with addresses, and one macro that uses a *Free Protocol (Ethernet)* device to talk to the existing HMI server on port #201.
- `Main.prg` gets a new HMI command `PANEL` (function `HmiPanel`): the `STATUS` information as one fixed-width line of digits, easy to decode in a panel macro. Nothing else in the job logic changed.
- Weintek's native Epson driver was not chosen: it relies on Remote Ethernet control, not confirmed for the RC180 / RC+ 5.4.7, and would change how the program is started.
- Verified: `PANEL` agrees with `STATUS` in the mock over a full job; a Python copy of the macro ran complete jobs against the mock. Not yet compiled in RC+ or EBPro.

## 2026-12-20: Task 3 final version TowerABCD, Weintek panel over Modbus TCP
- **Task selected:** tower build and disassembly. New project [`TowerABCD/`](../task3-tower-build-disassembly/TowerABCD/): up to four towers TW1–TW4 at the corners of a 60 mm square around `Stack_Base` (Local 4), 5 parts per tower, 10 tokens + 10 blocks in total, optional disassembly back to the infeeds. The first version `Tower/` is kept unchanged.
- **Panel:** EBPro project `TowerPanelABCD` on the Weintek MT8072iP (192.168.50.2): screen 10 shows the status of each tower, a job summary and English operator messages with an ERROR lamp; screen 11 selects the towers, their composition (ALT-T, ALT-B, ALL-T, ALL-B, CUSTOM) and height, with presets. Compiled with 0 errors and downloaded to the panel.
- **HMI link, from text protocol to Modbus TCP** (all times Taipei, lab with the real RC180 and panel):

  | Time | Symptom | Cause found | Fix |
  |------|---------|-------------|-----|
  | 12:46 | RC+ log "panel disconnected (ChkNet = -3)" in a loop, COMM blinking | the 65-character `PANEL` reply sometimes took longer than the 400 ms read of the EBPro macro; an empty read made the panel close and reopen the socket | both macro reads wait 1000 ms; one "panel connected" after the restart, no more drops |
  | 13:09 | after SEND TOWERS the panel showed NO COMM and a `PANEL` line in the command-reply field | a late reply shifted the reply stream: every command then read the answer of the previous one | macro skips stale lines (first `OK`/`ERR` line = command reply, first `P`+64 digits = status); controller replies before the slow `Global Preserve` writes |
  | 14:00 | the text link stayed fragile | the team decided to leave a protocol in which every exchange depends on the timing of a socket the panel opens and closes | **protocol changed to Modbus TCP**: the panel becomes a passive EBPro MODBUS Server (port 502), the controller task `HmiModbus` is the client, reads buttons and setup and writes every status word every 0.1 s; the panel macro is reduced to a heartbeat watchdog (`LW-360`). COMM and RESET worked at the first test |
  | 15:45 | SEND TOWERS → "HMI: Modbus error 2371 - reconnecting" in a loop | 2371 = string length out of range; the log (error line + stage number added for diagnosis) then showed error 2243 in `SplitTowers`: in RC+ 5.4 `InStr` does **not** return 0 when the text is missing, so the recipe parser never ended | `SplitTowers` scans the recipe character by character; `Mid$`/`Left$` never read past the end of a string. SEND TOWERS then worked (towers TO BUILD) |
  | 16:21 | ERROR lamp red although there was no error | the bit lamp on screen 10 had *Invert signal* checked in EBPro | unchecked; the controller now writes `LB-205` every cycle (rejected command for about 10 s, FAULT or an error code) |

  Lessons: test the worst-case reply length and timing early; keep the panel passive and let the controller own the cycle; never test `InStr = 0` in SPEL+ on RC+ 5.4; log the program line and a stage number in every error handler.
- **Cell changes:** `USE_BUZZER` off because OUT 9 drives a cylinder on this cell; softer contact (infeed pick +0.5 mm, tower pick 0, release gap 3 mm). Infeeds and `Stack_Base` re-taught in Local 4 (`TowerABCD/Points.pts`).
- **Verified in the lab:** COMM OK, RESET and SEND TOWERS accepted, tower status shown on the panel. Still to do: a complete build and disassembly on the robot, and a video.

## 2026-12-20: Repository organized for grading
- Task 3 folders renamed: the selected tower task is `task3-tower-build-disassembly/`; the Task 3 designs that were not selected (sorting by type, vacuum check) and the PC HMIs were removed; the Weintek panel is the only HMI.
- `task2-stacking/Stacking/Points.pts` now contains `Stack_Base` (P9, Local 4, taught in the lab on 2026-12-19), which the final Task 2 program needs.
- The two parts printed for the cell were added to `mechanical/printed/`.
- Wiring diagram renamed `electrical/wiring/task3_wiring.*` (no vacuum sensor on the cell, buzzer unused) and `electrical/README.md` rewritten for the tower task.

## 2026-12-21/22: TowerABCD tuned on the robot (final values)
- **Infeed pick pressed too hard / missed parts.** Cause: points taught in Local 4 and with the wrong height reference, and part thickness. Fix: `Infeed_Token`, `Infeed_Block` and `Stack_Base` re-taught in **Local 0 with Tool 1**, Z = top of ONE part; measured parts are thinner than 6 mm, final `TOKEN_H` / `BLOCK_H` **5.55 mm**; `INFEED_PICK_DZ` 0, `TOWER_PICK_DZ` 1.0, `RELEASE_GAP` 3.0.
- **New 99 × 99 mm base plate.** `Stack_Base` is now tower A (TW1); the other towers are at (-55, 0), (-55, +55) and (0, +55) mm. +X from `Stack_Base` was out of reach (FAULT 4007).
- **RC+ gotcha:** a file copied into the project folder while `Main.prg` is open in the RC+ editor is overwritten by the editor's buffer at the next Rebuild. Close the editor tab first, or edit in RC+.
- **Panel:** the ERROR lamp (LB-205) had *Invert signal* checked; fixed and downloaded.
- Controller project, points and panel files committed as they are on the lab PC.

## Upcoming
- **Tuesday 2026-12-22:** GitHub evaluation.
- **W15:** Task 3 evaluation (TowerABCD with the Weintek panel), then the Task 3 simulation recording for Task 0.
- Add a dated entry above after each session, with the values changed and photos in `/media`.
