# Tower HMI protocol (controller port #201)

Same transport as the sorting HMI ([`../hmi/PROTOCOL.md`](../hmi/PROTOCOL.md)): TCP, the **controller is the server** (`OpenNet #201 As Server` in task `HmiServer` of [`task3-tower-build-disassembly/Tower/Main.prg`](../../task3-tower-build-disassembly/Tower/Main.prg)), ASCII, one command per line terminated by CR LF, exactly one reply line per command, case-insensitive.

## Commands

| Command | Effect in the controller | Reply |
|---------|-------------------------|-------|
| `START` | `MemOn MEM_REQ_START`: starts / continues the job (MANUAL: next part) | `OK START` |
| `STOP` | `MemOn MEM_REQ_STOP`: stop after the current part, job status kept | `OK STOP` |
| `RESET` | `MemOn MEM_REQ_RESET`, only in `IDLE`, `FAULT` or `RECOVER`. Idle = **new job** (cell cleared, infeeds full, tray empty; counters kept). Fault / recover = acknowledge | `OK RESET` or `ERR BUSY` |
| `AUTO` / `MANUAL` | Sets `MEM_MODE_AUTO` (same as the blue / white button); 1 or 2 beeps | `OK AUTO` / `OK MANUAL` |
| `SEQ <recipe>` | New tower recipe, bottom part first, 1–6 characters `B`/`T`. Only in `IDLE` with `PHASE=EMPTY`. Stored in preserved memory | `OK SEQ <recipe>` or `ERR BUSY` / `ERR SEQ_LENGTH` / `ERR SEQ_CHAR` / `ERR SEQ_TOKENS` / `ERR SEQ_BLOCKS` |
| `CLEARCOUNT` | Cycle and part counters to 0, only in `IDLE` | `OK CLEARCOUNT` or `ERR BUSY` |
| `STATUS` | none | status line, see below |
| `PANEL` | none | the same status as one fixed-width line of digits for the Weintek touch panel, see [`../hmi-weintek/PANEL_PROTOCOL.md`](../hmi-weintek/PANEL_PROTOCOL.md) |
| anything else | none | `ERR UNKNOWN_COMMAND` |

`ERR SEQ_TOKENS` / `ERR SEQ_BLOCKS`: the recipe needs more parts of that type than are left in the infeed or than there are free pockets in its tray column (3 each).

## Status line

```
STATUS STATE=RUN MODE=AUTO PHASE=BUILD LAYERS=3 SEQ=BTBTBT TOKLEFT=2 BLKLEFT=1 TRAYT=--- TRAYB=--- CYCLES=0 PARTS=3 STOPREQ=0 FAULT=0 BUSY=1 ERR=0 AIR=NA
```

| Key | Values | Source in `Main.prg` |
|-----|--------|----------------------|
| `STATE` | `IDLE`, `RUN`, `STEP`, `FAULT`, `RECOVER` | `gState` |
| `MODE` | `AUTO`, `MANUAL` | `MEM_MODE_AUTO` |
| `PHASE` | `EMPTY`, `BUILD`, `BUILT`, `DISASM`, `DONE` | `gJobPhase` (preserved) |
| `LAYERS` | parts on the tower now | `gLayers` (preserved) |
| `SEQ` | recipe, bottom first | `gSeqCode()` / `gSeqLen` (preserved) |
| `TOKLEFT`, `BLKLEFT` | parts left in each infeed | `gTokLeft`, `gBlkLeft` (preserved) |
| `TRAYT`, `TRAYB` | 3 characters, pocket 0 first: `X` occupied, `-` vacant | `MEM_TOKEN`, `MEM_BLOCK` bits / `gTraySave()` (preserved) |
| `CYCLES`, `PARTS` | completed build + disassembly cycles, parts moved | `gCycles`, `gPartsMoved` (preserved, survive RESET) |
| `STOPREQ` | 0 / 1 | `MEM_REQ_STOP` |
| `FAULT` | 0 / 1 | `MEM_FAULT` |
| `BUSY` | 1 while a part is between pick and commit | `gStepBusy` (preserved) |
| `ERR` | last error number | `gLastErr` (preserved) |
| `AIR` | 1 / 0, or `NA` without an air switch | `Sw(AIR_OK_IN)` |

Error numbers: 8002 tray column full, 8003 compressed air lost, 8005 infeed empty, 8006 recipe not valid, 8008 preserved status not consistent.
