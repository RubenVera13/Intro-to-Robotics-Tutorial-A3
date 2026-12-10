'==============================================================
' Task 0 simulation copy of Task 2 - Stacking (10 blocks + 10 tokens)
' Builds one interleaved stack of 20 parts:
'   block, token, block, token, ... (10 of each, 120 mm with 6 mm parts)
' Flow per part: infeed stack -> alignment fixture -> top of stack
' Controller software: Epson RC+ 5.4.7 (SPEL+)
' End effector: vacuum nozzle
'
' Entry points (Run Window):
'   main   full stacking cycle
'   main1  reach check: no parts, moves through the highest positions
'          of the cycle. Run it once at Power Low before the first run.
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define TOOL_NOZZLE 1
' Output bit that switches the vacuum on/off
#define VAC_OUT 8
' Seconds to wait after switching vacuum
#define VAC_SETTLE 0.8

' ---- Parts
' Tokens in the infeed stack (levels 0..N-1)
#define N_TOKENS 10
' Blocks in the infeed stack (levels 0..N-1)
#define N_BLOCKS 10
' Token thickness (mm). Measure 10 stacked tokens and divide by 10.
#define TOKEN_H 6
' Block thickness (mm). Measure 10 stacked blocks and divide by 10.
#define BLOCK_H 6

' ---- Stack
' Position of the bottom part of the stack. Default: the first tray slot.
' To use another spot: teach a new point labelled Stack_Base in Robot
' Manager and replace Tray_Token below with Stack_Base.
#define STACK_BASE Tray_Token
' Slow final approach distance above the stack top (mm)
#define STACK_APPROACH 15
' Linear speed for the final approach (mm/s)
#define STACK_SPEEDS 50
' From this layer on, the final approach uses TALL_SPEEDS (taller stack
' is less stable, and the thickness error has accumulated)
#define TALL_LAYER 10
' Linear speed for the final approach on the upper layers (mm/s)
#define TALL_SPEEDS 25
' Release this far above the computed stack top (mm). Absorbs a small
' accumulated thickness error instead of pressing on the stack.
#define RELEASE_GAP 1.5

' ---- Motion
' Approach / retract height above a target (mm)
#define CLEAR_Z 50
' Approach height above the alignment fixture (mm)
#define ALIGN_Z 20
' Normal linear speed (mm/s)
#define NORMAL_SPEEDS 500

' ---- Simulation switches (Task 0 video). THIS COPY IS FOR THE RC+ SIMULATOR.
' The lab program is in task2-stacking/Stacking; do not copy this file to the lab USB.
' Prints step captions and the cycle time in the Run window
#define SIM_VIDEO
' Calls the SimSet lines in SimAttach / SimDetach so that the part objects
' follow the nozzle. Leave commented out until the SimSet syntax has been
' confirmed in the installed RC+ (task0-simulation/layout/layout-spec.md, section 5).
' #define SIM_OBJECTS

Global String HeldObj$
Global Double StackZ       ' Current height of the stack top above STACK_BASE (mm)
Global Double TravelZ      ' Absolute Z of the travel plane between stations (mm)

Function main
	Integer tokenLevel, blockLevel, layer

	Motor On
	Power High              ' Use Power Low for the first run after re-teaching points
	Speed 70
	Accel 50, 50
	SpeedS NORMAL_SPEEDS
	AccelS 800
	Tool TOOL_NOZZLE
	Off VAC_OUT

	StackZ = 0
	tokenLevel = N_TOKENS - 1
	blockLevel = N_BLOCKS - 1
	layer = 0
	UpdateTravelZ

	Go Retract_Safe
	TmReset 0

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
		UpdateTravelZ
	Loop

	Move Here :Z(TravelZ)
	Go Retract_Safe
	Print "Task 2 complete: stack of ", layer, " parts, height ", StackZ, " mm."
#ifdef SIM_VIDEO
	Print "Task 2 cycle time: ", Tmr(0), " s"
#endif
Fend

'---------------- Travel plane ----------------
' All moves between stations (infeed, fixture, stack) run at TravelZ:
' CLEAR_Z above the highest object in the cell, which is the infeed at
' the start and the stack after about 10 layers. The robot first rises
' vertically to TravelZ, crosses, and then descends, so the Go path can
' never sweep through a tall stack. TravelZ grows with the stack.
Function UpdateTravelZ
	Double topZ

	topZ = CZ(STACK_BASE) + StackZ
	If CZ(Infeed_Token) + (N_TOKENS - 1) * TOKEN_H > topZ Then
		topZ = CZ(Infeed_Token) + (N_TOKENS - 1) * TOKEN_H
	EndIf
	If CZ(Infeed_Block) + (N_BLOCKS - 1) * BLOCK_H > topZ Then
		topZ = CZ(Infeed_Block) + (N_BLOCKS - 1) * BLOCK_H
	EndIf
	If CZ(Align_Token) > topZ Then topZ = CZ(Align_Token)
	If CZ(Align_Block) > topZ Then topZ = CZ(Align_Block)
	TravelZ = topZ + CLEAR_Z
Fend

'---------------- Stack ----------------
' Parts are released StackZ + RELEASE_GAP mm above the base, then StackZ
' grows by the part thickness. The last STACK_APPROACH mm are done at
' low speed (lower still from TALL_LAYER on), and so is the first part
' of the retract, so residual vacuum cannot lift the part.
Function PlaceTokenOnStack(layer As Integer)
	Print "Placing token on stack, layer ", layer, " at Z+", StackZ
	Move Here :Z(TravelZ)
	Go STACK_BASE :Z(TravelZ)
	Move STACK_BASE +Z(StackZ + STACK_APPROACH)
	SetApproachSpeed(layer)
	Move STACK_BASE +Z(StackZ + RELEASE_GAP)
	Off VAC_OUT
	SimDetach("stack layer " + LTrim$(Str$(layer)))
	Wait VAC_SETTLE
	Move STACK_BASE +Z(StackZ + STACK_APPROACH)
	SpeedS NORMAL_SPEEDS
	StackZ = StackZ + TOKEN_H
Fend

Function PlaceBlockOnStack(layer As Integer)
	Print "Placing block on stack, layer ", layer, " at Z+", StackZ
	' Keep the block orientation it had in the alignment fixture
	Move Here :Z(TravelZ)
	Go STACK_BASE :U(CU(Align_Block)) :Z(TravelZ)
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + STACK_APPROACH)
	SetApproachSpeed(layer)
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + RELEASE_GAP)
	Off VAC_OUT
	SimDetach("stack layer " + LTrim$(Str$(layer)))
	Wait VAC_SETTLE
	Move STACK_BASE :U(CU(Align_Block)) +Z(StackZ + STACK_APPROACH)
	SpeedS NORMAL_SPEEDS
	StackZ = StackZ + BLOCK_H
Fend

Function SetApproachSpeed(layer As Integer)
	If layer >= TALL_LAYER Then
		SpeedS TALL_SPEEDS
	Else
		SpeedS STACK_SPEEDS
	EndIf
Fend

'---------------- Infeed ----------------
' Level 0 is the taught point (bottom part); the top part of a full
' infeed is level N-1, (N-1) x thickness above it.
Function PickToken(level As Integer)
	Print "Picking token from infeed, level ", level
	Move Here :Z(TravelZ)
	Go Infeed_Token :Z(TravelZ)
	Move Infeed_Token +Z(level * TOKEN_H - 0.5)
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(PartName$("T2_Token", level + 1))
	Move Infeed_Token +X(-1) :Z(TravelZ)
Fend

Function PickBlock(level As Integer)
	Print "Picking block from infeed, level ", level
	Move Here :Z(TravelZ)
	Go Infeed_Block :Z(TravelZ)
	Move Infeed_Block +Z(level * BLOCK_H - 0.5)
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(PartName$("T2_Block", level + 1))
	Move Infeed_Block +X(-1) +Y(1) :Z(TravelZ)
Fend

'---------------- Alignment fixture ----------------
' Release the part in the fixture, push it against the fixture walls
' with the nozzle, then pick it up again at a known position.
' Entered and left at TravelZ.
Function AlignToken
	Print "Aligning token"
	Move Align_Token +Z(ALIGN_Z) CP
	Move Align_Token +Y(1) +X(-3)
	Off VAC_OUT
	SimDetach("Align_Token")
	Wait 0.2
	AccelS 5000
	Move Align_Token +X(6)
	Move Align_Token +X(5) +Z(3) CP
	Move Align_Token +Z(8) CP
	Move Align_Token +Z(-2) +X(-1)
	AccelS 800
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(HeldObj$)
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	Print "Aligning block"
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(-8) +Z(2) +Y(2)
	Off VAC_OUT
	SimDetach("Align_Block")
	AccelS 5000
	Move Align_Block :U(CU(Infeed_Block)) +Y(-5) +Z(-7)
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block)) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block))
	AccelS 800
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(HeldObj$)
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
Fend

'---------------- Reach check (main1) ----------------
' No parts on the nozzle. Visits the travel plane over every station
' and the highest approach over the finished stack, at low power.
' If any move stops with an "out of range" error, lower CLEAR_Z or move
' the stack base closer to the robot.
Function main1
	Double fullH

	Motor On
	Power Low
	Speed 10
	Accel 10, 10
	SpeedS 100
	AccelS 1000
	Tool TOOL_NOZZLE
	Off VAC_OUT

	fullH = N_TOKENS * TOKEN_H + N_BLOCKS * BLOCK_H
	StackZ = fullH
	UpdateTravelZ
	Print "Reach check: final stack ", fullH, " mm, travel plane Z ", TravelZ

	Go Retract_Safe
	Go Infeed_Token :Z(TravelZ)
	Go Infeed_Block :Z(TravelZ)
	Go Align_Token :Z(TravelZ)
	Go Align_Block :Z(TravelZ)
	Go STACK_BASE :Z(TravelZ)
	Go STACK_BASE :U(CU(Align_Block)) :Z(TravelZ)
	Move STACK_BASE :U(CU(Align_Block)) +Z(fullH - BLOCK_H + STACK_APPROACH)
	Move STACK_BASE :U(CU(Align_Block)) :Z(TravelZ)
	Go Retract_Safe
	StackZ = 0
	Print "Reach check passed."
Fend

'---------------- Simulation helpers (Task 0) ----------------
' SimAttach: the nozzle has just picked the layout object obj$.
' SimDetach: the nozzle has just released it at where$.
' With SIM_OBJECTS, put the confirmed SimSet statements at the marked lines.
Function SimAttach(obj$ As String)
	HeldObj$ = obj$
#ifdef SIM_VIDEO
	Print "    [pick]    ", obj$
#endif
#ifdef SIM_OBJECTS
	' >>> SimSet line that attaches obj$ to the hand goes here <<<
#endif
Fend

Function SimDetach(where$ As String)
#ifdef SIM_VIDEO
	Print "    [release] ", HeldObj$, " at ", where$
#endif
#ifdef SIM_OBJECTS
	' >>> SimSet line that releases HeldObj$ goes here <<<
#endif
Fend

' Object name of a part, as in task0-simulation/layout/layout-objects.csv
Function PartName$(prefix$ As String, n As Integer) As String
	PartName$ = prefix$ + LTrim$(Str$(n))
Fend
