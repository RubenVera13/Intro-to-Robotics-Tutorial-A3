'==============================================================
' Task 2 - Stacking
' Builds one alternating stack (block, token, block, token, ...)
' Flow per part: infeed stack -> alignment fixture -> top of stack
' Controller software: Epson RC+ 5.4.7 (SPEL+)
' End effector: vacuum nozzle
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
#define TOOL_NOZZLE 1      ' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define VAC_OUT 8          ' Output bit that switches the vacuum on/off
#define VAC_SETTLE 0.5     ' Seconds to wait after switching vacuum

' ---- Parts
#define N_TOKENS 3         ' Tokens in the infeed stack (levels 0..N-1)
#define N_BLOCKS 3         ' Blocks in the infeed stack (levels 0..N-1)
#define TOKEN_H 6.0        ' Token thickness (mm)
#define BLOCK_H 6.0        ' Block thickness (mm)

' ---- Stack
' Position of the bottom part of the stack. Default: the first tray slot.
' To use another spot: teach a new point labelled Stack_Base in Robot
' Manager and replace Tray_Token below with Stack_Base.
#define STACK_BASE Tray_Token
#define STACK_APPROACH 15  ' Slow final approach distance above the stack top (mm)
#define STACK_SPEEDS 50    ' Linear speed for the final approach (mm/s)

' ---- Motion
#define CLEAR_Z 50         ' Approach / retract height above a target (mm)
#define ALIGN_Z 20         ' Approach height above the alignment fixture (mm)

Global Double StackZ       ' Current height of the stack top above STACK_BASE (mm)

Function main
	Integer tokenLevel, blockLevel, layer

	Motor On
	Power High              ' Use Power Low for the first run after re-teaching points
	Speed 30
	Accel 30, 30
	SpeedS 500
	AccelS 5000
	Tool TOOL_NOZZLE
	Off VAC_OUT

	StackZ = 0
	tokenLevel = N_TOKENS - 1
	blockLevel = N_BLOCKS - 1
	layer = 0

	Go Retract_Safe

	' Alternate block / token while parts remain; a block goes first
	' because its flat square face gives the most stable base.
	Do While tokenLevel >= 0 Or blockLevel >= 0
		If (layer Mod 2 = 0 And blockLevel >= 0) Or tokenLevel < 0 Then
			PickBlock(blockLevel)
			AlignBlock
			PlaceBlockOnStack(layer)
			blockLevel = blockLevel - 1
		Else
			PickToken(tokenLevel)
			AlignToken
			PlaceTokenOnStack(layer)
			tokenLevel = tokenLevel - 1
		EndIf
		layer = layer + 1
	Loop

	Go Retract_Safe
	Print "Task 2 complete: stack of ", layer, " parts, height ", StackZ, " mm."
Fend

'---------------- Stack ----------------
' Parts are released StackZ mm above the base, then StackZ grows by the
' part thickness. The last STACK_APPROACH mm are done at low speed.
Function PlaceTokenOnStack(layer As Integer)
	Print "Placing token on stack, layer ", layer, " at Z+", StackZ
	Go STACK_BASE +Z(StackZ + CLEAR_Z) CP
	Move STACK_BASE +Z(StackZ + STACK_APPROACH) CP
	SpeedS STACK_SPEEDS
	Move STACK_BASE +Z(StackZ)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move STACK_BASE +Z(StackZ + STACK_APPROACH)
	SpeedS 500
	Move STACK_BASE +Z(StackZ + CLEAR_Z) CP
	StackZ = StackZ + TOKEN_H
Fend

Function PlaceBlockOnStack(layer As Integer)
	Print "Placing block on stack, layer ", layer, " at Z+", StackZ
	' Keep the block orientation it had in the alignment fixture
	Go STACK_BASE :U(CU(Align_Block)) +Z(StackZ + CLEAR_Z) CP
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + STACK_APPROACH) CP
	SpeedS STACK_SPEEDS
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + STACK_APPROACH)
	SpeedS 500
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + CLEAR_Z) CP
	StackZ = StackZ + BLOCK_H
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
Function AlignToken
	Print "Aligning token"
	Go Align_Token +Z(ALIGN_Z) CP
	Move Align_Token
	Off VAC_OUT
	Move Align_Token +X(5)
	Move Align_Token +X(5) +Z(5) CP
	Go Align_Token +Z(5) CP
	Move Align_Token
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	Print "Aligning block"
	Go Align_Block +Z(ALIGN_Z) CP
	Move Align_Block
	Off VAC_OUT
	Move Align_Block +Y(-5)
	Move Align_Block +X(5) +Y(-6) CP
	Move Align_Block +X(5) +Y(-6) +Z(5) CP
	Go Align_Block +Z(5) CP
	Move Align_Block
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Block +Z(ALIGN_Z) CP
Fend

