# HMI protocol (controller port #201)

- Transport: TCP. The **controller is the server** (`OpenNet #201 As Server` in task `HmiServer`), the PC connects as client.
- Encoding: ASCII, one command per line, terminated by CR LF. Every command gets exactly one reply line.
- Commands are case-insensitive. Empty lines are ignored.
- The controller accepts one client at a time and re-opens the port after a disconnect.

## Commands

| Command | Effect in the controller | Reply |
|---------|-------------------------|-------|
| `START` | `MemOn MEM_REQ_START` | `OK START` |
| `STOP` | `MemOn MEM_REQ_STOP` (cycle stop) | `OK STOP` |
| `RESET` | `MemOn MEM_REQ_RESET`, only in `IDLE` or `FAULT` | `OK RESET` or `ERR BUSY` |
| `AUTO` / `MANUAL` | Sets `MEM_MODE_AUTO`, unless the key selector is used | `OK AUTO` / `OK MANUAL` or `ERR MODE_LOCKED_BY_SELECTOR` |
| `SEQ <order>` | New feeder loading order `gSeq$`, bottom first, exactly 6 characters `B`/`T`/`-`; only in `IDLE` | `OK SEQ <order>` or `ERR BUSY` / `ERR SEQ_LENGTH` / `ERR SEQ_CHAR` |
| `STATUS` | none | status line, see below |
| anything else | none | `ERR UNKNOWN_COMMAND` |

## Status line

```
STATUS STATE=RUN MODE=AUTO STOPREQ=0 FAULT=0 LEVEL=3 TOKENS=1 BLOCKS=2 EMPTY=0 TRAYT=X-- TRAYB=XX- ERR=0 VAC=1 AIR=NA SEQ=BTTBTB
```

| Key | Values | Source in `Main.prg` |
|-----|--------|----------------------|
| `STATE` | `IDLE`, `RUN`, `STEP`, `FAULT` | `gState` |
| `MODE` | `AUTO`, `MANUAL` | `MEM_MODE_AUTO` |
| `STOPREQ` | 0 / 1 | `MEM_REQ_STOP` |
| `FAULT` | 0 / 1 | `MEM_FAULT` |
| `LEVEL` | feeder level being processed, −1 when idle | `gLevel` |
| `TOKENS`, `BLOCKS`, `EMPTY` | counters of the current / last cycle | `NToken`, `NBlock`, `NMissing` |
| `TRAYT`, `TRAYB` | 3 characters, pocket 0 first: `X` occupied, `-` vacant | `MEM_TOKEN`, `MEM_BLOCK` bits |
| `ERR` | last error number (0, 8001–8004, or a controller error) | `gLastErr` (preserved) |
| `VAC` | vacuum sensor input | `Sw(VAC_IN)` |
| `AIR` | 1 / 0, or `NA` when no air switch is configured | `Sw(AIR_OK_IN)` |
| `SEQ` | loading order in use, bottom first | `gSeq$` (starts as `PART_SEQ`) |

Error numbers: 8001 part lost, 8002 tray column full, 8003 compressed air lost, 8004 vacuum sensor ON with vacuum off.

## Manual test without the HMI

Any TCP terminal works (PuTTY in *Raw* mode, or `ncat`): connect to the controller address and port 2001, type `STATUS` and Enter.
