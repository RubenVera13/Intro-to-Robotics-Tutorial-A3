# TowerABCD HMI protocol (controller port #201)

Server: task `HmiServer` in [`task3c-tower-disassembly/TowerABCD/Main.prg`](../../task3c-tower-disassembly/TowerABCD/Main.prg). Transport as in [`../hmi-tower/PROTOCOL.md`](../hmi-tower/PROTOCOL.md): TCP, the controller is the server on port #201 (TCP 2001), ASCII, one command per line ending in CR LF, exactly one reply line per command, case-insensitive, one client at a time.

## Commands

| Command | Effect | Reply |
|---------|--------|-------|
| `START`, `STOP`, `RESET`, `AUTO`, `MANUAL`, `CLEARCOUNT` | as in the Tower project. `START` at `PHASE=BUILT` starts the disassembly | `OK <cmd>` / `ERR BUSY` |
| `TOWERS a,b,c,d` | Recipes of corners A, B, C, D, each bottom part first, `B`/`T`, 0–6 parts, `-` or empty = no tower. All towers together 1–6 parts, at most 3 tokens and 3 blocks (infeed stock and tray pockets). Only in `IDLE` with `PHASE=EMPTY`. Preserved | `OK TOWERS BT/TB/-/B` or `ERR BUSY` / `ERR TOWERS_FORMAT` (not 4 fields) / `ERR SEQ_LENGTH` / `ERR SEQ_CHAR` / `ERR SEQ_TOKENS` / `ERR SEQ_BLOCKS` |
| `SEQ <recipe>` | Same as `TOWERS <recipe>,-,-,-` (one tower at A; screen 1 and the old PC HMI) | `OK SEQ BTB/-/-/-` or the errors above |
| `DISASM` | Takes the built towers apart (= `START`, accepted only in `IDLE` with `PHASE=BUILT`) | `OK DISASM` / `ERR NOT_BUILT` |
| `AUTODIS 1` / `AUTODIS 0` | Automatic disassembly after the build on / off (preserved, default off). On: in AUTO the towers are shown `SHOW_TIME` = 3 s and taken apart in the same run | `OK AUTODIS 1` / `OK AUTODIS 0` |
| `STATUS` | none | text status, below |
| `PANEL` | none | fixed-width status for the panel, below |

Job: `EMPTY` → `BUILD` (corner A first, each tower bottom up) → `BUILT` (the run ends here unless `AUTODIS 1`) → `DISASM` (corner D first, each tower top down) → `DONE` (parts in the tray; RESET for a new job) or, with `#define DISASM_TO_INFEED`, straight back to `EMPTY` (parts back in the infeeds, a new job can start at once).

## STATUS

```
STATUS STATE=IDLE MODE=AUTO PHASE=BUILT LAYERS=5 SEQ=BT/T/-/BB CLAYERS=2102 TOKLEFT=1 BLKLEFT=0 TRAYT=--- TRAYB=--- CYCLES=0 PARTS=5 STOPREQ=0 FAULT=0 BUSY=0 STEP=D1 AUTODIS=0 ERR=0 AIR=NA
```
New keys compared with the Tower project: `SEQ` holds the four recipes `A/B/C/D`, `CLAYERS` the parts placed at A, B, C, D, `STEP` the corner and layer of the last (or current) transfer, `AUTODIS`.

## PANEL: 67 characters

A `P` followed by 66 digits, then CR LF (LF at position 68). Example (towers `BT/T/-/BB` built, idle):

```
P012552100001000000000002200002102010000000000000000050003100000200
```

| Position | Width | Field | Values |
|---------:|------:|-------|--------|
| 0 | 1 | marker | `P` |
| 1 | 1 | state | 0 IDLE, 1 RUN, 2 STEP, 3 FAULT, 4 RECOVER |
| 2 | 1 | mode | 1 AUTO, 0 MANUAL |
| 3 | 1 | job phase | 0 EMPTY, 1 BUILD, 2 BUILT, 3 DISASM, 4 DONE |
| 4 | 1 | parts placed on all towers | 0–6 |
| 5 | 1 | parts in all recipes | 0–6 |
| 6–29 | 24×1 | recipe codes, corner c layer l at 6 + 6c + l (A 6–11, B 12–17, C 18–23, D 24–29) | 0 none, 1 token, 2 block |
| 30–33 | 4×1 | parts placed at A, B, C, D | 0–6 |
| 34–35 | 2 | tokens left in the infeed | 00–99 |
| 36–37 | 2 | blocks left in the infeed | 00–99 |
| 38–40 | 3×1 | token tray pockets 0..2 | 1 occupied |
| 41–43 | 3×1 | block tray pockets 0..2 | 1 occupied |
| 44–48 | 5 | completed cycles | |
| 49–53 | 5 | parts moved | |
| 54 | 1 | stop requested | 0 / 1 |
| 55 | 1 | fault bit | 0 / 1 |
| 56 | 1 | part in transfer (busy) | 0 / 1 |
| 57 | 1 | corner of the transfer | 0 A, 1 B, 2 C, 3 D |
| 58 | 1 | layer of the transfer | 0–5 |
| 59–63 | 5 | last error number | e.g. 08002 |
| 64 | 1 | air pressure switch | 1 OK, 0 lost, 2 no switch |
| 65 | 1 | auto-disassemble | 0 / 1 |
| 66 | 1 | disassembly destination | 0 tray, 1 infeeds |

The macro [`tower_abcd_macro.txt`](tower_abcd_macro.txt) accepts a reply only when the LF is at position 68, position 0 is `P`, position 67 is CR and positions 1–66 are digits. The old 42-character line of the Tower project is rejected (COMM stays red), so the ABCD panel project only works with the TowerABCD program and vice versa.
