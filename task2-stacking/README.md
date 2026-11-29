# Task 2: Stacking

Project: [`Stacking/`](Stacking/) (open `Stacking.sprj` in RC+ 5).

## Flow
Builds a single stack at `STACK_BASE` by alternating parts: **block, token, block, token, …** until both infeed stacks are empty. A block goes first because its flat square face gives the most stable base.

Each part is picked from the infeed and aligned exactly as in Task 1, then:
1. moves to `CLEAR_Z` above the current stack top,
2. moves down to `STACK_APPROACH` (15 mm) above it,
3. completes the last 15 mm at low linear speed (`STACK_SPEEDS` = 50 mm/s),
4. releases the vacuum and retracts.

The stack top `StackZ` starts at 0 and increases by the thickness of each placed part. Blocks keep the U angle they had in the alignment fixture.

## Settings to check in the lab
- `STACK_BASE`: defaults to `Tray_Token`. Teach a dedicated point `Stack_Base` if the stack should go elsewhere.
- `TOKEN_H`, `BLOCK_H`: measured part thickness. Errors here accumulate with every layer.

## Test results
_(fill in after lab session 1)_
