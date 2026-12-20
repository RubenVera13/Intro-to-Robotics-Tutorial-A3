# Weintek panel for the ABCD towers (second screen "Torres ABCD")

![Screen 2 layout](screen_abcd.png)

Panel side of [`task3c-tower-disassembly/TowerABCD/`](../../task3c-tower-disassembly/TowerABCD/): the operator chooses a tower for each corner A, B, C, D of the perimeter, starts the build, sees the four towers grow on the screen, and disassembles them when wanted. Same route as the Tower panel ([`README.md`](README.md)): EBPro Free Protocol device `RC180`, one periodic macro, controller port #201.

| File | Purpose |
|------|---------|
| [`tower_abcd_macro.txt`](tower_abcd_macro.txt) | Macro `TowerABCD` (replaces `TowerComm` in the ABCD panel project) |
| [`ABCD_PROTOCOL.md`](ABCD_PROTOCOL.md) | New commands `TOWERS`, `DISASM`, `AUTODIS` and the 67-character `PANEL` line |
| [`screen_abcd.png`](screen_abcd.png) | Screen 2 drawing with every address (`make_screen_abcd.py`) |
| [`abcd_mock.py`](abcd_mock.py) | Controller stand-in that runs the TowerABCD job logic (power cut included) |
| [`abcd_panel_emulator.py`](abcd_panel_emulator.py) | Python copy of the macro; `--selftest` runs 34 scripted checks against the mock |

The Tower project and `TowerPanel.emtp` stay unchanged. The ABCD panel only talks to the TowerABCD program (the PANEL line is longer), so download the panel project that matches the program on the controller.

## Addresses

Screen 1 keeps all its objects and addresses. What changes or is new:

| Address | Type | Meaning | Object |
|---------|------|---------|--------|
| LB-106 | bit | screen 1 SEND: tower at corner A only (`SEQ`) | unchanged |
| LB-107..110 | bit | presets `BT,BT,BT,-` / `BT,TB,B,T` / `BTB,-,TBT,-` / `B,T,B,T` | relabel the screen-1 presets (or move them to screen 2) |
| LB-111 | bit | ENVIAR TORRES: sends `TOWERS <LW-210>,<LW-213>,<LW-216>,<LW-219>` | Set Bit, Set ON, enabled by LB-201 |
| LB-112 | bit | DESARMAR (`DISASM`) | Set Bit, Set ON, enabled by LB-202, confirmation |
| LB-113 / LB-114 | bit | auto-disassemble on / off | Set Bit, Set ON |
| LB-202 | bit | towers built, may be disassembled (IDLE + BUILT) | enable bit |
| LB-203 | bit | auto-disassemble is on | Bit lamp |
| LB-204 | bit | disassembly goes to the infeeds (`DISASM_TO_INFEED`) | Bit lamp (optional) |
| LW-210 / 213 / 216 / 219 | ASCII, 6 chars (3 words) | recipe of corner A / B / C / D, bottom first, empty = no tower | ASCII input, enabled by LB-201 |
| LW-380..383 | word | parts placed at A..D | Numeric |
| LW-500..523 | word | tower lamps, corner c layer l = LW-500 + 6c + l (bottom = l 0) | Word lamp, 6 states (as LW-370..375) |
| LW-370..375, LW-376 | word | screen 1 tower = the active corner (part in transfer, otherwise the last corner with parts), LW-376 its index | add a word lamp "A/B/C/D" on LW-376 next to the screen-1 tower |
| LW-600..666 | word | raw PANEL digits (diagnostics) | none |

Words LW-301..305, LW-316..321, LW-332..334, LW-341, LW-350..360 and LW-400 keep their meaning (written by the new macro from the new positions).

Word-lamp states for LW-500..523 (same as LW-370..375): 0 no part in the recipe (transparent, no text), 1 token planned (outline only), 2 block planned (outline only), 3 TOKEN (light grey), 4 BLOCK (orange), 5 EN TRÁNSITO (blue, blinking).

## Build in EasyBuilder Pro (V6.10, lab PC)

1. Open `TowerPanel.emtp`, *File > Save As* **`TowerPanelABCD.emtp`** (keep the original).
2. *Project > Macro*: open `TowerComm`, replace the whole text with [`tower_abcd_macro.txt`](tower_abcd_macro.txt), rename it `TowerABCD`, *Compile* (0 errors expected; warnings about uninitialised variables are harmless, *Auto. initialize variables* stays ticked). Keep *Periodical execution*, about 500 ms.
3. *Screen > New screen*: number 11, name `Torres ABCD`, same size and background as screen 10.
4. On screen 11, as in [`screen_abcd.png`](screen_abcd.png) (exact X/Y/W/H in *Properties > Profile*):
   - **24 word lamps** LW-500..523, 100 × 19 px each, six per corner stacked bottom-up (LW-500 at the bottom of A). Easiest: build LW-500 with its 6 states, then copy it 23 times and change only the address. Corner layout seen from above: D top left, C top right, A bottom left, B bottom right.
   - **4 ASCII inputs** LW-210, LW-213, LW-216, LW-219 (3 words each, set in the address dialog), *Object control by bit* LB-201.
   - **4 numerics** LW-380..383 (display only), text labels A, B, C, D and "capas".
   - **Set Bit** buttons: ENVIAR TORRES LB-111 and the four presets LB-107..110 (enabled by LB-201); DESARMAR LB-112 (enabled by LB-202, *Confirmation request*); AUTO ON LB-113, AUTO OFF LB-114; START LB-100, STOP LB-101, RESET LB-102 (enabled by LB-200, RESET with confirmation), all *Set ON*.
   - **Bit lamp** LB-203 "auto-desarmar: NO / SI"; word lamps LW-301 (state), LW-303 (phase), bit lamp LB-200 (COMM), ASCII display LW-400 (20 words), word lamp LW-357 (error text). Copy them from screen 10.
   - **Function key** *Change window* → screen 10, text "< Operación".
5. On screen 10 add a **Function key** *Change window* → screen 11, text "Torres ABCD >", and a word lamp on LW-376 (4 states A, B, C, D) next to the tower. Relabel the presets LB-107..110.
6. *Save*, *Compile* (0 errors), test with the mock (below), then *Download* to the MT8072iP.

## Test without the robot

```bash
cd electrical/hmi-weintek
python abcd_panel_emulator.py --selftest            # 34 scripted checks, own mock
python abcd_mock.py --fresh --part-time 0.5         # terminal 1 (or --host 0.0.0.0 for the real panel)
python abcd_panel_emulator.py --demo                # terminal 2
```
EBPro *Online simulation*: start `abcd_mock.py`, point device `RC180` temporarily at 127.0.0.1:2001, restore 192.168.50.3 before downloading.

## Verified / not verified
- **Verified (2026-12-20, container)**: `abcd_panel_emulator.py --selftest` 34/34 against `abcd_mock.py`: TOWERS from the four inputs, limits (tokens, blocks, length, characters, no tower), presets, SEQ compatibility, build stopping at BUILT, DISASM only at BUILT, order D → A, tray map and counters, AUTODIS, MANUAL step / STOP / AUTO, disassembly to the infeeds, power cut with the IN TRANSFER lamp and recovery without repeating or skipping a part.
- **Not verified**: the macro has not been compiled in EBPro, screen 11 is not built, the TowerABCD program has not been built in RC+ or run on the robot.
