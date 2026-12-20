# Weintek touch-panel HMI for the tower cell (Task 3, variant C)

![Screen layout](screen_layout.png)

This folder holds the operator HMI of the first tower version on the lab's **Weintek touch panel** (W05 Challenge, slide 19, "HMI: create the button on touch screen"). A Weintek panel cannot run Python, so the screen is rebuilt in **EasyBuilder Pro (EBPro)** and one macro does the communication.

| File | Purpose |
|------|---------|
| [`TowerPanel.emtp`](TowerPanel.emtp) | The built EBPro project (MT8072iP, 800 × 480, EBPro V6.10.02.497): device `RC180`, macro `TowerComm`, operator screen. Open it in EBPro, *Compile*, *Download* |
| [`tower_comm_macro.txt`](tower_comm_macro.txt) | The only macro of the panel project: sends button commands, polls the robot, fills the screen addresses |
| [`PANEL_PROTOCOL.md`](PANEL_PROTOCOL.md) | The fixed-width `PANEL` status line the macro decodes |
| [`screen_layout.png`](screen_layout.png) | Screen drawing (800 × 480) with the address of every object (`make_screen_layout.py` draws it) |
| [`panel_emulator.py`](panel_emulator.py) | Python copy of the macro, to test the protocol and the decoding without a panel |
| [`TOWER_PROTOCOL.md`](TOWER_PROTOCOL.md) | Text commands of the controller's HMI server on port #201 (`Tower/Main.prg`) |
| [`tower_mock.py`](tower_mock.py) / [`tower_protocol.py`](tower_protocol.py) | Controller stand-in for testing the panel without the robot (power cut included) |

## 1. Chosen route and why

| Route | Verdict |
|-------|---------|
| **Free Protocol (Ethernet) + macro, using the existing tower HMI server on port #201** | **Chosen.** Works with any controller that has TCP/IP, keeps all job logic, preserved status and recipe checks in `Main.prg`, keeps the program started from RC+ as today, and can be rehearsed against `tower_mock.py`. Only SPEL+ change: the new `PANEL` command. |
| Weintek's native "Epson Robot Controller" driver | Not chosen. It uses Epson *Remote Ethernet* (port 5000), documented for RC+ 7 controllers; support on the RC180 with RC+ 5.4.7 is not confirmed, and it requires making Remote Ethernet the control device, which changes how `main` is started in the lab. The recipe and the job status (Global Preserve variables) would also need extra mirroring into memory I/O. Worth a look only if the lab PC shows *Remote Ethernet* under *Setup > System Configuration > Controller > Remote Control*. |
| Modbus TCP | Not available on the RC180 without a fieldbus option board. |

```
 Weintek panel (TCP client)                RC180 controller (TCP server)
 Free Protocol device "RC180"  ── Ethernet ──>  port #201 = TCP 2001, task HmiServer
 macro TowerComm every 0.5 s:                   START / STOP / RESET / AUTO / MANUAL /
   one pending button command  ───────────>     SEQ <recipe> / CLEARCOUNT  -> "OK ..." / "ERR ..."
   PANEL                        ───────────>     "P0140621221100..." (42 characters)
   decode -> LW-300.. LB-200..                  MEM_REQ_* bits, Global Preserve status
```

The controller accepts **one** client on port #201: do not connect a second client at the same time. The I/O box buttons keep working in parallel.

## 2. Controller side (RC+ 5.4.7)

1. Use the `Tower` project from [`task3-tower-build-disassembly/Tower/`](../../task3-tower-build-disassembly/Tower/) (this branch: `Main.prg` includes `HmiPanel`).
2. In `Main.prg`, uncomment `#define USE_HMI` (and keep `USE_IO_BOX` as in the lab).
3. *Setup > System Configuration > Controller > TCP/IP*, port **#201**: Host = **panel IP address**, Port = **2001**, Terminator = **CRLF**, Protocol = TCP. *Apply*, let the controller restart.
4. Build, run `main`. The Run window prints `HMI: waiting for the PC on port #201`, then `HMI: PC connected` when the panel connects.

## 3. Panel addresses (Local HMI)

| Address | Type | Meaning | Object |
|---------|------|---------|--------|
| LB-100 | bit | START request | Set Bit, Set ON |
| LB-101 | bit | STOP request | Set Bit, Set ON |
| LB-102 | bit | RESET request | Set Bit, Set ON, confirmation |
| LB-103 / LB-104 | bit | AUTO / MANUAL request | Set Bit, Set ON |
| LB-105 | bit | CLEARCOUNT request | Set Bit, Set ON, confirmation |
| LB-106 | bit | send the custom recipe in LW-200 | Set Bit, Set ON |
| LB-107..110 | bit | send preset BTBTBT / BBBTTT / BTB / BTTB | Set Bit, Set ON |
| LB-200 | bit | communication OK (macro) | Bit lamp; enables the buttons |
| LB-201 | bit | recipe may be changed (IDLE and EMPTY) | enables the recipe objects |
| LW-200..202 | ASCII, 6 chars | custom recipe, bottom first, `B`/`T` | ASCII input |
| LW-300+pos | word | raw digit at character `pos` of the PANEL line | see below |
| LW-301 | word | state 0..4 | Word lamp: IDLE yellow, RUN green, STEP yellow, FAULT red, RECOVER red |
| LW-302 | word | mode 0/1 | Word lamp: MANUAL / AUTO |
| LW-303 | word | phase 0..4 | Word lamp: EMPTY / BUILD / BUILT / DISASM / DONE |
| LW-304 / LW-305 | word | layers on tower / recipe length | Numeric (display only) |
| LW-316..318 | word | token pockets 0..2 | Word lamp 2 states |
| LW-319..321 | word | block pockets 0..2 | Word lamp 2 states |
| LW-332 / LW-333 / LW-334 | word | stop requested / fault / busy | Word lamps (optional) |
| LW-341 | word | air: 0 lost, 1 OK, 2 no switch | Word lamp (optional) |
| LW-350 / LW-351 | word | tokens / blocks left | Numeric |
| LW-352 | 32-bit | completed cycles | Numeric, 32-bit unsigned |
| LW-354 | 32-bit | parts moved | Numeric, 32-bit unsigned |
| LW-356 | word | last error number | Numeric |
| LW-357 | word | error text 0..6 | Word lamp: 0 no error, 1 8002 tray column full, 2 8003 air lost, 3 8005 infeed empty, 4 8006 recipe not valid, 5 8008 preserved status not consistent, 6 other (see number) |
| LW-360 | word | failed polls in a row | Numeric (diagnostics) |
| LW-370..375 | word | tower layers, bottom = LW-370 | Word lamp 6 states: 0 not in recipe (invisible), 1 token planned (outline), 2 block planned (outline), 3 TOKEN, 4 BLOCK, 5 IN TRANSFER (blue, blink) |
| LW-400..419 | ASCII, 40 chars | last command reply (`OK START`, `ERR BUSY`, `NO REPLY`...) | ASCII display |

## 4. Build the project in EasyBuilder Pro

Use the EBPro version that matches the lab panel (model on the label at the back, e.g. cMT or MT8000 iE series). Menu names may differ slightly between versions.

1. **New project**: *File > New*, select the panel model, landscape 800 × 480 (or the panel's resolution; scale the layout).
2. **Device**: *Home > System Parameters > Device > New Device/Server*:
   - Name **`RC180`** (the macro uses this exact name), Location *Local*, Device type **Free Protocol**, Interface **Ethernet**.
   - IP = controller address, Port = **2001**. Timeout about 1 s. *OK*.
3. **Panel network address**: set the panel's own IP (same subnet as the controller, unused address) in the panel's system settings, and write the same address in controller port #201 (section 2, step 3).
4. **Macro**: *Project > Macro > New*, name `TowerComm`, paste the whole of [`tower_comm_macro.txt`](tower_comm_macro.txt), *Compile* (must report 0 errors). Tick **Periodical execution** and set the interval to about **500 ms**. Do not tick other triggers.
5. **Screen objects** (layout and addresses in [`screen_layout.png`](screen_layout.png) and section 3):
   - Six **Set Bit** buttons START, STOP, RESET, AUTO, MANUAL, CLR CNT on LB-100..105, mode *Set ON*. In each, *Security > Object control by bit*: enable when **LB-200 = ON**. For RESET and CLR CNT also tick **Confirmation request** (RESET in an unfinished job starts a new job).
   - **ASCII input** on LW-200, 6 characters; **Set Bit** *SEND* on LB-106; four preset **Set Bit** buttons on LB-107..110. All five: enable by **LB-201 = ON**.
   - **Word lamps**: state LW-301, mode LW-302, phase LW-303, error text LW-357, tray pockets LW-316..321, tower layers LW-370..375 (one rectangle per layer, LW-370 at the bottom). Set the number of states and the text/colour of each state as in section 3.
   - **Numeric** objects (input disabled): LW-304, LW-350, LW-351, LW-352 and LW-354 (32-bit unsigned), LW-356, LW-360.
   - **ASCII display** on LW-400, 40 characters (last reply).
   - **Bit lamp** LB-200: green "COMM OK" / red "NO COMM".
6. **Save, compile** (*Project > Compile*), then test as in section 5 before downloading.
7. **Download** to the panel (*Project > Download*, Ethernet or USB stick as allowed in the lab).

### Notes from the real build (2026-12-19, lab PC, MT8072iP)
- Device type in EBPro V6.10 is *Free Protocol > Client* (`FREE_PROTOCOL.e30`), I/F Ethernet, *Settings...* opens the IP/port dialog.
- The macro compiler rejects expressions as array indices (`tx[n + 1]`, error C34) and as `for` bounds; the macro in this folder already uses helper variables. Result: 0 errors, 27 warnings (uninitialised variables, harmless; *Auto. initialize variables* is ticked).
- ASCII objects: the number of words is set in the address dialog (the button showing the data type next to *Address*), not on the General tab. LW-200 uses 3 words, LW-400 uses 20 words.
- Exact position and size of any object: *Properties > Profile* (X, Y, Width, Height).
- The default font of the template (Bahnschrift) fails to build fonts on this PC; replaced by Arial (*Project > Language & Font > Font Management > Replace*, and Language 1 font = Arial).
- Built screen: 11 Set Bit buttons (START..CLR CNT enabled by LB-200, recipe buttons by LB-201, confirmation on RESET and CLR CNT), ASCII input LW-200, ASCII display LW-400, bit lamp LB-200, word lamps LW-301/302/303/357, tower lamps LW-370..375, numerics LW-304/350/351/352 (32-bit)/354 (32-bit)/356/360 with text labels. Not built yet: the tray-pocket lamps LW-316..321.

## 5. Test without the robot

**Protocol and decoding (any PC, no EBPro):**
```bash
cd electrical/hmi-weintek && python tower_mock.py --fresh --part-time 0.3    # terminal 1
cd electrical/hmi-weintek && python panel_emulator.py --demo                 # terminal 2
```
The emulator presses SEND (custom recipe `TBBT`), AUTO and START exactly as the macro would, then prints the decoded panel addresses every 0.5 s until the job is `DONE`.

**The real EBPro project:**
- *Online simulation* on the same PC: start `python tower_mock.py` and set the device IP temporarily to `127.0.0.1`, port 2001. Restore the controller IP before downloading.
- Or with the real panel: run `python tower_mock.py --host 0.0.0.0` on a PC in the panel's network and point the device IP at that PC.
- Rehearse a power cut: `python tower_mock.py --power-cut-at 4`, restart it, the panel must show RECOVER, RESET (confirmation), START finishes the job.

## 6. In the lab

1. Network: panel, controller (and the PC, if used) on the same switch/subnet; check with the panel's ping tool if available.
2. Controller set up as in section 2; run `main`.
3. Panel: COMM OK turns green within a second; the status words follow the I/O box.
4. Check every button once in MANUAL at Power Low (one part per START), then a full AUTO cycle.
5. If COMM stays red: wrong IP/port on either side, port #201 Host not set to the panel IP, `USE_HMI` not defined, or another client is still connected (one client only).

## Verified / not verified
- **Verified (2026-12-19)**: `PANEL` in `tower_mock.py` agrees with `STATUS` field by field over a whole AUTO job; `panel_emulator.py` (same byte logic as the macro) completed custom-recipe and preset jobs against the mock, including the tower lamps and tray pockets.
- **Verified (2026-12-19, lab PC)**: Tower `Main.prg` with `HmiPanel`, `USE_HMI` and `USE_IO_BOX` builds on RC+ 5.4.7 with no errors; `TowerPanel.emtp` compiles in EBPro V6.10.02.497 with 0 errors.
- **Not verified**: the panel has not been downloaded or tested against the running controller yet (the panel still held another project).
