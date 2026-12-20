# TowerABCD HMI protocol, v2 (controller port #201)

Server: task `HmiServer` in [`task3-tower-build-disassembly/TowerABCD/Main.prg`](../../task3-tower-build-disassembly/TowerABCD/Main.prg).

Transport (text-protocol version; the final version uses Modbus TCP, see [`README_ABCD.md`](README_ABCD.md)):
- TCP; the controller is the server on port #201 (TCP 2001).
- ASCII, one command per line ending in CR LF, exactly one reply line per command.
- Commands are case-insensitive; one client at a time.

**v2 (2026-12-20)** changes:
- Towers have 1–5 layers.
- All towers together may use up to 10 tokens + 10 blocks (the full infeeds).
- The disassembly goes back to the infeeds by default.
- The `PANEL` line is 65 characters long (it was 67).

On the panel the towers are called **TW1–TW4**: TW1 = corner A (front left), TW2 = B (front right), TW3 = C (back right), TW4 = D (back left), counter-clockwise seen from above. The controller and this protocol still use A–D.

## Commands

| Command | Effect | Reply |
|---------|--------|-------|
| `START`, `STOP`, `RESET`, `AUTO`, `MANUAL`, `CLEARCOUNT` | As in the Tower project. `START` at `PHASE=BUILT` starts the disassembly. | `OK <cmd>` / `ERR BUSY` |
| `TOWERS a,b,c,d` | Sets the recipes of A (TW1), B, C, D. See the rules below the table. | `OK TOWERS TBTBT/BTBTB/-/T`, or `ERR BUSY` / `ERR TOWERS_FORMAT` (not 4 fields) / `ERR SEQ_LENGTH` / `ERR SEQ_CHAR` / `ERR SEQ_TOKENS` / `ERR SEQ_BLOCKS` |
| `SEQ <recipe>` | Same as `TOWERS <recipe>,-,-,-` (one tower at TW1; used by screen 10). | `OK SEQ BTB/-/-/-` or the errors above |
| `DISASM` | Takes the built towers apart (same as `START`). Accepted only in `IDLE` with `PHASE=BUILT`. | `OK DISASM` / `ERR NOT_BUILT` |
| `AUTODIS 1` / `AUTODIS 0` | Automatic disassembly after the build, on / off (preserved, default off). When on, in AUTO the towers are shown for `SHOW_TIME` = 3 s and taken apart in the same run. | `OK AUTODIS 1` / `OK AUTODIS 0` |
| `STATUS` | none | text status, below |
| `PANEL` | none | fixed-width status for the panel, below |

Rules for `TOWERS`:
- Each recipe is listed bottom part first, using `B` and `T`, 0–5 parts. `-` or an empty field means no tower.
- All towers together: 1–20 parts, at most the tokens and blocks left in the infeeds (10 + 10 at the start of a job).
- With `DISASM_TO_INFEED` off (disassembly into the tray), the limit is also 3 tokens + 3 blocks, one per tray pocket.
- Accepted only in `IDLE` with `PHASE=EMPTY`. The recipes are preserved.

Job sequence:
1. `EMPTY` → `BUILD`: TW1 first, each tower bottom up.
2. `BUILT`: the run ends here unless `AUTODIS 1`.
3. `DISASM`: TW4 first, each tower top down.
4. Back to `EMPTY` (default, `#define DISASM_TO_INFEED`): the parts are back in the infeeds and a new job can start at once. With `DISASM_TO_INFEED` off the job ends in `DONE` with the parts in the tray, and RESET starts a new job.

## STATUS

```
STATUS STATE=IDLE MODE=AUTO PHASE=BUILT LAYERS=13 SEQ=TBTBT/BTBTB/TBT/- CLAYERS=5530 TOKLEFT=3 BLKLEFT=4 TRAYT=--- TRAYB=--- CYCLES=0 PARTS=13 STOPREQ=0 FAULT=0 BUSY=0 STEP=C2 AUTODIS=0 ERR=0 AIR=NA
```

Keys added compared with the Tower project:
- `SEQ`: the four recipes, `A/B/C/D`.
- `CLAYERS`: the parts placed at A, B, C, D.
- `STEP`: the corner and layer of the last (or current) transfer.
- `AUTODIS`.

## PANEL: 65 characters

A `P` followed by 64 digits, then CR LF (LF at position 66). Example: towers `TBTBT/BTBTB/TBT/-` built, idle, AUTO:

```
P0121313121212121212100000005530030400000000000000130002200000201
```

| Position | Width | Field | Values |
|---------:|------:|-------|--------|
| 0 | 1 | marker | `P` |
| 1 | 1 | state | 0 IDLE, 1 RUN, 2 STEP, 3 FAULT, 4 RECOVER |
| 2 | 1 | mode | 1 AUTO, 0 MANUAL |
| 3 | 1 | job phase | 0 EMPTY, 1 BUILD, 2 BUILT, 3 DISASM, 4 DONE |
| 4–5 | 2 | parts placed on all towers | 00–20 |
| 6–7 | 2 | parts in all recipes | 00–20 |
| 8–27 | 20×1 | recipe codes: corner c, layer l at 8 + 5c + l (A 8–12, B 13–17, C 18–22, D 23–27) | 0 none, 1 token, 2 block |
| 28–31 | 4×1 | parts placed at A, B, C, D | 0–5 |
| 32–33 | 2 | tokens left in the infeed | 00–10 |
| 34–35 | 2 | blocks left in the infeed | 00–10 |
| 36–38 | 3×1 | token tray pockets 0..2 | 1 occupied |
| 39–41 | 3×1 | block tray pockets 0..2 | 1 occupied |
| 42–46 | 5 | completed cycles | |
| 47–51 | 5 | parts moved | |
| 52 | 1 | stop requested | 0 / 1 |
| 53 | 1 | fault bit | 0 / 1 |
| 54 | 1 | part in transfer (busy) | 0 / 1 |
| 55 | 1 | corner of the transfer | 0 A, 1 B, 2 C, 3 D |
| 56 | 1 | layer of the transfer | 0–4 |
| 57–61 | 5 | last error number | e.g. 08002 |
| 62 | 1 | air pressure switch | 1 OK, 0 lost, 2 no switch |
| 63 | 1 | auto-disassemble | 0 / 1 |
| 64 | 1 | disassembly destination | 0 tray, 1 infeeds |

The macro [`tower_abcd_macro.txt`](tower_abcd_macro.txt) accepts a reply only when all of these hold:
- the LF is at position 66;
- position 0 is `P` and position 65 is CR;
- positions 1–64 are digits.

Any other line is rejected and COMM stays red. That includes the 67-character v1 line and the 42-character Tower line. So the panel project and the controller program must be the same version.
