'==============================================================
' Task 1 - Pick and place
' Flow per part: infeed stack -> alignment fixture -> tray slot
' Controller software: Epson RC+ 5.4.7 (SPEL+)
' End effector: vacuum nozzle
' Based on the course PickPlaceDEMO project (see /reference)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
#define TOOL_NOZZLE 1    ' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define VAC_OUT 8          ' Output bit that switches the vacuum on/off
#define VAC_SETTLE 0.8     ' Seconds to wait after switching vacuum

' ---- Parts
#define N_TOKENS 3         ' Tokens in the infeed stack (levels 0..N-1)
#define N_BLOCKS 3         ' Blocks in the infeed stack (levels 0..N-1)
#define TOKEN_H 6        ' Token thickness (mm)
#define BLOCK_H 6        ' Block thickness (mm)

' ---- Motion
#define CLEAR_Z 50         ' Approach / retract height above a target (mm)
#define ALIGN_Z 20         ' Approach height above the alignment fixture (mm)
' Tray slots: slot n = Tray_Token / Tray_Block + n * (PITCH_X, PITCH_Y).
' Slot 0 is the taught point. At the exam: re-teach Tray_Token and
' Tray_Block on slot 0 of each row, then set the pitch (sign = direction).
' Token slot spacing in X (mm per slot)
#define TOKEN_PITCH_X -30.0
' Token slot spacing in Y (mm per slot)
#define TOKEN_PITCH_Y 0.0
' Block slot spacing in X (mm per slot)
#define BLOCK_PITCH_X 30.0
' Block slot spacing in Y (mm per slot)
#define BLOCK_PITCH_Y 0.0
Function main
	Integer level

	Motor On
	Power High ' Use Power Low for the first run after re-teaching points
	Speed 100
	Accel 100, 100
	SpeedS 2000
	AccelS 15000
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
	Move Infeed_Token +Z(level * TOKEN_H - 1)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Token +X(-1) +Z(CLEAR_Z + level * TOKEN_H) CP
Fend

Function PickBlock(level As Integer)
	Print "Picking block from infeed, level ", level
	Go Infeed_Block +Z(CLEAR_Z + level * BLOCK_H) CP
	Move Infeed_Block +Z(level * BLOCK_H - 1)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Block +X(-1) +Y(1) +Z(CLEAR_Z + level * BLOCK_H) CP
Fend

'---------------- Alignment fixture ----------------
' Release the part in the fixture, push it against the fixture walls
' with the nozzle, then pick it up again at a known position.
Function AlignToken
	Print "Aligning token"
	Move Align_Token +Z(ALIGN_Z) CP
	Move Align_Token +Y(1) +X(-4)
	Off VAC_OUT
	Wait 0.2
	AccelS 5000
	Move Align_Token +X(7)
	Move Align_Token +X(5) +Z(3) CP
	Move Align_Token +Z(8) CP
	Move Align_Token +Z(-2) +X(-1)
	AccelS 15000
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	Print "Aligning block"
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(-4) +Z(2)
	Off VAC_OUT
	Move Align_Block :U(CU(Infeed_Block)) +Y(-5) +Z(-7)
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block)) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block))
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
Fend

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