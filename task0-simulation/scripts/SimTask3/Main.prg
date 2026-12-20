'==============================================================
' Task 3 (variant C, ABCD) - Towers at the four corners of a perimeter
' Extension of the Tower project (../Tower/, unchanged). A square
' perimeter with four corners A, B, C, D is defined around the taught
' point Stack_Base. The operator chooses on the HMI (Weintek panel,
' screen "Towers ABCD", command TOWERS) which tower to build at each
' corner, for example:
'     TOWERS BT,TB,-,B   = A: block+token, B: token+block, C: none, D: block
' (each recipe bottom part first, "-" or empty = no tower). The robot:
'   1. BUILD: builds the towers corner by corner (A, B, C, D), each part
'      from the top of its infeed stack (final Task 2 motion),
'   2. stops when all towers are built (or, with AUTO-DISASSEMBLE on,
'      shows them SHOW_TIME seconds and continues),
'   3. DISASSEMBLE (button on the HMI, or START): takes the towers apart
'      in reverse order (D, C, B, A, each from the top down) and puts each
'      part back on top of its infeed stack (DISASM_TO_INFEED, default
'      since v2: 20 parts do not fit the 3 + 3 tray pockets) or, with
'      DISASM_TO_INFEED off, in the tray (at most 3 T + 3 B in total).
' v2 (2026-12-20): towers of 1 to 5 layers, all towers together up to
' 10 tokens + 10 blocks (the full infeeds). On the HMI the towers are
' named TW1..TW4 (TW1 = corner A, TW2 = B, TW3 = C, TW4 = D); the panel
' composes each recipe from a pattern (ALT-T, ALT-B, ALL-T, ALL-B or a
' typed CUSTOM recipe) and a height, and sends the usual TOWERS line.
' Status memory ("use memory to save status", W13 brief): every
' committed step is written to Global Preserve variables (phase, layers
' of every corner, parts left in each infeed, tray pockets, recipes,
' step in progress with its corner and layer, counters, last error).
' After a STOP, fault, E-stop or power cut the program knows the exact
' corner and layer, tells the operator which single part to put back,
' and finishes the job without repeating or skipping a part.
' Operator interface: same I/O box, buzzer and HMI layer as the Tower
' project (electrical/README.md, electrical/hmi-weintek/).
' The cell has NO vacuum sensor: open-loop gripper, VAC_SETTLE 0.8 s.
' Controller software: Epson RC+ 5.4.7 (SPEL+)
'
' Entry points (Run Window):
'   main   operator program (job state machine)
'   main1  reach check: no parts, Power Low, visits the four corners,
'          the top of the highest tower and every station.
'   main2  new job from the Run window (same as RESET while idle)
'   main3  clear EVERYTHING: job, recipes, counters (first use only)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define TOOL_NOZZLE 1
' Output bit that switches the vacuum on/off
#define VAC_OUT 8
' Seconds to wait after switching vacuum (lab value, Tasks 1 and 2)
#define VAC_SETTLE 0.8

' ---- Parts and infeeds (final Task 1 / Task 2 values)
' Parts loaded in each infeed stack at the start of a job (levels 0..N-1)
#define N_TOKENS 10
#define N_BLOCKS 10
' Part thickness (mm)
#define TOKEN_H 6
#define BLOCK_H 6
' Infeed pick depth below the nominal level (final Task 2: -0.5 mm)
#define INFEED_PICK_DZ 0.5   ' was -0.5 (lab 2026-12-20: pressed too hard)

' ---- Perimeter ABCD around Stack_Base
' Stack_Base (P9, taught in Local 4 on 2026-12-19) is the CENTRE of the
' perimeter. Each corner is Stack_Base + (DX, DY), in the coordinate
' system of Stack_Base (Local 4), at the Z of Stack_Base (flat surface).
' Default: square of 60 mm side, corners 42.4 mm from the centre,
' A -> B -> C -> D counter-clockwise seen from above:
'        D ------- C
'        |    +    |      + = Stack_Base
'        A ------- B
' Parts: block 24 x 20 mm (diagonal 31 mm), token D20 mm. With 60 mm
' between corners there are about 29 mm free between two towers.
' Increase the side if the nozzle holder touches a neighbouring tower;
' check every corner with main1 after a change (reach: farthest lab
' point so far 556.9 mm from the robot axis).
#define CORNER_A_DX -30.0
#define CORNER_A_DY -30.0
#define CORNER_B_DX 30.0
#define CORNER_B_DY -30.0
#define CORNER_C_DX 30.0
#define CORNER_C_DY 30.0
#define CORNER_D_DX -30.0
#define CORNER_D_DY 30.0
#define N_CORNERS 4

' ---- Towers (final Task 2 values)
' Slow final approach distance above the tower top (mm)
#define STACK_APPROACH 15
' Linear speed of the final approach and of the tower pick (mm/s)
#define STACK_SPEEDS 50
' Release this far above the computed tower top (mm, Task 2: 1.5)
#define RELEASE_GAP 3.0   ' was 1.5 (lab 2026-12-20: pressed too hard)
' Pick depth below the computed top of a tower part (mm, Task 1: -1)
#define TOWER_PICK_DZ 0.0   ' was -1.0 (lab 2026-12-20: pressed too hard)
' Maximum layers of one tower, and of all towers together. All parts
' come from the infeeds (10 T + 10 B) and go back to the infeeds, so
' 4 towers x 5 layers = 20 parts is the limit. The token / block limit
' (10 each) is checked separately. Storage keeps a stride of 6 per corner.
#define MAX_LAYERS 5
#define MAX_PARTS 20
' Default towers (A, B, C, D), bottom part first, "-" = no tower.
' The HMI changes them with TOWERS while no tower is built; the last
' choice is preserved.
#define DEF_A "TBTBT"
#define DEF_B "BTBTB"
#define DEF_C "TBTBT"
#define DEF_D "BTBTB"
' Seconds the finished towers are shown in AUTO before an automatic
' disassembly (only with AUTO-DISASSEMBLE on, HMI command AUTODIS 1)
#define SHOW_TIME 3.0
' Align the part in its fixture before stacking it. Off = final Task 2
' (stacked straight from the infeed, 20 parts without a drop).
' #define ALIGN_ON_BUILD
' Align the part in its fixture before placing it in the tray. On =
' final Task 1 chain (fixture -> tray), so the part fits the pocket.
#define ALIGN_ON_DISASSEMBLY
' Uncomment to put the disassembled parts back on top of their infeed
' stacks instead of the tray (no tray, no fixture). The cell is then
' back at its start state after the disassembly, and a new job can be
' started at once without refilling the infeeds or emptying the tray.
' Default since v2: 20 parts do not fit the tray (3 + 3 pockets).
#define DISASM_TO_INFEED

' ---- Tray (final Task 1 values)
#define TRAY_SLOTS 3
' Slot n = Tray_Token / Tray_Block + n * pitch. Slot 0 is the taught point.
#define TOKEN_PITCH_X -30.0
#define TOKEN_PITCH_Y 0.0
#define BLOCK_PITCH_X 30.0
#define BLOCK_PITCH_Y 0.0
' Block U rotation in the tray relative to Tray_Block (deg, Task 1)
#define BLOCK_PLACE_DU -50

' ---- Motion
' Clearance of the travel plane above the highest object (mm)
#define CLEAR_Z 50
' Approach height above the fixture and the tray (mm)
#define ALIGN_Z 20
' Linear acceleration during the token alignment push (Task 1)
#define PUSH_ACCELS 5000

' ---- Speeds per mode
' AUTO = final Task 2 values (20 parts on the robot without a drop)
#define AUTO_SPEED 70
#define AUTO_ACCEL 50
#define AUTO_SPEEDS 500
#define AUTO_ACCELS 800
' MANUAL = step mode, always at Power Low (Task 2 main1)
#define MANUAL_SPEED 10
#define MANUAL_SPEEDS 100
#define MANUAL_ACCELS 1000

' ---- Operator I/O box of the lab (I/O map and wiring: electrical/README.md)
' Without the I/O box and without the HMI, main runs the job once
' (build + disassembly) and ends.
' IMPORTANT: Setup > Controller > Configuration > Control Device must be
' "PC" for this program.
' #define USE_IO_BOX   ' SIMULATOR: no I/O box on a virtual controller
' Input bits (course wiring, VERIFY in the I/O Monitor)
#define BTN_START 0
#define BTN_STOP 4
#define BTN_AUTO 5
#define BTN_MANUAL 6
#define BTN_RESET 7
' Input level of STOP while it is pressed (1 = normally open button)
#define STOP_PRESSED 1
' Buzzer of the I/O box (yellow wire). PLACEHOLDER output bit.
' #define USE_BUZZER   ' OFF 2026-12-20: OUT 9 drives a cylinder on this cell (Ruben)
#define BUZZER_OUT 9
' Optional pressure switch on the compressed-air supply (1 = air OK)
' #define USE_AIR_SWITCH
#define AIR_OK_IN 16
' Optional external stack light. PLACEHOLDERS: output bits
' #define USE_LAMPS
#define LAMP_GREEN 10
#define LAMP_YELLOW 11
#define LAMP_RED 12

' ---- HMI over TCP/IP: Weintek touch panel (electrical/hmi-weintek/,
' project TowerPanelABCD) or PC. One client at a time.
' Port #201: Host = panel address, Port = 2001, Terminator = CRLF.
' Lab 2026-12-19: Weintek panel at 192.168.50.2, controller 192.168.50.3.
' #define USE_HMI   ' SIMULATOR: no panel
' ---- Modbus TCP link (2026-12-20, replaces the text protocol + panel macro):
' the panel runs the EBPro MODBUS Server (TCP 502, unit 1, 4x n+1 = LW-n,
' 0x n+1 = LB-n) and task HmiModbus is the client on port #201. Port #201
' is set at run time by SetNet (Host 192.168.50.2, Port 502). Comment the
' next line to go back to HmiServer (panel as client on TCP 2001).
' #define USE_MODBUS_HMI   ' SIMULATOR: no panel

' ---- Simulation switches (Task 0 video). THIS COPY IS FOR THE RC+ SIMULATOR.
' The lab program is in task3-tower-build-disassembly/TowerABCD; do not copy
' this file to the lab USB. Without the I/O box and the panel, main builds the
' default towers DEF_A..DEF_D (5 parts each, 10 tokens + 10 blocks) and then
' takes them apart again, in one run.
' Prints the cycle time in the Run window
#define SIM_VIDEO
' Starts every run with a new job (clears the preserved status), so the
' recording can be repeated
#define SIM_FRESH_START
' Defines Local 4 on the virtual controller. On the lab RC180, Local 4 was
' set up in the lab and Stack_Base, Infeed_Token, Infeed_Block and Tray_Token
' are taught in it. These values were derived from the infeed points taught
' in both frames (2026-12-19 in Local 0, 2026-12-20 in Local 4): rotation
' 89.29 deg, origin (491.72, -91.90, 72.27) mm. Approximate; good enough for
' the layout and the video, not for the robot.
#define SIM_LOCAL4
#define MB_HOST "192.168.50.2"
#define MB_PORT 502

' ---- Derived switches (do not change)
#ifdef USE_IO_BOX
#define SUPERVISOR
#endif
#ifdef USE_HMI
#ifndef SUPERVISOR
#define SUPERVISOR
#endif
#endif

' ---- Part types (do not change)
#define PART_TOKEN 1
#define PART_BLOCK 2

' ---- Job phases (gJobPhase, preserved)
#define PH_EMPTY 0
#define PH_BUILD 1
#define PH_BUILT 2
#define PH_DISASM 3
#define PH_DONE 4

' ---- Cell states (gState)
#define ST_IDLE 0
#define ST_RUN 1
#define ST_STEP 2
#define ST_FAULT 3
#define ST_RECOVER 4

' ---- Memory bits (I/O Monitor > Memory)
' Tray pockets (1 = occupied): tokens 0..2, blocks 8..10
#define MEM_TOKEN 0
#define MEM_BLOCK 8
' Requests latched by the I/O box task and the HMI task, consumed by main
#define MEM_REQ_START 16
#define MEM_REQ_STOP 17
#define MEM_REQ_RESET 18
#define MEM_MODE_AUTO 19
#define MEM_FAULT 20
#define MEM_RUNNING 21
' Tower layers (1 = part placed): corner c, layer l = bit 24 + 6 * c + l
' (A = 24..29, B = 30..35, C = 36..41, D = 42..47)
#define MEM_TOWER 24

' ---- User error numbers (texts also in electrical/hmi-tower/)
' 8002 tray column full, 8003 compressed air lost, 8005 infeed empty,
' 8006 recipe not valid, 8008 status memory not consistent
' Marker written once the preserved status has been initialised.
' Different from the Tower project (4242): the preserved variables are
' laid out differently, so the first start initialises them again.
#define INIT_MARK 4545

' ---- Status kept by the controller across power-off
' (bClearGlobalPreserves=False in TowerABCD.sprj)
Global Preserve Integer gInit
Global Preserve Integer gJobPhase, gLayers, gTokLeft, gBlkLeft
' Total recipe length (all corners)
Global Preserve Integer gSeqLen
' Recipes: part code of corner c, layer l = gCSeq(6 * c + l)
Global Preserve Integer gCSeq(23)
' Recipe length and layers placed per corner
Global Preserve Integer gCLen(3), gCLay(3)
Global Preserve Integer gTraySave(5)
Global Preserve Integer gStepBusy, gStepPhase, gStepCorner, gStepLayer
Global Preserve Integer gAutoDis
Global Preserve Integer gLastErr
' Counters as Long (Integer is 16-bit in SPEL+)
Global Preserve Long gCycles, gPartsMoved

' ---- Run-time variables
Global Integer gState
Global Integer gBeeps
Global String gSeq$
Global String gPanel$
Global String gReply$
Global Integer gMbTx(299), gMbRx(299), gMbBit(31)

Global Long gMbReg(129)
Global Integer gMbId, gMbBeat, gMbStage, gMbErrCnt, gMbFirst
Global String gFld$(3)
Global Double TravelZ

Function main
	OnErr GoTo Fault

#ifdef SIM_LOCAL4
	Local 4, XY(491.72, -91.90, 72.27, 89.29)
#endif
	Motor On
	Tool TOOL_NOZZLE
	Off VAC_OUT
	MemOff MEM_REQ_START
	MemOff MEM_REQ_STOP
	MemOff MEM_REQ_RESET
	MemOff MEM_FAULT
	MemOff MEM_RUNNING
	MemOn MEM_MODE_AUTO
	ApplyModeSpeed
	gBeeps = 0
	gState = ST_IDLE

#ifdef SIM_FRESH_START
	FactoryInit
	TmReset 0
#endif
	If gInit <> INIT_MARK Then FactoryInit
	BuildSeqText
	RestoreMemoryBits
	UpdateTravelZ

#ifdef SUPERVISOR
	Xqt IoTask
#endif
#ifdef USE_HMI
#ifdef USE_MODBUS_HMI
	Xqt HmiModbus
#else
	Xqt HmiServer
#endif
#endif

	PrintJob
	If gStepBusy = 1 Then
		' Power cut, E-stop or abort in the middle of a part transfer
		gState = ST_RECOVER
		MemOn MEM_FAULT
		Print "WARNING: the previous run was interrupted during a part transfer."
		PrintRestoreHint
#ifdef SUPERVISOR
		Print "Then press RESET to confirm."
		MemOff MEM_REQ_RESET
		Wait MemSw(MEM_REQ_RESET) = 1
		MemOff MEM_REQ_RESET
#else
		Print "Confirmed by starting main. Continue only if the cell is restored."
#endif
		gStepBusy = 0
		MemOff MEM_FAULT
		gState = ST_IDLE
		Print "Recovery confirmed. The job continues from the saved status."
	EndIf

	' Leave the current position vertically (the robot may stand next to
	' a tower after a power cut), then go to the safe position
	RiseToTravel
	Go Retract_Safe

CycleLoop:
	Do
#ifdef SUPERVISOR
		WaitForStart
#endif
		RunJob
#ifndef SUPERVISOR
		If gJobPhase = PH_BUILT Then RunJob
#ifdef SIM_VIDEO
		Print "Task 3 cycle time (build + disassembly): ", Tmr(0), " s"
#endif
		Exit Do
#endif
	Loop
	Exit Function

' ---- Fault handler: any error in main or in a function it calls
Fault:
	gLastErr = Err
	Off VAC_OUT
	gState = ST_FAULT
	MemOn MEM_FAULT
	MemOff MEM_RUNNING
	Print "FAULT ", gLastErr, ": ", ErrMsg$(gLastErr)
	If gStepBusy = 1 Then PrintRestoreHint
#ifdef SUPERVISOR
	Print "Clear the cause, then press RESET. The job status is kept."
	MemOff MEM_REQ_RESET
	Wait MemSw(MEM_REQ_RESET) = 1
	MemOff MEM_REQ_RESET
	MemOff MEM_FAULT
	gStepBusy = 0
	gState = ST_IDLE
	Print "Fault acknowledged. START continues the job."
	EResume CycleLoop
#else
	Error gLastErr
#endif
Fend

'---------------- Job state machine ----------------
' Runs parts until the job is done, the towers are built (without
' AUTO-DISASSEMBLE), STOP is requested, or (MANUAL) the operator ends it.
' Every step is committed to preserved memory.
Function RunJob
	Boolean isFirst, jobDone
	Integer chk

	MemOff MEM_REQ_STOP
	MemOff MEM_REQ_START
	Motor On
	Tool TOOL_NOZZLE
	Off VAC_OUT
	ApplyModeSpeed

	If gJobPhase = PH_DONE Then
		Print "Job finished. Empty the tray, refill the infeeds, then RESET (or main2)."
		gBeeps = 2
		Exit Function
	EndIf

	SelfCheck

	If gJobPhase = PH_EMPTY Then
		chk = CheckTowers
		If chk <> 0 Then
			Print "ERROR: towers ", gSeq$, " not valid"
			PrintSeqErr(chk)
			Error 8006
		EndIf
		gJobPhase = PH_BUILD
		Print "Job start: building towers A/B/C/D = ", gSeq$, " (bottom first)"
	EndIf

	UpdateTravelZ
	RiseToTravel
	gState = ST_RUN
	MemOn MEM_RUNNING
	isFirst = True
	jobDone = False

	Do
		If gJobPhase = PH_DONE Or gJobPhase = PH_EMPTY Then
			jobDone = True
			Exit Do
		EndIf
		If gJobPhase = PH_BUILT Then
			If Not isFirst Then
				' The towers were completed in this run
				If gAutoDis = 0 Then
					Print "Towers complete. DISASSEMBLE (HMI) or START = take them apart, RESET = new job."
					gBeeps = 1
					Exit Do
				EndIf
				If MemSw(MEM_MODE_AUTO) = 1 Then Wait SHOW_TIME
			EndIf
			gJobPhase = PH_DISASM
			Print "Disassembly: corner D to A, top part first"
		EndIf
		If Not StepPermit(isFirst) Then Exit Do
		isFirst = False
		CheckAir
		If gJobPhase = PH_BUILD Then
			BuildStep
		Else
			DisassembleStep
		EndIf
	Loop
	RiseToTravel
	Go Retract_Safe
	MemOff MEM_RUNNING
	gState = ST_IDLE
	If jobDone Then
		Print "===== Task 3 towers ABCD report ====="
		Print "Towers A/B/C/D      : ", gSeq$
		Print "Completed cycles    : ", gCycles
		Print "Parts moved (total) : ", gPartsMoved
		PrintTray
		Print "====================================="
		gBeeps = 1
	Else
		PrintJob
	EndIf
Fend

' One part from its infeed onto the first corner that is not complete.
Function BuildStep
	Integer c, layer, kind

	c = BuildCorner
	If c < 0 Then
		gJobPhase = PH_BUILT
		Exit Function
	EndIf
	layer = gCLay(c)
	kind = gCSeq(6 * c + layer)
	If kind = PART_BLOCK And gBlkLeft <= 0 Then
		Print "ERROR: block infeed empty"
		Error 8005
	EndIf
	If kind <> PART_BLOCK And gTokLeft <= 0 Then
		Print "ERROR: token infeed empty"
		Error 8005
	EndIf
	' From here until the commit a part is in transfer
	gStepPhase = PH_BUILD
	gStepCorner = c
	gStepLayer = layer
	gStepBusy = 1

	If kind = PART_BLOCK Then
		Print "Build corner ", CornerName$(c), " layer ", layer, ": BLOCK from infeed level ", gBlkLeft - 1
		PickBlock(gBlkLeft - 1)
#ifdef ALIGN_ON_BUILD
		AlignBlock
#endif
		PlaceOnTower(c, layer, PART_BLOCK)
		gBlkLeft = gBlkLeft - 1
	Else
		Print "Build corner ", CornerName$(c), " layer ", layer, ": TOKEN from infeed level ", gTokLeft - 1
		PickToken(gTokLeft - 1)
#ifdef ALIGN_ON_BUILD
		AlignToken
#endif
		PlaceOnTower(c, layer, PART_TOKEN)
		gTokLeft = gTokLeft - 1
	EndIf

	' Commit
	gCLay(c) = layer + 1
	gLayers = gLayers + 1
	MemOn MEM_TOWER + 6 * c + layer
	gPartsMoved = gPartsMoved + 1
	gStepBusy = 0
	If BuildCorner < 0 Then
		gJobPhase = PH_BUILT
		Print "All towers complete: ", gLayers, " parts, A/B/C/D = ", gSeq$
	EndIf
Fend

' Top part of the last tower (D first) into the tray or its infeed.
Function DisassembleStep
	Integer c, layer, kind, slot

	c = DisasmCorner
	If c < 0 Then
		FinishJob
		Exit Function
	EndIf
	layer = gCLay(c) - 1
	kind = gCSeq(6 * c + layer)
	slot = 0
#ifndef DISASM_TO_INFEED
	If kind = PART_BLOCK Then
		slot = FreeSlot(MEM_BLOCK, "block")
	Else
		slot = FreeSlot(MEM_TOKEN, "token")
	EndIf
#endif
	' From here until the commit a part is in transfer
	gStepPhase = PH_DISASM
	gStepCorner = c
	gStepLayer = layer
	gStepBusy = 1

	If kind = PART_BLOCK Then
		PickFromTower(c, layer, PART_BLOCK)
#ifdef DISASM_TO_INFEED
		Print "Remove corner ", CornerName$(c), " layer ", layer, ": BLOCK to infeed level ", gBlkLeft
		ReturnBlock(gBlkLeft)
		gBlkLeft = gBlkLeft + 1
#else
		Print "Remove corner ", CornerName$(c), " layer ", layer, ": BLOCK to tray slot ", slot
#ifdef ALIGN_ON_DISASSEMBLY
		AlignBlock
#endif
		PlaceBlock(slot)
		SetSlot(MEM_BLOCK, slot, 1)
#endif
	Else
		PickFromTower(c, layer, PART_TOKEN)
#ifdef DISASM_TO_INFEED
		Print "Remove corner ", CornerName$(c), " layer ", layer, ": TOKEN to infeed level ", gTokLeft
		ReturnToken(gTokLeft)
		gTokLeft = gTokLeft + 1
#else
		Print "Remove corner ", CornerName$(c), " layer ", layer, ": TOKEN to tray slot ", slot
#ifdef ALIGN_ON_DISASSEMBLY
		AlignToken
#endif
		PlaceToken(slot)
		SetSlot(MEM_TOKEN, slot, 1)
#endif
	EndIf

	' Commit
	gCLay(c) = layer
	gLayers = gLayers - 1
	MemOff MEM_TOWER + 6 * c + layer
	gPartsMoved = gPartsMoved + 1
	gStepBusy = 0
	If gLayers <= 0 Then FinishJob
Fend

' All towers taken apart: one more cycle.
Function FinishJob
	gLayers = 0
	gCycles = gCycles + 1
#ifdef DISASM_TO_INFEED
	' The parts are back in the infeeds and the tray is untouched: the
	' cell is at its start state, a new job can start at once.
	gJobPhase = PH_EMPTY
	Print "All towers taken apart, parts back in the infeeds. Ready for a new job."
#else
	gJobPhase = PH_DONE
#endif
Fend

'---------------- Corners ----------------
' First corner (A..D) whose tower is not complete, -1 = all complete.
Function BuildCorner As Integer
	Integer c
	For c = 0 To N_CORNERS - 1
		If gCLay(c) < gCLen(c) Then
			BuildCorner = c
			Exit Function
		EndIf
	Next c
	BuildCorner = -1
Fend

' Last corner (D..A) that still has parts, -1 = no tower left.
Function DisasmCorner As Integer
	Integer c
	For c = N_CORNERS - 1 To 0 Step -1
		If gCLay(c) > 0 Then
			DisasmCorner = c
			Exit Function
		EndIf
	Next c
	DisasmCorner = -1
Fend

Function CornerDX(c As Integer) As Double
	If c = 0 Then
		CornerDX = CORNER_A_DX
	ElseIf c = 1 Then
		CornerDX = CORNER_B_DX
	ElseIf c = 2 Then
		CornerDX = CORNER_C_DX
	Else
		CornerDX = CORNER_D_DX
	EndIf
Fend

Function CornerDY(c As Integer) As Double
	If c = 0 Then
		CornerDY = CORNER_A_DY
	ElseIf c = 1 Then
		CornerDY = CORNER_B_DY
	ElseIf c = 2 Then
		CornerDY = CORNER_C_DY
	Else
		CornerDY = CORNER_D_DY
	EndIf
Fend

Function CornerName$(c As Integer) As String
	CornerName$ = Mid$("ABCD", c + 1, 1)
Fend

'---------------- Status memory ----------------
' First use of the controller with this program: empty job, default
' towers, counters at zero, AUTO-DISASSEMBLE off.
Function FactoryInit
	Print "First start: initialising the preserved status"
	gCycles = 0
	gPartsMoved = 0
	gAutoDis = 0
	gFld$(0) = DEF_A
	gFld$(1) = DEF_B
	gFld$(2) = DEF_C
	gFld$(3) = DEF_D
	SetTowers
	ResetJob
	gInit = INIT_MARK
Fend

' New job: the operator has removed any tower, emptied the tray and
' refilled both infeeds. Recipes and counters are kept.
Function ResetJob
	Integer i
	gJobPhase = PH_EMPTY
	gLayers = 0
	For i = 0 To N_CORNERS - 1
		gCLay(i) = 0
	Next i
	gTokLeft = N_TOKENS
	gBlkLeft = N_BLOCKS
	gStepBusy = 0
	gStepCorner = 0
	gStepLayer = 0
	gLastErr = 0
	For i = 0 To 6 * N_CORNERS - 1
		MemOff MEM_TOWER + i
	Next i
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, 0)
		SetSlot(MEM_BLOCK, i, 0)
	Next i
	Print "New job: no towers, infeeds full (", N_TOKENS, " T / ", N_BLOCKS, " B), tray empty"
Fend

' Cleans one recipe field: upper case, no spaces, "-" = no tower.
Function CleanField(i As Integer)
	String f$
	f$ = UCase$(LTrim$(RTrim$(gFld$(i))))
	If f$ = "-" Then f$ = ""
	gFld$(i) = f$
Fend

' Splits "a,b,c,d" into gFld$(0..3). Returns the number of fields.
Function SplitTowers(s$ As String) As Integer
	' 2026-12-20 lab: no InStr here. On RC+ 5.4 InStr does not return 0
	' when the comma is missing (-1), so the old loop never ended
	' (error 2371 in Left$, then 2243 overflow of n). Plain character scan.
	Integer i, n, L
	String ch$
	For i = 0 To N_CORNERS - 1
		gFld$(i) = ""
	Next i
	n = 0
	L = Len(s$)
	If L > 0 Then
		For i = 1 To L
			ch$ = Mid$(s$, i, 1)
			If ch$ = "," Then
				n = n + 1
			ElseIf n < N_CORNERS Then
				gFld$(n) = gFld$(n) + ch$
			EndIf
		Next i
	EndIf
	n = n + 1
	For i = 0 To N_CORNERS - 1
		CleanField(i)
	Next i
	SplitTowers = n
Fend

' Checks the recipes in gFld$(0..3) against the cell.
' 0 = valid, 1 length, 2 character, 3 tokens, 4 blocks.
Function CheckFields As Integer
	Integer c, i, nT, nB, nAll
	String ch$
	nT = 0
	nB = 0
	nAll = 0
	For c = 0 To N_CORNERS - 1
		If Len(gFld$(c)) > MAX_LAYERS Then
			CheckFields = 1
			Exit Function
		EndIf
		If Len(gFld$(c)) > 0 Then
			For i = 1 To Len(gFld$(c))
				ch$ = Mid$(gFld$(c), i, 1)
				If ch$ = "B" Then
					nB = nB + 1
				ElseIf ch$ = "T" Then
					nT = nT + 1
				Else
					CheckFields = 2
					Exit Function
				EndIf
			Next i
		EndIf
		nAll = nAll + Len(gFld$(c))
	Next c
	If nAll < 1 Or nAll > MAX_PARTS Then
		CheckFields = 1
		Exit Function
	EndIf
	If nT > gTokLeft Then
		CheckFields = 3
		Exit Function
	EndIf
	If nB > gBlkLeft Then
		CheckFields = 4
		Exit Function
	EndIf
#ifndef DISASM_TO_INFEED
	' Disassembly into the tray: every part needs a free pocket
	If nT > FreeCount(MEM_TOKEN) Then
		CheckFields = 3
		Exit Function
	EndIf
	If nB > FreeCount(MEM_BLOCK) Then
		CheckFields = 4
		Exit Function
	EndIf
#endif
	CheckFields = 0
Fend

' Checks the preserved recipes (before a job starts).
Function CheckTowers As Integer
	Integer c
	For c = 0 To N_CORNERS - 1
		gFld$(c) = CornerText$(c)
	Next c
	CheckTowers = CheckFields
Fend

' Stores the recipes in gFld$(0..3) (already checked) in preserved memory.
Function SetTowers
	Integer c, i
	String ch$
	gSeqLen = 0
	For i = 0 To 6 * N_CORNERS - 1
		gCSeq(i) = 0
	Next i
	For c = 0 To N_CORNERS - 1
		gCLen(c) = Len(gFld$(c))
		If gCLen(c) > MAX_LAYERS Then gCLen(c) = MAX_LAYERS
		If gCLen(c) > 0 Then
			For i = 1 To gCLen(c)
				ch$ = Mid$(gFld$(c), i, 1)
				If ch$ = "B" Then
					gCSeq(6 * c + i - 1) = PART_BLOCK
				Else
					gCSeq(6 * c + i - 1) = PART_TOKEN
				EndIf
			Next i
		EndIf
		gSeqLen = gSeqLen + gCLen(c)
	Next c
	BuildSeqText
Fend

' Recipe of one corner as text ("" = no tower).
Function CornerText$(c As Integer) As String
	Integer i
	String t$
	t$ = ""
	If gCLen(c) > 0 Then
		For i = 0 To gCLen(c) - 1
			If gCSeq(6 * c + i) = PART_BLOCK Then
				t$ = t$ + "B"
			Else
				t$ = t$ + "T"
			EndIf
		Next i
	EndIf
	CornerText$ = t$
Fend

' Rebuilds gSeq$ (display text "BT/TB/-/B") from the preserved codes.
Function BuildSeqText
	Integer c
	String t$
	gSeq$ = ""
	For c = 0 To N_CORNERS - 1
		t$ = CornerText$(c)
		If t$ = "" Then t$ = "-"
		If c > 0 Then gSeq$ = gSeq$ + "/"
		gSeq$ = gSeq$ + t$
	Next c
Fend

Function PrintSeqErr(code As Integer)
	If code = 1 Then
		Print "Each tower 0 to ", MAX_LAYERS, " parts, all towers together 1 to ", MAX_PARTS
	ElseIf code = 2 Then
		Print "Recipes may contain only B and T"
	ElseIf code = 3 Then
		Print "The towers need more tokens than the infeed or the tray allow"
	ElseIf code = 4 Then
		Print "The towers need more blocks than the infeed or the tray allow"
	ElseIf code = 5 Then
		Print "Format: TOWERS a,b,c,d (four recipes, - = no tower)"
	EndIf
Fend

' Rebuilds the memory bits (I/O Monitor, HMI) from preserved memory.
Function RestoreMemoryBits
	Integer c, i
	For c = 0 To N_CORNERS - 1
		For i = 0 To MAX_LAYERS - 1
			If i < gCLay(c) Then
				MemOn MEM_TOWER + 6 * c + i
			Else
				MemOff MEM_TOWER + 6 * c + i
			EndIf
		Next i
	Next c
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, gTraySave(i))
		SetSlot(MEM_BLOCK, i, gTraySave(TRAY_SLOTS + i))
	Next i
Fend

' Tells the operator which single part to put back after an
' interruption. The interrupted step was not committed, so restoring
' that part returns the cell to the saved status exactly.
Function PrintRestoreHint
	String k$, n$
	n$ = CornerName$(gStepCorner)
	If gCSeq(6 * gStepCorner + gStepLayer) = PART_BLOCK Then k$ = "BLOCK" Else k$ = "TOKEN"
	If gStepPhase = PH_BUILD Then
		Print "Interrupted: building corner ", n$, " layer ", gStepLayer, " (", k$, ")."
		Print "Put that ", k$, " back on top of its infeed stack, wherever it is now"
		Print "(on the nozzle, fallen, or already on the tower). Tower ", n$, " must have ", gStepLayer, " parts."
	Else
		Print "Interrupted: removing corner ", n$, " layer ", gStepLayer, " (", k$, ")."
		Print "Put that ", k$, " back on top of tower ", n$, ", wherever it is now"
#ifdef DISASM_TO_INFEED
		Print "(on the nozzle, fallen, or already on the infeed). Tower ", n$, " must have ", gStepLayer + 1, " parts."
#else
		Print "(on the nozzle, fallen, in the fixture or in the tray). Tower ", n$, " must have ", gStepLayer + 1, " parts."
#endif
	EndIf
Fend

Function PrintJob
	String p$
	If gJobPhase = PH_EMPTY Then
		p$ = "EMPTY"
	ElseIf gJobPhase = PH_BUILD Then
		p$ = "BUILD"
	ElseIf gJobPhase = PH_BUILT Then
		p$ = "BUILT"
	ElseIf gJobPhase = PH_DISASM Then
		p$ = "DISASSEMBLE"
	Else
		p$ = "DONE"
	EndIf
	Print "Job: phase ", p$, ", towers A/B/C/D ", gSeq$, ", ", gLayers, "/", gSeqLen, " parts placed"
	Print "     layers A ", gCLay(0), "/", gCLen(0), "  B ", gCLay(1), "/", gCLen(1), "  C ", gCLay(2), "/", gCLen(2), "  D ", gCLay(3), "/", gCLen(3)
	Print "     infeed left ", gTokLeft, " T / ", gBlkLeft, " B, cycles ", gCycles, ", parts moved ", gPartsMoved, ", auto-disassemble ", gAutoDis
	PrintTray
Fend

Function PrintTray
	Integer i
	String t$, b$
	t$ = ""
	b$ = ""
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(MEM_TOKEN + i) = 1 Then t$ = t$ + "[X]" Else t$ = t$ + "[ ]"
		If MemSw(MEM_BLOCK + i) = 1 Then b$ = b$ + "[X]" Else b$ = b$ + "[ ]"
	Next i
	Print "     tray  Token: ", t$, "   Block: ", b$
Fend

' Self-diagnosis before each run: the preserved status must describe a
' possible cell, otherwise the job stops with error 8008 (RESET = new job).
Function SelfCheck
	Integer c, i, nT, nB, bad, sumLen, sumLay
	bad = 0
	sumLen = 0
	sumLay = 0
	For c = 0 To N_CORNERS - 1
		If gCLen(c) < 0 Or gCLen(c) > MAX_LAYERS Then bad = 1
		If gCLay(c) < 0 Or gCLay(c) > gCLen(c) Then bad = 1
		sumLen = sumLen + gCLen(c)
		sumLay = sumLay + gCLay(c)
	Next c
	If sumLen < 1 Or sumLen > MAX_PARTS Or sumLen <> gSeqLen Then bad = 1
	If sumLay <> gLayers Then bad = 1
	If gTokLeft < 0 Or gTokLeft > N_TOKENS Then bad = 1
	If gBlkLeft < 0 Or gBlkLeft > N_BLOCKS Then bad = 1
	If gJobPhase < PH_EMPTY Or gJobPhase > PH_DONE Then bad = 1
	If bad = 0 And gJobPhase <> PH_EMPTY Then
		' Parts taken from the infeeds = parts on the towers + parts in the tray
		nT = 0
		nB = 0
		For c = 0 To N_CORNERS - 1
			If gCLay(c) > 0 Then
				For i = 0 To gCLay(c) - 1
					If gCSeq(6 * c + i) = PART_BLOCK Then nB = nB + 1 Else nT = nT + 1
				Next i
			EndIf
		Next c
		If N_TOKENS - gTokLeft <> nT + TRAY_SLOTS - FreeCount(MEM_TOKEN) Then bad = 1
		If N_BLOCKS - gBlkLeft <> nB + TRAY_SLOTS - FreeCount(MEM_BLOCK) Then bad = 1
	EndIf
	If bad = 1 Then
		Print "ERROR: preserved status not consistent. Clear the cell and RESET (new job)."
		Error 8008
	EndIf
	CheckAir
Fend

' Compressed-air supply check (pneumatic loss), before every part.
Function CheckAir
#ifdef USE_AIR_SWITCH
	If Sw(AIR_OK_IN) = 0 Then
		Print "ERROR: compressed air lost"
		Off VAC_OUT
		Error 8003
	EndIf
#endif
Fend

'---------------- Tray status ----------------
Function FreeCount(memBase As Integer) As Integer
	Integer i, n
	n = 0
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(memBase + i) = 0 Then n = n + 1
	Next i
	FreeCount = n
Fend

' First vacant pocket of a tray column. Stops before picking if the
' column is full, so the part stays on the tower.
Function FreeSlot(memBase As Integer, kind$ As String) As Integer
	Integer i
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(memBase + i) = 0 Then
			FreeSlot = i
			Exit Function
		EndIf
	Next i
	Print "ERROR: ", kind$, " tray column full"
	Off VAC_OUT
	RiseToTravel
	Go Retract_Safe
	Error 8002
Fend

' One tray pocket: memory bit and preserved copy.
Function SetSlot(memBase As Integer, slot As Integer, occupied As Integer)
	If occupied = 1 Then
		MemOn memBase + slot
	Else
		MemOff memBase + slot
	EndIf
	If memBase = MEM_TOKEN Then
		gTraySave(slot) = occupied
	Else
		gTraySave(TRAY_SLOTS + slot) = occupied
	EndIf
Fend

'---------------- Operator control ----------------
Function WaitForStart
	gState = ST_IDLE
	MemOff MEM_RUNNING
	Do
		If gJobPhase = PH_DONE Then
			Print "DONE. Empty the tray, refill the infeeds, then RESET for a new job."
		ElseIf gJobPhase = PH_EMPTY Then
			Print "READY. Towers A/B/C/D ", gSeq$, ". START = build, RESET = new job"
		ElseIf gJobPhase = PH_BUILT Then
			Print "TOWERS BUILT. DISASSEMBLE or START = take them apart, RESET = new job (remove the towers first)"
		Else
			Print "PAUSED in the job. START = continue, RESET = abandon job (clear the cell first)"
		EndIf
		Wait MemSw(MEM_REQ_START) = 1 Or MemSw(MEM_REQ_RESET) = 1
		If MemSw(MEM_REQ_RESET) = 1 Then
			MemOff MEM_REQ_RESET
			ResetJob
			PrintJob
		Else
			MemOff MEM_REQ_START
			Exit Do
		EndIf
	Loop
Fend

' Called before every part. False = end the run (STOP). In MANUAL the
' next part waits for START; the START that began the run counts as
' the first step.
Function StepPermit(isFirst As Boolean) As Boolean
	ApplyModeSpeed
	If MemSw(MEM_REQ_STOP) = 1 Then
		Print "STOP: run ended, job status kept"
		StepPermit = False
		Exit Function
	EndIf
	If MemSw(MEM_MODE_AUTO) = 0 And Not isFirst Then
		gState = ST_STEP
		Print "MANUAL: START = next part (", gLayers, " parts on the towers), STOP = end"
		Wait MemSw(MEM_REQ_START) = 1 Or MemSw(MEM_REQ_STOP) = 1
		If MemSw(MEM_REQ_STOP) = 1 Then
			Print "STOP: run ended, job status kept"
			StepPermit = False
			Exit Function
		EndIf
		MemOff MEM_REQ_START
		gState = ST_RUN
	EndIf
	StepPermit = True
Fend

Function ApplyModeSpeed
	If MemSw(MEM_MODE_AUTO) = 0 Then
		Power Low
		Speed MANUAL_SPEED
		Accel MANUAL_SPEED, MANUAL_SPEED
		SpeedS MANUAL_SPEEDS
		AccelS MANUAL_ACCELS
	Else
		Power High              ' Use MANUAL (Power Low) for the first run after re-teaching points
		Speed AUTO_SPEED
		Accel AUTO_ACCEL, AUTO_ACCEL
		SpeedS AUTO_SPEEDS
		AccelS AUTO_ACCELS
	EndIf
Fend

Function RestoreSpeedS
	If MemSw(MEM_MODE_AUTO) = 0 Then
		SpeedS MANUAL_SPEEDS
		AccelS MANUAL_ACCELS
	Else
		SpeedS AUTO_SPEEDS
		AccelS AUTO_ACCELS
	EndIf
Fend

'---------------- Travel plane (from Task 2) ----------------
' Height of the tower top of corner c above Stack_Base with n layers (mm).
Function TowerZ(c As Integer, n As Integer) As Double
	Integer i, m
	Double z
	z = 0
	m = n
	If m > MAX_LAYERS Then m = MAX_LAYERS
	If m > 0 Then
		For i = 0 To m - 1
			If gCSeq(6 * c + i) = PART_BLOCK Then z = z + BLOCK_H Else z = z + TOKEN_H
		Next i
	EndIf
	TowerZ = z
Fend

' Height of the highest finished tower (mm).
Function MaxTowerZ As Double
	Integer c
	Double z
	z = 0
	For c = 0 To N_CORNERS - 1
		If TowerZ(c, gCLen(c)) > z Then z = TowerZ(c, gCLen(c))
	Next c
	MaxTowerZ = z
Fend

' All transfers cross at TravelZ: CLEAR_Z above the highest object
' (full infeeds, finished towers, fixtures, tray).
Function UpdateTravelZ
	Double topZ
	topZ = CZ(Stack_Base) + MaxTowerZ
	If CZ(Infeed_Token) + (N_TOKENS - 1) * TOKEN_H > topZ Then
		topZ = CZ(Infeed_Token) + (N_TOKENS - 1) * TOKEN_H
	EndIf
	If CZ(Infeed_Block) + (N_BLOCKS - 1) * BLOCK_H > topZ Then
		topZ = CZ(Infeed_Block) + (N_BLOCKS - 1) * BLOCK_H
	EndIf
	If CZ(Align_Token) > topZ Then topZ = CZ(Align_Token)
	If CZ(Align_Block) > topZ Then topZ = CZ(Align_Block)
	If CZ(Tray_Token) > topZ Then topZ = CZ(Tray_Token)
	If CZ(Tray_Block) > topZ Then topZ = CZ(Tray_Block)
	TravelZ = topZ + CLEAR_Z
Fend

' Rise vertically to the travel plane (never moves down)
Function RiseToTravel
	If CZ(Here) < TravelZ Then Move Here :Z(TravelZ)
Fend

'---------------- Infeed (final Task 2) ----------------
' Level 0 is the taught point (bottom part).
Function PickToken(level As Integer)
	RiseToTravel
	Go Infeed_Token :Z(TravelZ)
	Move Infeed_Token +Z(level * TOKEN_H + INFEED_PICK_DZ)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Token +X(-1) :Z(TravelZ)
Fend

Function PickBlock(level As Integer)
	RiseToTravel
	Go Infeed_Block :Z(TravelZ)
	Move Infeed_Block +Z(level * BLOCK_H + INFEED_PICK_DZ)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Block +X(-1) +Y(1) :Z(TravelZ)
Fend

' DISASM_TO_INFEED: the part goes back on top of its infeed stack
' (level = parts in the stack now), slow last 15 mm, released
' RELEASE_GAP above the nominal level, as on a tower.
Function ReturnToken(level As Integer)
	RiseToTravel
	Go Infeed_Token :Z(TravelZ)
	Move Infeed_Token +Z(level * TOKEN_H + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Infeed_Token +Z(level * TOKEN_H + RELEASE_GAP)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Token +Z(level * TOKEN_H + STACK_APPROACH)
	RestoreSpeedS
Fend

Function ReturnBlock(level As Integer)
	RiseToTravel
	Go Infeed_Block :Z(TravelZ)
	Move Infeed_Block +Z(level * BLOCK_H + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Infeed_Block +Z(level * BLOCK_H + RELEASE_GAP)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Infeed_Block +Z(level * BLOCK_H + STACK_APPROACH)
	RestoreSpeedS
Fend

'---------------- Towers (final Task 2 place, mirrored for the pick) ----------------
' Corner c = Stack_Base + (CornerDX, CornerDY). Tokens use the U of
' Stack_Base, blocks the U of Align_Block, as in the final Task 2.
' Picking a block back at the same U returns it to the fixture with
' the same orientation as in Task 1.
Function PlaceOnTower(c As Integer, layer As Integer, kind As Integer)
	Double z, u, dx, dy
	z = TowerZ(c, layer)
	dx = CornerDX(c)
	dy = CornerDY(c)
	If kind = PART_BLOCK Then u = CU(Align_Block) Else u = CU(Stack_Base)
	RiseToTravel
	Go Stack_Base +X(dx) +Y(dy) :U(u) :Z(TravelZ)
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + RELEASE_GAP)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + STACK_APPROACH)
	RestoreSpeedS
Fend

Function PickFromTower(c As Integer, layer As Integer, kind As Integer)
	Double z, u, dx, dy
	z = TowerZ(c, layer)
	dx = CornerDX(c)
	dy = CornerDY(c)
	If kind = PART_BLOCK Then u = CU(Align_Block) Else u = CU(Stack_Base)
	RiseToTravel
	Go Stack_Base +X(dx) +Y(dy) :U(u) :Z(TravelZ)
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + TOWER_PICK_DZ)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Stack_Base +X(dx) +Y(dy) :U(u) +Z(z + STACK_APPROACH)
	RestoreSpeedS
Fend

'---------------- Alignment fixture (final Task 1) ----------------
Function AlignToken
	RiseToTravel
	Go Align_Token :Z(TravelZ)
	Move Align_Token +Z(ALIGN_Z) CP
	Move Align_Token +X(-6)
	Off VAC_OUT
	Wait 0.2
	AccelS PUSH_ACCELS
	Move Align_Token +Y(9) +X(4)
	Move Align_Token +Y(7) +Z(3) CP
	Move Align_Token +Z(8) CP
	Move Align_Token +Z(-2) +Y(-1)
	RestoreSpeedS
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	RiseToTravel
	Go Align_Block :U(CU(Infeed_Block)) :Z(TravelZ)
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(-1) +Y(-2) +Z(-2)
	Off VAC_OUT
	Move Align_Block :U(CU(Infeed_Block)) +X(22) CP
	Move Align_Block :U(CU(Infeed_Block)) +Z(20) CP
	Move Align_Block :U(CU(Infeed_Block)) +Z(-5) CP
	On VAC_OUT
	Wait VAC_SETTLE
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
Fend

'---------------- Tray (final Task 1) ----------------
Function PlaceToken(slot As Integer)
	RiseToTravel
	Go Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) :Z(TravelZ)
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) :Z(TravelZ)
Fend

Function PlaceBlock(slot As Integer)
	RiseToTravel
	Go Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +U(BLOCK_PLACE_DU) :Z(TravelZ)
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +Z(ALIGN_Z) +U(BLOCK_PLACE_DU) CP
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +U(BLOCK_PLACE_DU)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +U(BLOCK_PLACE_DU) :Z(TravelZ)
Fend

'---------------- I/O box, buzzer and stack light task ----------------
' Runs in parallel with main (Xqt). Latches button presses into memory
' request bits, sets the mode and drives the buzzer and lamps.
' Buzzer: 1 beep = AUTO / job done / towers built, 2 beeps = MANUAL /
' job already done, 3 beeps every 2 s = fault or recovery, press RESET.
Function IoTask
	Integer tick, blink, prevStart, prevReset, prevAuto, prevMan
	Integer bzTimer, bzOn, faultTick

	tick = 0
	prevStart = 0
	prevReset = 0
	prevAuto = 0
	prevMan = 0
	bzTimer = 0
	bzOn = 0
	faultTick = 0
#ifdef USE_LAMPS
	On LAMP_GREEN
	On LAMP_YELLOW
	On LAMP_RED
	Wait 1.0
	Off LAMP_GREEN
	Off LAMP_YELLOW
	Off LAMP_RED
#endif
	gBeeps = 1
	Do
		tick = tick + 1
		If tick >= 20 Then tick = 0
		If tick < 10 Then blink = 1 Else blink = 0

#ifdef USE_IO_BOX
		If Sw(BTN_START) = 1 Then
			If prevStart = 0 Then MemOn MEM_REQ_START
			prevStart = 1
		Else
			prevStart = 0
		EndIf
		If Sw(BTN_RESET) = 1 Then
			If prevReset = 0 Then
				If gState = ST_IDLE Or gState = ST_FAULT Or gState = ST_RECOVER Then MemOn MEM_REQ_RESET
			EndIf
			prevReset = 1
		Else
			prevReset = 0
		EndIf
		If Sw(BTN_AUTO) = 1 Then
			If prevAuto = 0 Then
				MemOn MEM_MODE_AUTO
				gBeeps = 1
			EndIf
			prevAuto = 1
		Else
			prevAuto = 0
		EndIf
		If Sw(BTN_MANUAL) = 1 Then
			If prevMan = 0 Then
				MemOff MEM_MODE_AUTO
				gBeeps = 2
			EndIf
			prevMan = 1
		Else
			prevMan = 0
		EndIf
		If Sw(BTN_STOP) = STOP_PRESSED Then MemOn MEM_REQ_STOP
#endif

		If gState = ST_FAULT Or gState = ST_RECOVER Then
			faultTick = faultTick + 1
			If faultTick >= 80 Then
				faultTick = 0
				If gBeeps = 0 Then gBeeps = 3
			EndIf
		Else
			faultTick = 79
		EndIf

		' Buzzer sequencer: 150 ms on, 150 ms off per beep
		If bzTimer > 0 Then
			bzTimer = bzTimer - 1
		ElseIf bzOn = 1 Then
			bzOn = 0
			bzTimer = 6
		ElseIf gBeeps > 0 Then
			gBeeps = gBeeps - 1
			bzOn = 1
			bzTimer = 6
		EndIf
#ifdef USE_BUZZER
		If bzOn = 1 Then On BUZZER_OUT Else Off BUZZER_OUT
#endif

#ifdef USE_LAMPS
		UpdateLamps(blink)
#endif
		Wait 0.025
	Loop
Fend

' Yellow = ready (blinking in MANUAL), green = running (blinking:
' MANUAL, waiting for START), green + yellow = stop requested,
' red blinking = fault or recovery.
Function UpdateLamps(blink As Integer)
	Integer g, y, r
	g = 0
	y = 0
	r = 0
	If gState = ST_FAULT Or gState = ST_RECOVER Then
		r = blink
	ElseIf gState = ST_RUN Then
		g = 1
		If MemSw(MEM_REQ_STOP) = 1 Then y = 1
	ElseIf gState = ST_STEP Then
		g = blink
	Else
		If MemSw(MEM_MODE_AUTO) = 1 Then y = 1 Else y = blink
	EndIf
	If g = 1 Then On LAMP_GREEN Else Off LAMP_GREEN
	If y = 1 Then On LAMP_YELLOW Else Off LAMP_YELLOW
	If r = 1 Then On LAMP_RED Else Off LAMP_RED
Fend

'---------------- HMI server task (TCP/IP port #201) ----------------
' One ASCII command per line (CRLF), one reply line each:
'   START | STOP | RESET | AUTO | MANUAL | CLEARCOUNT -> OK <cmd> or ERR <reason>
'   TOWERS a,b,c,d  -> OK TOWERS BT/TB/-/B, or ERR BUSY / ERR SEQ_LENGTH /
'                      ERR SEQ_CHAR / ERR SEQ_TOKENS / ERR SEQ_BLOCKS /
'                      ERR TOWERS_FORMAT
'   SEQ <recipe>    -> one tower at corner A only (old PC HMI)
'   DISASM          -> take the built towers apart (only IDLE + BUILT)
'   AUTODIS 0 | 1   -> automatic disassembly after the build off / on
'   STATUS / PANEL  -> status line (text / fixed-width digits)
' Full description: electrical/hmi-weintek/ABCD_PROTOCOL.md
Function HmiServer
	String cmd$
	Integer n, nCmd
	Boolean opened
	Real dt

	opened = False
	OnErr GoTo NetErr
Reopen:
	If opened Then
		opened = False
		CloseNet #201
	EndIf
	' 0.1 s (was 0.5): the panel reconnects at once; a long pause here
	' made its first read after a reconnect fail again (lab 2026-12-20)
	Wait 0.1
	OpenNet #201 As Server
	opened = True
	Print "HMI: waiting for the panel on port #201"
	WaitNet #201
	Print "HMI: panel connected"
	nCmd = 0
	TmReset 1
	Do
		n = ChkNet(201)
		If n < 0 Then Exit Do
		If n > 0 Then
			Line Input #201, cmd$
			TmReset 2
			HmiCommand(cmd$)
			dt = Tmr(2)
			nCmd = nCmd + 1
			' diagnosis: replies slower than 0.3 s
			If dt > 0.3 Then Print "HMI: slow reply to ", cmd$, " ", dt, " s"
		EndIf
		Wait 0.02
	Loop
	dt = Tmr(1)
	Print "HMI: panel disconnected (ChkNet = ", n, ") after ", dt, " s, ", nCmd, " commands"
	GoTo Reopen

NetErr:
	Print "HMI: connection error ", Err, " - reopening port #201"
	EResume Reopen
Fend

Function HmiCommand(cmd$ As String)
	String c$
	c$ = UCase$(LTrim$(RTrim$(cmd$)))
	If c$ = "START" Then
		MemOn MEM_REQ_START
		HmiSay("OK START")
	ElseIf c$ = "STOP" Then
		MemOn MEM_REQ_STOP
		HmiSay("OK STOP")
	ElseIf c$ = "RESET" Then
		If gState = ST_IDLE Or gState = ST_FAULT Or gState = ST_RECOVER Then
			MemOn MEM_REQ_RESET
			HmiSay("OK RESET")
		Else
			HmiSay("ERR BUSY")
		EndIf
	ElseIf c$ = "AUTO" Or c$ = "MANUAL" Then
		If c$ = "AUTO" Then
			MemOn MEM_MODE_AUTO
			gBeeps = 1
		Else
			MemOff MEM_MODE_AUTO
			gBeeps = 2
		EndIf
		HmiSay("OK " + c$)
	ElseIf c$ = "CLEARCOUNT" Then
		If gState = ST_IDLE Then
			gCycles = 0
			gPartsMoved = 0
			Print "HMI: counters cleared"
			HmiSay("OK CLEARCOUNT")
		Else
			HmiSay("ERR BUSY")
		EndIf
	ElseIf c$ = "DISASM" Then
		If gState = ST_IDLE And gJobPhase = PH_BUILT Then
			MemOn MEM_REQ_START
			HmiSay("OK DISASM")
		Else
			HmiSay("ERR NOT_BUILT")
		EndIf
	ElseIf c$ = "AUTODIS 1" Or c$ = "AUTODIS ON" Then
		gAutoDis = 1
		HmiSay("OK AUTODIS 1")
	ElseIf c$ = "AUTODIS 0" Or c$ = "AUTODIS OFF" Then
		gAutoDis = 0
		HmiSay("OK AUTODIS 0")
	ElseIf Left$(c$, 7) = "TOWERS " Then
		gMbStage = 60
		If Len(c$) > 7 Then
			HmiSetTowers(Mid$(c$, 8, Len(c$) - 7), True)
		Else
			HmiSetTowers(",,,", True)
		EndIf
	ElseIf Left$(c$, 4) = "SEQ " Then
		If Len(c$) > 4 Then
			HmiSetTowers(LTrim$(RTrim$(Mid$(c$, 5, Len(c$) - 4))) + ",,,", False)
		Else
			HmiSetTowers(",,,", False)
		EndIf
	ElseIf c$ = "STATUS" Then
		HmiStatus
	ElseIf c$ = "PANEL" Then
		HmiPanel
	ElseIf c$ = "" Then
		' ignore empty lines
	Else
		HmiSay("ERR UNKNOWN_COMMAND")
	EndIf
Fend

' TOWERS a,b,c,d (or SEQ x = x,,,): accepted only while idle with no tower.
Function HmiSetTowers(s$ As String, isTowers As Boolean)
	Integer chk, n, c
	String r$
	If gState <> ST_IDLE Or gJobPhase <> PH_EMPTY Then
		HmiSay("ERR BUSY")
		Exit Function
	EndIf
	gMbStage = 61
	n = SplitTowers(s$)
	gMbStage = 62
	If n <> N_CORNERS Then
		HmiSay("ERR TOWERS_FORMAT")
		Exit Function
	EndIf
	chk = CheckFields
	If chk = 1 Then
		HmiSay("ERR SEQ_LENGTH")
	ElseIf chk = 2 Then
		HmiSay("ERR SEQ_CHAR")
	ElseIf chk = 3 Then
		HmiSay("ERR SEQ_TOKENS")
	ElseIf chk = 4 Then
		HmiSay("ERR SEQ_BLOCKS")
	Else
		' Reply FIRST (lab 2026-12-20): the Preserve writes, TravelZ and the
		' console line took long enough that the panel read an empty reply
		' and reopened the socket (ChkNet = -3 loop after SEND TOWERS).
		r$ = ""
		For c = 0 To N_CORNERS - 1
			If c > 0 Then r$ = r$ + "/"
			If gFld$(c) = "" Then
				r$ = r$ + "-"
			Else
				r$ = r$ + gFld$(c)
			EndIf
		Next c
		gMbStage = 63
		If isTowers Then
			HmiSay("OK TOWERS " + r$)
		Else
			HmiSay("OK SEQ " + r$)
		EndIf
		gMbStage = 64
		SetTowers
		gMbStage = 65
		UpdateTravelZ
		gMbStage = 66
		Print "HMI: towers A/B/C/D set to ", gSeq$
	EndIf
Fend

Function HmiStatus
	String s$, t$, b$
	Integer i

	If gState = ST_RUN Then
		s$ = "STATUS STATE=RUN"
	ElseIf gState = ST_STEP Then
		s$ = "STATUS STATE=STEP"
	ElseIf gState = ST_FAULT Then
		s$ = "STATUS STATE=FAULT"
	ElseIf gState = ST_RECOVER Then
		s$ = "STATUS STATE=RECOVER"
	Else
		s$ = "STATUS STATE=IDLE"
	EndIf
	If MemSw(MEM_MODE_AUTO) = 1 Then s$ = s$ + " MODE=AUTO" Else s$ = s$ + " MODE=MANUAL"
	If gJobPhase = PH_EMPTY Then
		s$ = s$ + " PHASE=EMPTY"
	ElseIf gJobPhase = PH_BUILD Then
		s$ = s$ + " PHASE=BUILD"
	ElseIf gJobPhase = PH_BUILT Then
		s$ = s$ + " PHASE=BUILT"
	ElseIf gJobPhase = PH_DISASM Then
		s$ = s$ + " PHASE=DISASM"
	Else
		s$ = s$ + " PHASE=DONE"
	EndIf
	s$ = s$ + " LAYERS=" + LTrim$(Str$(gLayers))
	s$ = s$ + " SEQ=" + gSeq$
	t$ = ""
	For i = 0 To N_CORNERS - 1
		t$ = t$ + LTrim$(Str$(gCLay(i)))
	Next i
	s$ = s$ + " CLAYERS=" + t$
	s$ = s$ + " TOKLEFT=" + LTrim$(Str$(gTokLeft))
	s$ = s$ + " BLKLEFT=" + LTrim$(Str$(gBlkLeft))
	t$ = ""
	b$ = ""
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(MEM_TOKEN + i) = 1 Then t$ = t$ + "X" Else t$ = t$ + "-"
		If MemSw(MEM_BLOCK + i) = 1 Then b$ = b$ + "X" Else b$ = b$ + "-"
	Next i
	s$ = s$ + " TRAYT=" + t$ + " TRAYB=" + b$
	s$ = s$ + " CYCLES=" + LTrim$(Str$(gCycles))
	s$ = s$ + " PARTS=" + LTrim$(Str$(gPartsMoved))
	s$ = s$ + " STOPREQ=" + LTrim$(Str$(MemSw(MEM_REQ_STOP)))
	s$ = s$ + " FAULT=" + LTrim$(Str$(MemSw(MEM_FAULT)))
	s$ = s$ + " BUSY=" + LTrim$(Str$(gStepBusy))
	s$ = s$ + " STEP=" + CornerName$(gStepCorner) + LTrim$(Str$(gStepLayer))
	s$ = s$ + " AUTODIS=" + LTrim$(Str$(gAutoDis))
	s$ = s$ + " ERR=" + LTrim$(Str$(gLastErr))
#ifdef USE_AIR_SWITCH
	s$ = s$ + " AIR=" + LTrim$(Str$(Sw(AIR_OK_IN)))
#else
	s$ = s$ + " AIR=NA"
#endif
	HmiSay(s$)
Fend

' PANEL (v2): the status as one fixed-width line of 65 characters (P + 64
' digits) for the Weintek panel (macro electrical/hmi-weintek/
' tower_abcd_macro.txt). Positions (0 = the leading P), see
' electrical/hmi-weintek/ABCD_PROTOCOL.md:
'  1 state  2 mode  3 phase  4-5 parts placed  6-7 parts in the recipes
'  8-27 recipe codes, corner c layer l at 8 + 5c + l (0 none, 1 token, 2 block)
'  28-31 layers placed at A, B, C, D  32-33 tokens left  34-35 blocks left
'  36-38 token pockets  39-41 block pockets  42-46 cycles  47-51 parts moved
'  52 stop request  53 fault  54 busy  55 corner in transfer  56 layer in transfer
'  57-61 last error  62 air (0, 1, 2 = no switch)  63 auto-disassemble
'  64 disassembly destination (0 tray, 1 infeed)
Function HmiPanel
	Integer c, i, st

	If gState = ST_RUN Then
		st = 1
	ElseIf gState = ST_STEP Then
		st = 2
	ElseIf gState = ST_FAULT Then
		st = 3
	ElseIf gState = ST_RECOVER Then
		st = 4
	Else
		st = 0
	EndIf
	gPanel$ = "P"
	PanelNum(st, 1)
	PanelNum(MemSw(MEM_MODE_AUTO), 1)
	PanelNum(gJobPhase, 1)
	PanelNum(gLayers, 2)
	PanelNum(gSeqLen, 2)
	For c = 0 To N_CORNERS - 1
		For i = 0 To MAX_LAYERS - 1
			PanelNum(gCSeq(6 * c + i), 1)
		Next i
	Next c
	For i = 0 To N_CORNERS - 1
		PanelNum(gCLay(i), 1)
	Next i
	PanelNum(gTokLeft, 2)
	PanelNum(gBlkLeft, 2)
	For i = 0 To TRAY_SLOTS - 1
		PanelNum(MemSw(MEM_TOKEN + i), 1)
	Next i
	For i = 0 To TRAY_SLOTS - 1
		PanelNum(MemSw(MEM_BLOCK + i), 1)
	Next i
	PanelNum(gCycles, 5)
	PanelNum(gPartsMoved, 5)
	PanelNum(MemSw(MEM_REQ_STOP), 1)
	PanelNum(MemSw(MEM_FAULT), 1)
	PanelNum(gStepBusy, 1)
	PanelNum(gStepCorner, 1)
	PanelNum(gStepLayer, 1)
	PanelNum(gLastErr, 5)
#ifdef USE_AIR_SWITCH
	PanelNum(Sw(AIR_OK_IN), 1)
#else
	PanelNum(2, 1)
#endif
	PanelNum(gAutoDis, 1)
#ifdef DISASM_TO_INFEED
	PanelNum(1, 1)
#else
	PanelNum(0, 1)
#endif
	HmiSay(gPanel$)
Fend

' Appends v to gPanel$ as exactly w digits (zero padded, clamped).
Function PanelNum(v As Long, w As Integer)
	String t$
	Long lim, x
	If w = 1 Then
		lim = 9
	ElseIf w = 2 Then
		lim = 99
	Else
		lim = 99999
	EndIf
	x = v
	If x < 0 Then x = 0
	If x > lim Then x = lim
	t$ = "00000" + LTrim$(Str$(x))
	gPanel$ = gPanel$ + Right$(t$, w)
Fend

'---------------- Reach check (main1) ----------------
' No part on the nozzle. Visits the travel plane over every station and
' every corner, the top approach over the highest tower at every
' corner, and every tray pocket, at Power Low. On an "out of range"
' error lower CLEAR_Z or bring the corners closer (CORNER_x_DX/DY).
Function main1
	Integer i
	Double dx, dy, zt
	Motor On
	Power Low
	Speed 10
	Accel 10, 10
	SpeedS 100
	AccelS 1000
	Tool TOOL_NOZZLE
	Off VAC_OUT
	If gInit <> INIT_MARK Then FactoryInit
	UpdateTravelZ
	' Worst case: a MAX_LAYERS tower at every corner
	zt = MAX_LAYERS * BLOCK_H
	If MAX_LAYERS * TOKEN_H > zt Then zt = MAX_LAYERS * TOKEN_H
	If CZ(Stack_Base) + zt + CLEAR_Z > TravelZ Then TravelZ = CZ(Stack_Base) + zt + CLEAR_Z
	Print "Reach check: towers up to ", zt, " mm, travel plane Z ", TravelZ

	RiseToTravel
	Go Retract_Safe
	Go Infeed_Token :Z(TravelZ)
	Go Infeed_Block :Z(TravelZ)
	Go Align_Token :Z(TravelZ)
	Go Align_Block :U(CU(Infeed_Block)) :Z(TravelZ)
	For i = 0 To N_CORNERS - 1
		dx = CornerDX(i)
		dy = CornerDY(i)
		Print "Corner ", CornerName$(i)
		Go Stack_Base +X(dx) +Y(dy) :Z(TravelZ)
		Go Stack_Base +X(dx) +Y(dy) :U(CU(Align_Block)) :Z(TravelZ)
		Move Stack_Base +X(dx) +Y(dy) :U(CU(Align_Block)) +Z(zt + STACK_APPROACH)
		Move Stack_Base +X(dx) +Y(dy) :U(CU(Align_Block)) :Z(TravelZ)
	Next i
#ifndef DISASM_TO_INFEED
	For i = 0 To TRAY_SLOTS - 1
		Go Tray_Token +X(TOKEN_PITCH_X * i) +Y(TOKEN_PITCH_Y * i) :Z(TravelZ)
		Go Tray_Block +X(BLOCK_PITCH_X * i) +Y(BLOCK_PITCH_Y * i) +U(BLOCK_PLACE_DU) :Z(TravelZ)
	Next i
#endif
	Go Retract_Safe
	UpdateTravelZ
	Print "Reach check passed."
Fend

'---------------- Status maintenance (no motion) ----------------
' main2: new job (the operator has cleared the cell). Counters kept.
Function main2
	If gInit <> INIT_MARK Then FactoryInit
	BuildSeqText
	ResetJob
	PrintJob
Fend

' main3: clear everything, including the counters and the recipes.
Function main3
	FactoryInit
	PrintJob
Fend

'---------------- HMI reply (text protocol or Modbus) ----------------
' Replies of HmiCommand. Modbus link: kept in gReply$ for the panel's
' reply line; text protocol: sent on port #201 as before.
Function HmiSay(s$ As String)
	gReply$ = s$
#ifndef USE_MODBUS_HMI
	Print #201, s$
#endif
Fend

'---------------- Modbus TCP client for the Weintek panel ----------------
' 2026-12-20: replaces HmiServer + the EBPro Free Protocol macro. The panel
' is a passive MODBUS Server (EBPro driver, TCP 502, unit 1). Every 0.1 s
' this task reads the buttons and the tower setup of the panel, runs the
' commands with HmiCommand and writes every status word the macro used to
' write (same LB / LW addresses, see electrical/hmi-weintek/README_ABCD.md).
' Heartbeat LW-360 (+1 per cycle): the panel watchdog macro clears LB-200
' (COMM) when it stops changing.
' Modbus addresses: PDU address = LW / LB number (4x 1 = LW-0, 0x 1 = LB-0).
#ifdef USE_MODBUS_HMI
Function HmiModbus
	Boolean opened
	opened = False
	OnErr GoTo MbErr
	SetNet #201, MB_HOST, MB_PORT, CRLF, NONE, 0
MbOpen:
	If opened Then
		opened = False
		CloseNet #201
	EndIf
	Wait 1.0
	OpenNet #201 As Client
	opened = True
	WaitNet #201
	Print "HMI: Modbus link to the panel open (", MB_HOST, ":", MB_PORT, ")"
	' first cycle clears the old message / ERROR lamp left on the panel
	gMbFirst = 1
	gMbErrCnt = 0
	Do
		If MbCycle = 0 Then Exit Do
		Wait 0.1
	Loop
	Print "HMI: Modbus link lost - reconnecting"
	GoTo MbOpen
MbErr:
	' Erl = program line, stage = last step of MbCycle reached (diagnosis)
	Print "HMI: Modbus error ", Err, " line ", Erl, " stage ", gMbStage, " - reconnecting"
	EResume MbOpen
Fend

' One request/response. gMbTx(7..) holds the PDU (pduLen bytes), the
' answer PDU must have respLen bytes. 1 = OK, 0 = link problem.
Function MbXfer(pduLen As Integer, respLen As Integer) As Integer
	Integer n, need, k
	MbXfer = 0
	' drop anything late from an earlier request
	n = ChkNet(201)
	If n < 0 Then Exit Function
	If n > 0 Then
		If n > 300 Then n = 300
		ReadBin #201, gMbRx(), n
	EndIf
	gMbId = gMbId + 1
	If gMbId > 30000 Then gMbId = 1
	gMbTx(0) = Int(gMbId / 256)
	gMbTx(1) = gMbId Mod 256
	gMbTx(2) = 0
	gMbTx(3) = 0
	gMbTx(4) = 0
	gMbTx(5) = pduLen + 1
	gMbTx(6) = 1
	WriteBin #201, gMbTx(), 7 + pduLen
	need = 7 + respLen
	TmReset 3
	Do
		n = ChkNet(201)
		If n < 0 Then Exit Function
		If n >= need Then Exit Do
		' exception answer: 9 bytes, function code + 128
		If n >= 9 And Tmr(3) > 0.3 Then Exit Do
		If Tmr(3) > 1.5 Then
			Print "HMI: Modbus timeout (function ", gMbTx(7), ")"
			Exit Function
		EndIf
		Wait 0.005
	Loop
	If n > need Then n = need
	ReadBin #201, gMbRx(), n
	k = gMbRx(0) * 256 + gMbRx(1)
	If k <> gMbId Or gMbRx(7) <> gMbTx(7) Then
		Print "HMI: Modbus answer rejected (function ", gMbRx(7), ", id ", k, ")"
		' keep the link: a wrong answer is not a broken socket
		MbXfer = 2
		Exit Function
	EndIf
	MbXfer = 1
Fend

Function MbReadCoils(addr As Integer, qty As Integer) As Integer
	Integer i, b, nb, r
	gMbTx(7) = 1
	gMbTx(8) = Int(addr / 256)
	gMbTx(9) = addr Mod 256
	gMbTx(10) = 0
	gMbTx(11) = qty
	nb = Int((qty + 7) / 8)
	r = MbXfer(5, 2 + nb)
	MbReadCoils = r
	If r <> 1 Then Exit Function
	For i = 0 To qty - 1
		b = gMbRx(9 + Int(i / 8))
		gMbBit(i) = Int(b / MbPow2(i Mod 8)) Mod 2
	Next i
Fend

Function MbReadRegs(addr As Integer, qty As Integer) As Integer
	Integer i, r
	gMbTx(7) = 3
	gMbTx(8) = Int(addr / 256)
	gMbTx(9) = addr Mod 256
	gMbTx(10) = 0
	gMbTx(11) = qty
	r = MbXfer(5, 2 + 2 * qty)
	MbReadRegs = r
	If r <> 1 Then Exit Function
	For i = 0 To qty - 1
		gMbReg(i) = gMbRx(9 + 2 * i) * 256 + gMbRx(10 + 2 * i)
	Next i
Fend

' Writes gMbReg(0..qty-1) to LW-addr.. (values 0..65535 as 16-bit words)
Function MbWriteRegs(addr As Integer, qty As Integer) As Integer
	Integer i
	Long v
	gMbTx(7) = 16
	gMbTx(8) = Int(addr / 256)
	gMbTx(9) = addr Mod 256
	gMbTx(10) = 0
	gMbTx(11) = qty
	gMbTx(12) = 2 * qty
	For i = 0 To qty - 1
		v = gMbReg(i)
		If v < 0 Then v = v + 65536
		gMbTx(13 + 2 * i) = Int(v / 256) Mod 256
		gMbTx(14 + 2 * i) = v Mod 256
	Next i
	MbWriteRegs = MbXfer(6 + 2 * qty, 5)
Fend

' Writes gMbBit(0..qty-1) to LB-addr..
Function MbWriteCoils(addr As Integer, qty As Integer) As Integer
	Integer i, nb, k
	nb = Int((qty + 7) / 8)
	gMbTx(7) = 15
	gMbTx(8) = Int(addr / 256)
	gMbTx(9) = addr Mod 256
	gMbTx(10) = 0
	gMbTx(11) = qty
	gMbTx(12) = nb
	For i = 0 To nb - 1
		gMbTx(13 + i) = 0
	Next i
	For i = 0 To qty - 1
		If gMbBit(i) <> 0 Then
			k = 13 + Int(i / 8)
			gMbTx(k) = gMbTx(k) + MbPow2(i Mod 8)
		EndIf
	Next i
	MbWriteCoils = MbXfer(6 + nb, 5)
Fend

Function MbPow2(n As Integer) As Integer
	Integer i, p
	p = 1
	For i = 1 To n
		p = p * 2
	Next i
	MbPow2 = p
Fend

' Puts text t$ (up to 2 * nw characters, first character in the low
' byte, as EBPro ASCII objects read it) into gMbReg(start..start+nw-1).
Function MbText(t$ As String, start As Integer, nw As Integer)
	Integer i, lo, hi, L
	L = Len(t$)
	For i = 0 To nw - 1
		lo = 0
		hi = 0
		If 2 * i + 1 <= L Then lo = Asc(Mid$(t$, 2 * i + 1, 1))
		If 2 * i + 2 <= L Then hi = Asc(Mid$(t$, 2 * i + 2, 1))
		gMbReg(start + i) = hi * 256 + lo
	Next i
Fend

' Reads up to 6 characters from words w(0..2) of gMbReg starting at start.
Function MbRecipe$(start As Integer) As String
	Integer i, c
	Long w
	String t$
	t$ = ""
	For i = 0 To 5
		w = gMbReg(start + Int(i / 2))
		If w < 0 Then w = w + 65536
		If i Mod 2 = 0 Then
			c = w Mod 256
		Else
			c = Int(w / 256) Mod 256
		EndIf
		If c = 0 Or c = 32 Then Exit For
		t$ = t$ + Chr$(c)
	Next i
	MbRecipe$ = UCase$(t$)
Fend

' One panel cycle. 1 = OK, 0 = link lost.
Function MbCycle As Integer
	Integer i, c, j, k, r, cmd, pp, h, ln, lay, s, act, busy, sc, sl, eidx
	Integer ntok, nblk, nsel, vok, merr, msgset, preset, st
	Integer mSel(3)
	Integer mPat(3)
	Integer mHgt(3)
	Integer mTlen(3)
	Integer mBad(3)
	Integer mEd(3)
	Integer mD(64)
	Integer mCl(3)
	Integer mStt(3)
	Integer mSm(3)
	Integer mTw(23)
	Long v
	String rc$(3), tx$, msg$, t$, ch$, old$

	MbCycle = 0
	' ---- 1. buttons LB-100..114 and tower selection LB-120..123
	gMbStage = 10
	r = MbReadCoils(100, 24)
	If r = 0 Then Exit Function
	If r = 2 Then
		MbCycle = 1
		Exit Function
	EndIf
	cmd = -1
	For i = 0 To 14
		If gMbBit(i) = 1 And cmd < 0 Then cmd = i
	Next i
	For c = 0 To 3
		mSel(c) = gMbBit(20 + c)
	Next c
	If cmd >= 0 Then
		gMbBit(0) = 0
		If MbWriteCoils(100 + cmd, 1) = 0 Then Exit Function
	EndIf

	' ---- 2. tower setup LW-200..238
	gMbStage = 20
	r = MbReadRegs(200, 39)
	If r = 0 Then Exit Function
	If r = 2 Then
		MbCycle = 1
		Exit Function
	EndIf
	For c = 0 To 3
		mPat(c) = gMbReg(30 + c)
		mHgt(c) = gMbReg(34 + c)
		rc$(c) = MbRecipe$(10 + 3 * c)
	Next c
	tx$ = MbRecipe$(0)
	' defaults once (LW-238 = 4545) and presets LB-107..110
	preset = 0
	If cmd >= 7 And cmd <= 10 Then preset = 1
	If gMbReg(38) <> 4545 Then preset = 1
	If preset = 1 Then
		For c = 0 To 3
			mSel(c) = 1
			mHgt(c) = 5
		Next c
		mPat(0) = 0
		mPat(1) = 1
		mPat(2) = 0
		mPat(3) = 1
		If cmd = 8 Then
			mPat(0) = 2
			mPat(1) = 3
			mPat(2) = 2
			mPat(3) = 3
		ElseIf cmd = 9 Then
			For c = 0 To 3
				mHgt(c) = 3
			Next c
		ElseIf cmd = 10 Then
			mSel(1) = 0
			mSel(3) = 0
		EndIf
		For c = 0 To 3
			gMbBit(c) = mSel(c)
		Next c
		If MbWriteCoils(120, 4) = 0 Then Exit Function
		For c = 0 To 3
			gMbReg(c) = mPat(c)
			gMbReg(4 + c) = mHgt(c)
		Next c
		gMbReg(8) = 4545
		If MbWriteRegs(230, 9) = 0 Then Exit Function
		If cmd >= 7 And cmd <= 10 Then cmd = -1
	EndIf

	' ---- 3. recipe of every tower (bottom part first)
	gMbStage = 30
	ntok = 0
	nblk = 0
	For c = 0 To 3
		h = mHgt(c)
		If h < 1 Then h = 1
		If h > 5 Then h = 5
		If mPat(c) <> 4 Then
			old$ = rc$(c)
			t$ = ""
			If mSel(c) = 1 Then
				For i = 0 To h - 1
					If mPat(c) = 2 Then
						t$ = t$ + "T"
					ElseIf mPat(c) = 3 Then
						t$ = t$ + "B"
					ElseIf (i Mod 2) = mPat(c) Then
						t$ = t$ + "T"
					Else
						t$ = t$ + "B"
					EndIf
				Next i
			EndIf
			rc$(c) = t$
			If t$ <> old$ Then
				MbText(t$, 0, 3)
				If MbWriteRegs(210 + 3 * c, 3) = 0 Then Exit Function
			EndIf
		EndIf
		mEd(c) = 0
		If mSel(c) = 1 And mPat(c) = 4 And gState = ST_IDLE And gJobPhase = PH_EMPTY Then mEd(c) = 1
		mTlen(c) = 0
		mBad(c) = 0
		If mSel(c) = 1 Then
			mTlen(c) = Len(rc$(c))
			For i = 1 To mTlen(c)
				ch$ = Mid$(rc$(c), i, 1)
				If ch$ = "T" Then
					ntok = ntok + 1
				ElseIf ch$ = "B" Then
					nblk = nblk + 1
				Else
					mBad(c) = 1
				EndIf
			Next i
		EndIf
	Next c
	For c = 0 To 3
		gMbBit(c) = mEd(c)
	Next c
	If MbWriteCoils(130, 4) = 0 Then Exit Function
	gMbReg(0) = ntok
	gMbReg(1) = nblk
	If MbWriteRegs(240, 2) = 0 Then Exit Function

	' ---- 4. check SEND TOWERS / DISASSEMBLE, then run the command
	gMbStage = 40
	msgset = 0
	merr = 0
	msg$ = ""
	If gState = ST_RUN Then
		st = 1
	ElseIf gState = ST_STEP Then
		st = 2
	ElseIf gState = ST_FAULT Then
		st = 3
	ElseIf gState = ST_RECOVER Then
		st = 4
	Else
		st = 0
	EndIf
	If cmd = 11 Or cmd = 12 Then
		vok = 1
		If st <> 0 Then
			vok = 0
			msg$ = "Robot busy: wait until it is IDLE"
		ElseIf cmd = 12 Then
			If gJobPhase <> PH_BUILT Then
				vok = 0
				msg$ = "Nothing to disassemble: build first"
			EndIf
		ElseIf gJobPhase = PH_BUILT Then
			vok = 0
			msg$ = "Towers already built: DISASSEMBLE first"
		ElseIf gJobPhase <> PH_EMPTY And gJobPhase <> PH_DONE Then
			vok = 0
			msg$ = "Towers in progress: START or RESET"
		ElseIf gJobPhase = PH_DONE Then
			vok = 0
			msg$ = "Job done: press RESET for a new job"
		Else
			nsel = 0
			For c = 0 To 3
				If mSel(c) = 1 Then
					nsel = nsel + 1
					If vok = 1 Then
						If mBad(c) = 1 Then
							vok = 0
							msg$ = "TW" + LTrim$(Str$(c + 1)) + ": use only T and B"
						ElseIf mTlen(c) > 5 Then
							vok = 0
							msg$ = "TW" + LTrim$(Str$(c + 1)) + ": max 5 parts per tower"
						ElseIf mTlen(c) = 0 Then
							vok = 0
							msg$ = "TW" + LTrim$(Str$(c + 1)) + " is ON but its recipe is empty"
						EndIf
					EndIf
				EndIf
			Next c
			If vok = 1 And nsel = 0 Then
				vok = 0
				msg$ = "No tower selected"
			EndIf
			If vok = 1 And ntok > gTokLeft Then
				vok = 0
				msg$ = "Not enough tokens: need " + LTrim$(Str$(ntok)) + ", have " + LTrim$(Str$(gTokLeft))
			EndIf
			If vok = 1 And nblk > gBlkLeft Then
				vok = 0
				msg$ = "Not enough blocks: need " + LTrim$(Str$(nblk)) + ", have " + LTrim$(Str$(gBlkLeft))
			EndIf
		EndIf
		If vok = 0 Then
			msgset = 1
			merr = 1
			cmd = -1
		EndIf
	EndIf
	If cmd >= 0 Then
		If cmd = 0 Then
			t$ = "START"
		ElseIf cmd = 1 Then
			t$ = "STOP"
		ElseIf cmd = 2 Then
			t$ = "RESET"
		ElseIf cmd = 3 Then
			t$ = "AUTO"
		ElseIf cmd = 4 Then
			t$ = "MANUAL"
		ElseIf cmd = 5 Then
			t$ = "CLEARCOUNT"
		ElseIf cmd = 6 Then
			t$ = "SEQ " + tx$
		ElseIf cmd = 11 Then
			t$ = "TOWERS "
			For c = 0 To 3
				If c > 0 Then t$ = t$ + ","
				If mSel(c) = 1 And rc$(c) <> "" Then
					t$ = t$ + rc$(c)
				Else
					t$ = t$ + "-"
				EndIf
			Next c
		ElseIf cmd = 12 Then
			t$ = "DISASM"
		ElseIf cmd = 13 Then
			t$ = "AUTODIS 1"
		Else
			t$ = "AUTODIS 0"
		EndIf
		gReply$ = ""
		gMbStage = 41
		HmiCommand(t$)
		gMbStage = 42
		msgset = 1
		If Left$(gReply$, 2) = "OK" Then
			If cmd = 11 Or cmd = 6 Then
				msg$ = "Towers accepted: press START"
			ElseIf cmd = 12 Then
				msg$ = "Disassembling: TW4 first"
			Else
				msg$ = gReply$
			EndIf
		Else
			merr = 1
			If gReply$ = "ERR BUSY" Then
				msg$ = "Robot busy: wait until it is IDLE"
			ElseIf gReply$ = "ERR NOT_BUILT" Then
				msg$ = "Nothing to disassemble: build first"
			ElseIf gReply$ = "ERR SEQ_TOKENS" Then
				msg$ = "Controller: not enough tokens"
			ElseIf gReply$ = "ERR SEQ_BLOCKS" Then
				msg$ = "Controller: not enough blocks"
			ElseIf gReply$ = "ERR SEQ_LENGTH" Then
				msg$ = "Controller: recipe empty or too long"
			ElseIf gReply$ = "ERR SEQ_CHAR" Then
				msg$ = "Controller: use only T and B"
			Else
				msg$ = gReply$
			EndIf
		EndIf
	EndIf
	' ERROR lamp LB-205 (lab 2026-12-20: it stayed on with "No error"):
	' a rejected command lights it for about 10 s, then the message is
	' cleared; a controller fault (state FAULT or an error code) keeps it on.
	If msgset = 1 Then
		If merr = 1 Then
			gMbErrCnt = 100
		Else
			gMbErrCnt = 0
		EndIf
	ElseIf gMbFirst = 1 Then
		msgset = 1
		gReply$ = ""
		msg$ = ""
	ElseIf gMbErrCnt > 0 Then
		gMbErrCnt = gMbErrCnt - 1
		If gMbErrCnt = 0 Then
			msgset = 1
			gReply$ = ""
			msg$ = ""
		EndIf
	EndIf
	gMbFirst = 0
	merr = 0
	If gMbErrCnt > 0 Or gState = ST_FAULT Or gLastErr <> 0 Then merr = 1
	If msgset = 1 Then
		' LW-400 reply (40 characters), LW-420 message (40 characters)
		gMbStage = 43
		MbText(gReply$, 0, 20)
		MbText(msg$, 20, 20)
		gMbStage = 44
		If MbWriteRegs(400, 40) = 0 Then Exit Function
	EndIf

	' ---- 5. status: the PANEL line, decoded as the macro did
	gMbStage = 50
	HmiPanel
	gMbStage = 51
	If Len(gPanel$) < 65 Then
		Print "HMI: short PANEL line (", Len(gPanel$), " characters)"
		MbCycle = 1
		Exit Function
	EndIf
	For i = 1 To 64
		mD(i) = Asc(Mid$(gPanel$, i + 1, 1)) - 48
	Next i
	gMbStage = 52
	' LW-301..305
	gMbReg(0) = mD(1)
	gMbReg(1) = mD(2)
	gMbReg(2) = mD(3)
	gMbReg(3) = mD(4) * 10 + mD(5)
	gMbReg(4) = mD(6) * 10 + mD(7)
	If MbWriteRegs(301, 5) = 0 Then Exit Function
	' LW-316..321 tray pockets
	For i = 0 To 5
		gMbReg(i) = mD(36 + i)
	Next i
	If MbWriteRegs(316, 6) = 0 Then Exit Function
	' LW-332..334 stop request, fault, busy
	gMbReg(0) = mD(52)
	gMbReg(1) = mD(53)
	gMbReg(2) = mD(54)
	If MbWriteRegs(332, 3) = 0 Then Exit Function
	gMbReg(0) = mD(62)
	If MbWriteRegs(341, 1) = 0 Then Exit Function
	' LW-350..357: left T/B, cycles (32-bit), parts (32-bit), error, text index
	gMbReg(0) = gTokLeft
	gMbReg(1) = gBlkLeft
	v = gCycles
	gMbReg(2) = v Mod 65536
	gMbReg(3) = Int(v / 65536)
	v = gPartsMoved
	gMbReg(4) = v Mod 65536
	gMbReg(5) = Int(v / 65536)
	v = gLastErr
	gMbReg(6) = v
	If v = 0 Then
		eidx = 0
	ElseIf v = 8002 Then
		eidx = 1
	ElseIf v = 8003 Then
		eidx = 2
	ElseIf v = 8005 Then
		eidx = 3
	ElseIf v = 8006 Then
		eidx = 4
	ElseIf v = 8008 Then
		eidx = 5
	Else
		eidx = 6
	EndIf
	gMbReg(7) = eidx
	If MbWriteRegs(350, 8) = 0 Then Exit Function
	' LW-360 heartbeat for the panel watchdog
	gMbBeat = gMbBeat + 1
	If gMbBeat > 9999 Then gMbBeat = 1
	gMbReg(0) = gMbBeat
	If MbWriteRegs(360, 1) = 0 Then Exit Function

	' towers: layers placed, status, summary, texts, lamps
	busy = mD(54)
	sc = mD(55)
	sl = mD(56)
	For i = 0 To 3
		mSm(i) = 0
	Next i
	For c = 0 To 3
		mCl(c) = mD(28 + c)
		ln = 0
		For j = 0 To 4
			If mD(8 + c * 5 + j) <> 0 Then ln = ln + 1
		Next j
		lay = mCl(c)
		s = 0
		If ln > 0 Then
			If mD(3) = 0 Then
				s = 1
			ElseIf mD(3) = 1 Then
				If lay >= ln Then
					s = 3
				ElseIf lay > 0 Then
					s = 5
				Else
					s = 1
				EndIf
				If busy = 1 And sc = c Then s = 5
			ElseIf mD(3) = 2 Then
				s = 3
			ElseIf mD(3) = 3 Then
				If lay = 0 Then
					s = 2
				ElseIf lay < ln Then
					s = 4
				Else
					s = 3
				EndIf
				If busy = 1 And sc = c Then s = 4
			Else
				s = 2
			EndIf
			mSm(0) = mSm(0) + 1
			mSm(3) = mSm(3) + ln
			pp = lay
			If pp > ln Then pp = ln
			If s = 2 Then pp = 0
			mSm(2) = mSm(2) + pp
			If s = 3 Then mSm(1) = mSm(1) + 1
		EndIf
		mStt(c) = s
		' text "TW1 TBTBT 3/5" or "TW2 OFF" (16 characters = 8 words)
		t$ = "TW" + LTrim$(Str$(c + 1)) + " "
		If ln = 0 Then
			t$ = t$ + "OFF"
		Else
			For j = 0 To ln - 1
				If mD(8 + c * 5 + j) = 1 Then
					t$ = t$ + "T"
				Else
					t$ = t$ + "B"
				EndIf
			Next j
			t$ = t$ + " " + LTrim$(Str$(lay)) + "/" + LTrim$(Str$(ln))
		EndIf
		gMbStage = 53
		MbText(t$, 20 + 8 * c, 8)
		gMbStage = 54
		' lamps of the tower: 0 none, 1 T planned, 2 B planned, 3 T, 4 B, 5 moving
		For j = 0 To 5
			k = c * 6 + j
			mTw(k) = 0
			If j < 5 Then
				r = mD(8 + c * 5 + j)
				If r <> 0 Then
					If j < lay Then
						mTw(k) = r + 2
					Else
						mTw(k) = r
					EndIf
					If busy = 1 And c = sc And j = sl Then mTw(k) = 5
				EndIf
			EndIf
		Next j
	Next c
	' LW-380..383 layers, LW-390..393 status, LW-394..397 summary (one block 380..397)
	For i = 0 To 17
		gMbReg(i) = 0
	Next i
	For c = 0 To 3
		gMbReg(c) = mCl(c)
		gMbReg(10 + c) = mStt(c)
		gMbReg(14 + c) = mSm(c)
	Next c
	If MbWriteRegs(380, 4) = 0 Then Exit Function
	For i = 0 To 7
		gMbReg(i) = gMbReg(10 + i)
	Next i
	If MbWriteRegs(390, 8) = 0 Then Exit Function
	' LW-440..471 tower texts (built above in gMbReg(20..51))
	For i = 0 To 31
		gMbReg(i) = gMbReg(20 + i)
	Next i
	If MbWriteRegs(440, 32) = 0 Then Exit Function
	' LW-500..523 tower lamps
	For i = 0 To 23
		gMbReg(i) = mTw(i)
	Next i
	If MbWriteRegs(500, 24) = 0 Then Exit Function
	' LW-370..375 lamps of the active corner, LW-376 its index
	act = 0
	If busy = 1 Then
		act = sc
	Else
		For c = 0 To 3
			If mCl(c) > 0 Then act = c
		Next c
	EndIf
	If act > 3 Then act = 3
	For j = 0 To 5
		gMbReg(j) = mTw(act * 6 + j)
	Next j
	gMbReg(6) = act
	If MbWriteRegs(370, 7) = 0 Then Exit Function
	' LB-200..204: COMM, towers may be changed, may be disassembled,
	' auto-disassemble, disassembly to the infeeds
	gMbBit(0) = 1
	gMbBit(1) = 0
	If mD(1) = 0 And mD(3) = 0 Then gMbBit(1) = 1
	gMbBit(2) = 0
	If mD(1) = 0 And mD(3) = 2 Then gMbBit(2) = 1
	gMbBit(3) = mD(63)
	gMbBit(4) = mD(64)
	gMbBit(5) = merr
	If MbWriteCoils(200, 6) = 0 Then Exit Function
	MbCycle = 1
Fend
#endif
