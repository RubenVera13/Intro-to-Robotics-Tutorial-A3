# PC operator HMI (TCP/IP)

![HMI screenshot](hmi_screenshot.png)

| File | Purpose |
|------|---------|
| `hmi_app.py` | Operator GUI (Tkinter, Python standard library only) |
| `hmi_protocol.py` | Status parser and error texts shared by the GUI and the mock |
| `mock_controller.py` | Stand-in for the controller: same protocol and cell logic, for testing and for rehearsing the demo without the robot |
| [`PROTOCOL.md`](PROTOCOL.md) | Command and status format |

## What the operator sees
- **START / STOP / RESET** buttons, identical in function to the I/O box buttons.
- **Loading order** of the mixed feeder (bottom first, `B`/`T`/`-`), sent to the robot before START. The part type comes from this order, because a vacuum touch cannot tell the official token and block apart.
- **AUTO / MANUAL** selection, equivalent to the blue / white buttons of the I/O box.
- **Stack light mirror** with the same lamp logic as the real stack light.
- **Cell status:** state, mode, feeder level, tokens / blocks sorted, empty feeder levels.
- **Tray map** read from robot memory: filled pockets are occupied.
- **Diagnostics:** last error number with its meaning, vacuum sensor, air pressure, stop request.
- **Event log** on screen and in `hmi_events.log` (useful for the process log on GitHub).

## 1. Try it without the robot
Python 3.8 or newer (python.org installer on Windows includes Tkinter).

```bash
cd electrical/hmi
python mock_controller.py                     # terminal 1
python hmi_app.py --host 127.0.0.1 --connect  # terminal 2
```

Options of the mock: `--feeder BTB-TT` (loading order, bottom first), `--fault-level 2` (simulate error 8001 at level 2), `--part-time 1.5`.

## 2. Use it with the controller
1. **Network.** In the lab the controllers are reached over the lab Wi-Fi/Ethernet, as in the W6/W7 slides "Remote Connect: Ethernet": join the robot's network (for example *EPSON Robot 4*). The slides show Robot 4 at **192.168.50.3** (mask 255.255.255.0); check the address of your robot in RC+ under Setup > Controller > Configuration. That is the address to give `hmi_app.py`.
2. **Port #201.** In RC+: Setup > System Configuration > Controller > TCP/IP, port **201**: *Host Name/IP* = the PC's address, *TCP/IP Port* = **2001**, *Terminator* = **CRLF**, *Protocol* = TCP. Apply and restart the controller if asked.
3. **Program.** In `task3-alternatives/sorting-by-type/Sorting/Main.prg` uncomment `#define USE_HMI`, rebuild, and run `main`. The Run window prints `HMI: waiting for the PC on port #201`.
4. **PC.** `python hmi_app.py --host <controller IP>`, then **Connect**. The Run window prints `HMI: PC connected` and the HMI shows `IDLE`.
5. If the HMI shows **NO LINK**, the program is not running, the E-stop is active, port #201 is set up differently, or a firewall blocks the connection (test with `ping`, then with PuTTY Raw on port 2001 and the command `STATUS`).

The I/O box keeps working with or without the PC. Both interfaces set the same request bits in robot memory, so the operator can use either.

## Verified
`mock_controller.py` + a scripted client: START → RUN → IDLE with the tray map updated; MANUAL step mode (one level per START); STOP before the next level; RESET clears the tray; `SEQ` accepted and validated (length, characters); unknown commands rejected. The GUI was rendered against the mock (screenshot above). The SPEL+ side has not run on a controller yet: verify it in the lab (commissioning steps in [`../README.md`](../README.md#8-commissioning-in-the-lab)).
