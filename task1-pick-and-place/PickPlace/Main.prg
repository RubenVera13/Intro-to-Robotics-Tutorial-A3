'==============================================================
' Task 1 - Pick and place
' Flow per part: infeed stack -> alignment fixture -> tray slot
' Controller software: Epson RC+ 5.4.7 (SPEL+)
' End effector: vacuum nozzle
' Based on the course PickPlaceDEMO project (see /reference)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define TOOL_NOZZLE 1
' Output bit that switches the vacuum on/off
#define VAC_OUT 8
' Seconds to wait after switching vacuum
#define VAC_SETTLE 0.5

' ---- Parts
' Tokens in the infeed stack (levels 0..N-1)
#define N_TOKENS 3
' Blocks in the infeed stack (levels 0..N-1)
#define N_BLOCKS 3
' Token thickness (mm)
#define TOKEN_H 6.0
' Block thickness (mm)
#define BLOCK_H 6.0

' ---- Motion
' Approach / retract height above a target (mm)
#define CLEAR_Z 50
' Approach height above the alignment fixture (mm)
#define ALIGN_Z 20
' Tray slots: consecutive parts are placed along the X axis.
' Slot n = Tray_Token / Tray_Block + n * (PITCH_X, PITCH_Y). Slot 0 is the taught point.
' The sign sets the direction (+X or -X). The two rows have their own pitch so that
' the token row and the block row do not run into each other: with the demo points
' the block row starts only 33 mm from the token row in +X.
' Token slot spacing in X (mm per slot)
#define TOKEN_PITCH_X -30.0
' Token slot drift in Y (mm per slot), normally 0
#define TOKEN_PITCH_Y 0.0
' Block slot spacing in X (mm per slot)
#define BLOCK_PITCH_X 30.0
' Block slot drift in Y (mm per slot), normally 0
#define BLOCK_PITCH_Y 0.0

Function main
	Integer level

	Motor On
	Power High              ' Use Power Low for the first run after re-teaching points
	Speed 30
	Accel 30, 30
	SpeedS 500
	AccelS 5000
	Tool TOOL_NOZZLE
	Off VAC_OUT

	Go Retract_Safe

	' Tokens: take the top of the infeed stack first
	For level = N_TOKENS - 1 To 0 Step -1
		PickToken(level)
		AlignToken
		PlaceToken(level)
	Next level

	' Blocks
	For level = N_BLOCKS - 1 To 0 Step -1
		PickBlock(level)
		AlignBlock
		PlaceBlock(level)
	Next level

	Go Retract_Safe
	Print "Task 1 complete: ", N_TOKENS, " tokens and ", N_BLOCKS, " blocks placed."
Fend

'---------------- Infeed ----------------
Function PickToken(level As Integer)
	Print "Picking token from infeed, level ", level
	Go Infeed_Token +Z(CLEAR_Z + level * TOKEN_H) CP
	Move Infeed_Token +Z(level * TOKEN_H)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Token +X(-1) +Z(CLEAR_Z + level * TOKEN_H) CP
Fend

Function PickBlock(level As Integer)
	Print "Picking block from infeed, level ", level
	Go Infeed_Block +Z(CLEAR_Z + level * BLOCK_H) CP
	Move Infeed_Block +Z(level * BLOCK_H)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Block +X(-1) +Y(1) +Z(CLEAR_Z + level * BLOCK_H) CP
Fend

'---------------- Alignment fixture ----------------
' Release the part in the fixture, push it against the fixture walls
' with the nozzle, then pick it up again at a known position.
' The transfer from the infeed is a linear Move, not a Go: Go interpolates the
' joints, and with a 6-axis arm the wrist (J6) can turn up to a full revolution on
' the way even though Infeed_Block and Align_Block have the same U. Move keeps the
' tool orientation constant, so the part arrives without rotating.
Function AlignToken
	Print "Aligning token"
	Move Align_Token +Z(ALIGN_Z) CP
	Move Align_Token
	Off VAC_OUT
	Move Align_Token +X(5)
	Move Align_Token +X(5) +Z(5) CP
	Move Align_Token +Z(5) CP
	Move Align_Token
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	Print "Aligning block"
	Move Align_Block +Z(ALIGN_Z) CP
	Move Align_Block
	Off VAC_OUT
	Move Align_Block +Y(-5)
	Move Align_Block +X(5) +Y(-6) CP
	Move Align_Block +X(5) +Y(-6) +Z(5) CP
	Move Align_Block +Z(5) CP
	Move Align_Block
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Block +Z(ALIGN_Z) CP
Fend

'---------------- Tray ----------------
Function PlaceToken(slot As Integer)
	Print "Placing token in tray slot ", slot
	Go Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend

Function PlaceBlock(slot As Integer)
	Print "Placing block in tray slot ", slot
	Go Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend
