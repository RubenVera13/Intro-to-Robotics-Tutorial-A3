# `PANEL` command: fixed-width status for the Weintek panel

`PANEL` is an extra command of the tower HMI server (port #201, task `HmiServer` in [`task3-tower-build-disassembly/Tower/Main.prg`](../../task3-tower-build-disassembly/Tower/Main.prg), function `HmiPanel`). It returns the same information as `STATUS` ([`../hmi-tower/PROTOCOL.md`](../hmi-tower/PROTOCOL.md)), but as **one line of exactly 42 characters**: a `P` followed by 41 digits, then CR LF. A Weintek macro can decode it by character position without any text parsing. All other commands (`START`, `STOP`, `RESET`, `AUTO`, `MANUAL`, `SEQ`, `CLEARCOUNT`, `STATUS`) are unchanged.

```
P01406212211000011111100001000120000000002
```

| Position | Width | Field | Values |
|---------:|------:|-------|--------|
| 0 | 1 | marker | `P` |
| 1 | 1 | state | 0 IDLE, 1 RUN, 2 STEP, 3 FAULT, 4 RECOVER |
| 2 | 1 | mode | 1 AUTO, 0 MANUAL |
| 3 | 1 | job phase | 0 EMPTY, 1 BUILD, 2 BUILT, 3 DISASM, 4 DONE |
| 4 | 1 | layers on the tower | 0–6 |
| 5 | 1 | recipe length | 0–6 |
| 6–11 | 6×1 | recipe, bottom first | 0 none, 1 token, 2 block |
| 12–13 | 2 | tokens left in the infeed | 00–99 |
| 14–15 | 2 | blocks left in the infeed | 00–99 |
| 16–18 | 3×1 | token tray pockets 0..2 | 1 occupied, 0 vacant |
| 19–21 | 3×1 | block tray pockets 0..2 | 1 occupied, 0 vacant |
| 22–26 | 5 | completed cycles | 00000–99999 |
| 27–31 | 5 | parts moved | 00000–99999 |
| 32 | 1 | stop requested | 0 / 1 |
| 33 | 1 | fault bit | 0 / 1 |
| 34 | 1 | part in transfer (busy) | 0 / 1 |
| 35 | 1 | layer of the part in transfer | 0–5 (valid when busy = 1) |
| 36–40 | 5 | last error number | e.g. 08002 |
| 41 | 1 | air pressure switch | 1 OK, 0 lost, 2 no switch fitted |

Values are clamped to the field width. The macro accepts a reply only when the LF is at position 43, position 0 is `P`, position 42 is CR and positions 1–41 are digits; anything else counts as a failed poll.

`tower_protocol.py` (`build_panel`, `parse_panel`) builds and decodes the same line; `tower_mock.py` answers `PANEL` too.
