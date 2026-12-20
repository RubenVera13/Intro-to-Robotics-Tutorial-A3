# PC operator HMI for the tower cell (Task 3, variant C)

![HMI screenshot](hmi_screenshot.png)

Operator GUI for [`task3-tower-build-disassembly/Tower/`](../../task3-tower-build-disassembly/). It uses the same connection, buttons and stack-light logic as the sorting HMI in [`../hmi/`](../hmi/), with a tower recipe and the job status instead of the tray sorting view.

| File | Purpose |
|------|---------|
| `tower_hmi.py` | Operator GUI (Tkinter, Python standard library only) |
| `tower_protocol.py` | Status parser, recipe check and error texts shared by the GUI and the mock |
| `tower_mock.py` | Stand-in for the controller with the same job logic and a file that plays the preserved memory, so a power cut can be rehearsed |
| [`PROTOCOL.md`](PROTOCOL.md) | Command and status format |

## What the operator sees
- **START / STOP / RESET**, identical to the I/O box buttons. RESET during an unfinished job asks for confirmation, because it starts a new job.
- **AUTO / MANUAL**: AUTO builds and takes apart the tower with one START; MANUAL moves one part per START at Power Low.
- **Tower recipe** typed by the operator (bottom first, `B`/`T`, up to 6 parts, at most 3 of each), with preset buttons. It is checked on the PC and again by the controller.
- **Tower drawing**: layers already placed are filled, layers still to build are dashed, and the part in transfer blinks blue.
- **Tray map** and **infeed stock** read from robot memory.
- **Status memory**: completed cycles and parts moved. They survive RESET and power cuts; *Clear counters* sets them to zero.
- **Diagnostics**: last error with its meaning, air pressure, stop request, transfer in progress.
- **Event log** on screen and in `hmi_events.log`.

## 1. Try it without the robot
```bash
cd electrical/hmi-tower
python tower_mock.py                          # terminal 1
python tower_hmi.py --host 127.0.0.1 --connect  # terminal 2
```
Rehearse a power cut: `python tower_mock.py --power-cut-at 4` stops the mock during the 4th part. Start it again with `python tower_mock.py`: the HMI shows `RECOVER` and the layer that was interrupted, RESET confirms, START finishes the job without repeating or skipping a part. `--fresh` deletes the saved status.

## 2. Use it with the controller
Same set-up as the sorting HMI ([`../hmi/README.md`](../hmi/README.md#2-use-it-with-the-controller)): join the robot network, configure port #201 (PC address, port 2001, CRLF, TCP), uncomment `#define USE_HMI` in `task3-tower-build-disassembly/Tower/Main.prg`, rebuild, run `main`, then `python tower_hmi.py --host <controller IP>` and **Connect**.

## Verified
`tower_mock.py` with a scripted client: recipe validation (length, characters, too many tokens), AUTO build + disassembly with the tray map and counters updated, `SEQ` refused while a job is unfinished, MANUAL one part per START, STOP with the job kept, RESET (new job, counters kept), a simulated power cut during a part followed by `RECOVER`, RESET and completion with the correct counts, `CLEARCOUNT`. The GUI was rendered against the mock (screenshot above). The SPEL+ side has not run on a controller yet.
