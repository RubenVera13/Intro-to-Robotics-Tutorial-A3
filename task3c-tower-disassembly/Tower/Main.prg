'==============================================================
' Task 3 (variant C) - Tower build and disassembly
' The operator types a tower recipe on the PC HMI (command SEQ), for
' example BTBTBT = block, token, block, token, block, token, bottom
' part first. The robot:
'   1. BUILD: takes each part from its infeed stack (Infeed_Token /
'      Infeed_Block, top level first) and stacks it on Stack_Base in
'      the order of the recipe (final Task 2 motion, no alignment),
'   2. DISASSEMBLE: takes the tower apart from the top down (reverse
'      order), aligns each part in its fixture and places it in the
'      next vacant pocket of its tray column (final Task 1 motion).
' Status memory ("use memory to save status", W13 brief):
'   - Every committed step (part on the tower, part in the tray) is
'     written to Global Preserve variables: job phase, tower height,
'     parts left in each infeed, tray pockets, recipe, step-in-progress
'     flag, cycle and part counters, last error. They survive a STOP,
'     a fault, an E-stop and a controller power cut.
'   - After an interruption the program knows the exact layer, tells
'     the operator which single part to put back, and continues with
'     the next START without repeating or skipping a part.
'   - The cycle counter and the part counter survive RESET; only the
'     HMI command CLEARCOUNT (or main3) sets them to zero.
'   - Mirror in memory bits for the I/O Monitor: tower layers, tray
'     pockets, request and state bits.
' Operator interface (same I/O box, buzzer and HMI layer as the
' sorting project, electrical/README.md):
'   AUTO   = one START builds the tower and takes it apart.
'   MANUAL = Power Low, one part per START (build and disassembly).
'   STOP   = stop after the current part; START continues.
'   RESET  = idle: new job (cell cleared, infeeds refilled, tray
'            emptied; counters kept). Fault: acknowledge.
'   The emergency stop remains the hardware E-stop circuit.
' The cell has NO vacuum sensor: the gripper runs open-loop with the
' lab-proven timings (VAC_SETTLE 0.8 s).
' Controller software: Epson RC+ 5.4.7 (SPEL+)
'
' Entry points (Run Window):
'   main   operator program (job state machine)
'   main1  reach check: no parts, Power Low, visits the highest and
'          farthest positions. Run once after re-teaching points.
'   main2  new job from the Run window (same as RESET while idle)
'   main3  clear EVERYTHING: job, recipe, counters (first use only)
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
#define N_TOKENS 3
#define N_BLOCKS 3
' Part thickness (mm)
#define TOKEN_H 6
#define BLOCK_H 6
' Infeed pick depth below the nominal level (final Task 2: -0.5 mm)
#define INFEED_PICK_DZ -0.5

' ---- Tower (final Task 2 values)
' Point of the tower base. Taught in the lab for Task 2 (Stack_Base).
' Copy the lab Points.pts that contains Stack_Base into this folder.
' TOWER_ON_TRAY (optional): Stack_Base has the coordinates of Tray_Token
' (token pocket 0). Token pocket 0 then holds the tower and
' is never used for a token, and block pocket 2 (28.9 mm from the tower
' axis) is kept free so a block cannot touch the tower. Both stay marked
' occupied (X) in the tray status: max 2 tokens + 2 blocks per recipe.
' Off: on 2026-12-19 Stack_Base was taught as its own point (Rubén).
' #define TOWER_ON_TRAY
#ifdef TOWER_ON_TRAY
#define RES_TOKENS 1
#define RES_BLOCKS 1
#else
#define RES_TOKENS 0
#define RES_BLOCKS 0
#endif
' (No macro for it: SPEL+ names are case-insensitive, so
' "#define STACK_BASE Stack_Base" is a circular macro reference.)
' Slow final approach distance above the tower top (mm)
#define STACK_APPROACH 15
' Linear speed of the final approach and of the tower pick (mm/s)
#define STACK_SPEEDS 50
' Release this far above the computed tower top (mm, Task 2: 1.5)
#define RELEASE_GAP 1.5
' Pick depth below the computed top of a tower part (mm, Task 1: -1)
#define TOWER_PICK_DZ -1.0
' Maximum number of layers. The disassembled parts go to the tray,
' which has 3 token + 3 block pockets, so 6 is the limit.
#define MAX_LAYERS 6
' Default recipe, bottom part first (B = block, T = token). A block at
' the bottom gives the most stable base (Task 2). The HMI changes it
' with SEQ while the tower is empty; the last recipe is preserved.
#ifdef TOWER_ON_TRAY
#define TOWER_SEQ "BTBT"
#else
#define TOWER_SEQ "BTBTBT"
#endif
' Seconds the finished tower is shown in AUTO before disassembly
#define SHOW_TIME 3.0
' Uncomment to stop in AUTO when the tower is complete: the next START
' then starts the disassembly (useful to present the tower).
' #define PAUSE_WHEN_BUILT
' Align the part in its fixture before stacking it. Off = final Task 2
' (stacked straight from the infeed, 20 parts without a drop).
' #define ALIGN_ON_BUILD
' Align the part in its fixture before placing it in the tray. On =
' final Task 1 chain (fixture -> tray), so the part fits the pocket.
#define ALIGN_ON_DISASSEMBLY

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
' Uncomment when the box is connected. Without the I/O box and without
' the HMI, main runs the job once (build + disassembly) and ends.
' IMPORTANT: Setup > Controller > Configuration > Control Device must be
' "PC" for this program (with "Remote I/O" the controller itself reacts
' to these inputs).
#define USE_IO_BOX
' Input bits (course wiring, VERIFY in the I/O Monitor)
#define BTN_START 0
#define BTN_STOP 4
#define BTN_AUTO 5
#define BTN_MANUAL 6
#define BTN_RESET 7
' Input level of STOP while it is pressed (1 = normally open button)
#define STOP_PRESSED 1
' Buzzer of the I/O box (yellow wire). PLACEHOLDER output bit.
#define USE_BUZZER
#define BUZZER_OUT 9
' Optional pressure switch on the compressed-air supply (1 = air OK)
' #define USE_AIR_SWITCH
#define AIR_OK_IN 16
' Optional external stack light. PLACEHOLDERS: output bits
' #define USE_LAMPS
#define LAMP_GREEN 10
#define LAMP_YELLOW 11
#define LAMP_RED 12

' ---- PC HMI over TCP/IP (electrical/hmi-tower/) or Weintek touch panel
' (electrical/hmi-weintek/; Host = panel address). One client at a time.
' Uncomment to start the HMI server task. Configure port #201 first:
' Setup > System Configuration > Controller > TCP/IP, port 201:
' Host = PC address, Port = 2001, Terminator = CRLF, Server mode.
' Lab 2026-12-19: Weintek panel at 192.168.50.2.
#define USE_HMI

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
' Tower layers (1 = part on the tower): layer 0 = bit 24 ... layer 5 = bit 29
#define MEM_TOWER 24

' ---- User error numbers (texts also in electrical/hmi-tower/)
' 8002 tray column full, 8003 compressed air lost, 8005 infeed empty,
' 8006 recipe not valid, 8008 status memory not consistent
' Marker written once the preserved status has been initialised
#define INIT_MARK 4242

' ---- Status kept by the controller across power-off
' (bClearGlobalPreserves=False in Tower.sprj)
Global Preserve Integer gInit
Global Preserve Integer gJobPhase, gLayers, gTokLeft, gBlkLeft
Global Preserve Integer gSeqLen
Global Preserve Integer gSeqCode(5)
Global Preserve Integer gTraySave(5)
Global Preserve Integer gStepBusy, gStepPhase, gStepLayer
Global Preserve Integer gLastErr
' Counters as Long (Integer is 16-bit in SPEL+)
Global Preserve Long gCycles, gPartsMoved

' ---- Run-time variables
Global Integer gState
Global Integer gBeeps
Global String gSeq$
Global String gPanel$
Global Double TravelZ

Function main
	OnErr GoTo Fault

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

	If gInit <> INIT_MARK Then FactoryInit
	BuildSeqText
	RestoreMemoryBits
	UpdateTravelZ

#ifdef SUPERVISOR
	Xqt IoTask
#endif
#ifdef USE_HMI
	Xqt HmiServer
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
	' the tower after a power cut), then go to the safe position
	RiseToTravel
	Go Retract_Safe

CycleLoop:
	Do
#ifdef SUPERVISOR
		WaitForStart
#endif
		RunJob
#ifndef SUPERVISOR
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
' Runs parts until the job is done, STOP is requested, or (MANUAL) the
' operator ends it. Every step is committed to preserved memory.
Function RunJob
	Boolean isFirst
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
		chk = CheckSeq(gSeq$)
		If chk <> 0 Then
			Print "ERROR: recipe ", gSeq$, " not valid"
			PrintSeqErr(chk)
			Error 8006
		EndIf
		gLayers = 0
		gJobPhase = PH_BUILD
		Print "Job start: building tower ", gSeq$, " (bottom first)"
	EndIf

	UpdateTravelZ
	RiseToTravel
	gState = ST_RUN
	MemOn MEM_RUNNING
	isFirst = True

	Do
		If gJobPhase = PH_DONE Then Exit Do
		If gJobPhase = PH_BUILT Then
			If Not isFirst Then
				' The tower was completed in this run
#ifdef PAUSE_WHEN_BUILT
				If MemSw(MEM_MODE_AUTO) = 1 Then
					Print "Tower complete. START = take it apart."
					gBeeps = 1
					Exit Do
				EndIf
#endif
				If MemSw(MEM_MODE_AUTO) = 1 Then Wait SHOW_TIME
			EndIf
			gJobPhase = PH_DISASM
			Print "Disassembly: top part first"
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
	If gJobPhase = PH_DONE Then
		Print "===== Task 3 tower report ====="
		Print "Recipe              : ", gSeq$
		Print "Completed cycles    : ", gCycles
		Print "Parts moved (total) : ", gPartsMoved
		PrintTray
		Print "==============================="
		gBeeps = 1
	Else
		PrintJob
	EndIf
Fend

' One part from its infeed onto the tower.
Function BuildStep
	Integer layer, kind

	layer = gLayers
	kind = gSeqCode(layer)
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
	gStepLayer = layer
	gStepBusy = 1

	If kind = PART_BLOCK Then
		Print "Build layer ", layer, ": BLOCK from infeed level ", gBlkLeft - 1
		PickBlock(gBlkLeft - 1)
#ifdef ALIGN_ON_BUILD
		AlignBlock
#endif
		PlaceOnTower(layer, PART_BLOCK)
		gBlkLeft = gBlkLeft - 1
	Else
		Print "Build layer ", layer, ": TOKEN from infeed level ", gTokLeft - 1
		PickToken(gTokLeft - 1)
#ifdef ALIGN_ON_BUILD
		AlignToken
#endif
		PlaceOnTower(layer, PART_TOKEN)
		gTokLeft = gTokLeft - 1
	EndIf

	' Commit
	gLayers = layer + 1
	MemOn MEM_TOWER + layer
	gPartsMoved = gPartsMoved + 1
	gStepBusy = 0
	If gLayers >= gSeqLen Then
		gJobPhase = PH_BUILT
		Print "Tower complete: ", gLayers, " layers, ", TowerZ(gLayers), " mm"
	EndIf
Fend

' Top part of the tower into the next vacant pocket of its tray column.
Function DisassembleStep
	Integer layer, kind, slot

	layer = gLayers - 1
	kind = gSeqCode(layer)
	If kind = PART_BLOCK Then
		slot = FreeSlot(MEM_BLOCK, "block")
	Else
		slot = FreeSlot(MEM_TOKEN, "token")
	EndIf
	' From here until the commit a part is in transfer
	gStepPhase = PH_DISASM
	gStepLayer = layer
	gStepBusy = 1

	If kind = PART_BLOCK Then
		Print "Remove layer ", layer, ": BLOCK to tray slot ", slot
		PickFromTower(layer, PART_BLOCK)
#ifdef ALIGN_ON_DISASSEMBLY
		AlignBlock
#endif
		PlaceBlock(slot)
		SetSlot(MEM_BLOCK, slot, 1)
	Else
		Print "Remove layer ", layer, ": TOKEN to tray slot ", slot
		PickFromTower(layer, PART_TOKEN)
#ifdef ALIGN_ON_DISASSEMBLY
		AlignToken
#endif
		PlaceToken(slot)
		SetSlot(MEM_TOKEN, slot, 1)
	EndIf

	' Commit
	gLayers = layer
	MemOff MEM_TOWER + layer
	gPartsMoved = gPartsMoved + 1
	gStepBusy = 0
	If gLayers = 0 Then
		gJobPhase = PH_DONE
		gCycles = gCycles + 1
	EndIf
Fend

'---------------- Status memory ----------------
' First use of the controller with this program: empty job, default
' recipe, counters at zero.
Function FactoryInit
	Print "First start: initialising the preserved status"
	gCycles = 0
	gPartsMoved = 0
	SetSeq(TOWER_SEQ)
	ResetJob
	gInit = INIT_MARK
Fend

' New job: the operator has removed any tower, emptied the tray and
' refilled both infeeds. Recipe and counters are kept.
Function ResetJob
	Integer i
	gJobPhase = PH_EMPTY
	gLayers = 0
	gTokLeft = N_TOKENS
	gBlkLeft = N_BLOCKS
	gStepBusy = 0
	gLastErr = 0
	For i = 0 To MAX_LAYERS - 1
		MemOff MEM_TOWER + i
	Next i
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, 0)
		SetSlot(MEM_BLOCK, i, 0)
	Next i
#ifdef TOWER_ON_TRAY
	' Reserved pockets (see TOWER_ON_TRAY): tower base and its neighbour
	SetSlot(MEM_TOKEN, 0, 1)
	SetSlot(MEM_BLOCK, TRAY_SLOTS - 1, 1)
#endif
	Print "New job: tower empty, infeeds full (", N_TOKENS, " T / ", N_BLOCKS, " B), tray empty"
Fend

' Stores a recipe (already checked) in the preserved codes.
Function SetSeq(seq$ As String)
	Integer i
	String c$
	gSeqLen = Len(seq$)
	If gSeqLen > MAX_LAYERS Then gSeqLen = MAX_LAYERS
	For i = 0 To MAX_LAYERS - 1
		gSeqCode(i) = 0
	Next i
	For i = 1 To gSeqLen
		c$ = UCase$(Mid$(seq$, i, 1))
		If c$ = "B" Then
			gSeqCode(i - 1) = PART_BLOCK
		Else
			gSeqCode(i - 1) = PART_TOKEN
		EndIf
	Next i
	BuildSeqText
Fend

' Rebuilds gSeq$ (display text) from the preserved codes.
Function BuildSeqText
	Integer i
	gSeq$ = ""
	If gSeqLen < 1 Then Exit Function
	For i = 0 To gSeqLen - 1
		If gSeqCode(i) = PART_BLOCK Then
			gSeq$ = gSeq$ + "B"
		Else
			gSeq$ = gSeq$ + "T"
		EndIf
	Next i
Fend

' Checks a recipe against the cell. 0 = valid, otherwise a reason code.
Function CheckSeq(seq$ As String) As Integer
	Integer i, nT, nB
	String c$
	If Len(seq$) < 1 Or Len(seq$) > MAX_LAYERS Then
		CheckSeq = 1
		Exit Function
	EndIf
	nT = 0
	nB = 0
	For i = 1 To Len(seq$)
		c$ = UCase$(Mid$(seq$, i, 1))
		If c$ = "B" Then
			nB = nB + 1
		ElseIf c$ = "T" Then
			nT = nT + 1
		Else
			CheckSeq = 2
			Exit Function
		EndIf
	Next i
	If nT > gTokLeft Or nT > FreeCount(MEM_TOKEN) Then
		CheckSeq = 3
		Exit Function
	EndIf
	If nB > gBlkLeft Or nB > FreeCount(MEM_BLOCK) Then
		CheckSeq = 4
		Exit Function
	EndIf
	CheckSeq = 0
Fend

Function PrintSeqErr(code As Integer)
	If code = 1 Then
		Print "Recipe length must be 1 to ", MAX_LAYERS
	ElseIf code = 2 Then
		Print "Recipe may contain only B and T"
	ElseIf code = 3 Then
		Print "Recipe needs more tokens than the infeed or the tray allow"
	ElseIf code = 4 Then
		Print "Recipe needs more blocks than the infeed or the tray allow"
	EndIf
Fend

' Rebuilds the memory bits (I/O Monitor, HMI) from preserved memory.
Function RestoreMemoryBits
	Integer i
	For i = 0 To MAX_LAYERS - 1
		If i < gLayers Then
			MemOn MEM_TOWER + i
		Else
			MemOff MEM_TOWER + i
		EndIf
	Next i
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, gTraySave(i))
		SetSlot(MEM_BLOCK, i, gTraySave(TRAY_SLOTS + i))
	Next i
Fend

' Tells the operator which single part to put back after an
' interruption. The interrupted step was not committed, so restoring
' that part returns the cell to the saved status exactly.
Function PrintRestoreHint
	String k$
	If gSeqCode(gStepLayer) = PART_BLOCK Then k$ = "BLOCK" Else k$ = "TOKEN"
	If gStepPhase = PH_BUILD Then
		Print "Interrupted: building layer ", gStepLayer, " (", k$, ")."
		Print "Put that ", k$, " back on top of its infeed stack, wherever it is now"
		Print "(on the nozzle, fallen, or already on the tower). Tower must have ", gStepLayer, " parts."
	Else
		Print "Interrupted: removing layer ", gStepLayer, " (", k$, ")."
		Print "Put that ", k$, " back on top of the tower, wherever it is now"
		Print "(on the nozzle, fallen, in the fixture or in the tray). Tower must have ", gStepLayer + 1, " parts."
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
	Print "Job: phase ", p$, ", recipe ", gSeq$, ", tower ", gLayers, "/", gSeqLen, " layers"
	Print "     infeed left ", gTokLeft, " T / ", gBlkLeft, " B, cycles ", gCycles, ", parts moved ", gPartsMoved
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
	Integer i, nT, nB, bad
	bad = 0
	If gSeqLen < 1 Or gSeqLen > MAX_LAYERS Then bad = 1
	If gLayers < 0 Or gLayers > gSeqLen Then bad = 1
	If gTokLeft < 0 Or gTokLeft > N_TOKENS Then bad = 1
	If gBlkLeft < 0 Or gBlkLeft > N_BLOCKS Then bad = 1
	If gJobPhase < PH_EMPTY Or gJobPhase > PH_DONE Then bad = 1
	If bad = 0 And gJobPhase <> PH_EMPTY Then
		' Parts taken from the infeeds = parts on the tower + parts in the tray
		nT = 0
		nB = 0
		If gLayers > 0 Then
			For i = 0 To gLayers - 1
				If gSeqCode(i) = PART_BLOCK Then nB = nB + 1 Else nT = nT + 1
			Next i
		EndIf
		If N_TOKENS - gTokLeft <> nT + TRAY_SLOTS - FreeCount(MEM_TOKEN) - RES_TOKENS Then bad = 1
		If N_BLOCKS - gBlkLeft <> nB + TRAY_SLOTS - FreeCount(MEM_BLOCK) - RES_BLOCKS Then bad = 1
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
			Print "READY. Recipe ", gSeq$, ". START = build, RESET = new job"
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
		Print "MANUAL: START = next part (", gLayers, " layers on the tower), STOP = end"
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
' Height of the tower top above Stack_Base with n layers (mm).
Function TowerZ(n As Integer) As Double
	Integer i, m
	Double z
	z = 0
	m = n
	If m > MAX_LAYERS Then m = MAX_LAYERS
	If m > 0 Then
		For i = 0 To m - 1
			If gSeqCode(i) = PART_BLOCK Then z = z + BLOCK_H Else z = z + TOKEN_H
		Next i
	EndIf
	TowerZ = z
Fend

' All transfers cross at TravelZ: CLEAR_Z above the highest object
' (full infeeds, finished tower, fixtures, tray).
Function UpdateTravelZ
	Double topZ
	topZ = CZ(Stack_Base) + TowerZ(gSeqLen)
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

'---------------- Tower (final Task 2 place, mirrored for the pick) ----------------
' Tokens use the U of Stack_Base, blocks the U of Align_Block, as in
' the final Task 2. Picking a block back at the same U returns it to
' the fixture with the same orientation as in Task 1.
Function PlaceOnTower(layer As Integer, kind As Integer)
	Double z, u
	z = TowerZ(layer)
	If kind = PART_BLOCK Then u = CU(Align_Block) Else u = CU(Stack_Base)
	RiseToTravel
	Go Stack_Base :U(u) :Z(TravelZ)
	Move Stack_Base :U(u) +Z(z + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Stack_Base :U(u) +Z(z + RELEASE_GAP)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Stack_Base :U(u) +Z(z + STACK_APPROACH)
	RestoreSpeedS
Fend

Function PickFromTower(layer As Integer, kind As Integer)
	Double z, u
	z = TowerZ(layer)
	If kind = PART_BLOCK Then u = CU(Align_Block) Else u = CU(Stack_Base)
	RiseToTravel
	Go Stack_Base :U(u) :Z(TravelZ)
	Move Stack_Base :U(u) +Z(z + STACK_APPROACH)
	SpeedS STACK_SPEEDS
	Move Stack_Base :U(u) +Z(z + TOWER_PICK_DZ)
	On VAC_OUT
	Wait VAC_SETTLE
	Move Stack_Base :U(u) +Z(z + STACK_APPROACH)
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
' Buzzer: 1 beep = AUTO / job done, 2 beeps = MANUAL / job already
' done, 3 beeps every 2 s = fault or recovery, press RESET.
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

'---------------- PC HMI server task (TCP/IP port #201) ----------------
' One ASCII command per line (CRLF), one reply line each:
'   START | STOP | RESET | AUTO | MANUAL | CLEARCOUNT -> OK <cmd> or ERR <reason>
'   SEQ BTBTBT -> OK SEQ BTBTBT, or ERR BUSY / ERR SEQ_LENGTH /
'                 ERR SEQ_CHAR / ERR SEQ_TOKENS / ERR SEQ_BLOCKS
'   STATUS     -> STATUS STATE=RUN MODE=AUTO PHASE=BUILD LAYERS=2 ...
' Full description: electrical/hmi-tower/PROTOCOL.md
Function HmiServer
	String cmd$
	Integer n
	Boolean opened

	opened = False
	OnErr GoTo NetErr
Reopen:
	If opened Then
		opened = False
		CloseNet #201
	EndIf
	Wait 0.5
	OpenNet #201 As Server
	opened = True
	Print "HMI: waiting for the PC on port #201"
	WaitNet #201
	Print "HMI: PC connected"
	Do
		n = ChkNet(201)
		If n < 0 Then Exit Do
		If n > 0 Then
			Line Input #201, cmd$
			HmiCommand(cmd$)
		EndIf
		Wait 0.02
	Loop
	Print "HMI: PC disconnected (ChkNet = ", n, ")"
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
		Print #201, "OK START"
	ElseIf c$ = "STOP" Then
		MemOn MEM_REQ_STOP
		Print #201, "OK STOP"
	ElseIf c$ = "RESET" Then
		If gState = ST_IDLE Or gState = ST_FAULT Or gState = ST_RECOVER Then
			MemOn MEM_REQ_RESET
			Print #201, "OK RESET"
		Else
			Print #201, "ERR BUSY"
		EndIf
	ElseIf c$ = "AUTO" Or c$ = "MANUAL" Then
		If c$ = "AUTO" Then
			MemOn MEM_MODE_AUTO
			gBeeps = 1
		Else
			MemOff MEM_MODE_AUTO
			gBeeps = 2
		EndIf
		Print #201, "OK ", c$
	ElseIf c$ = "CLEARCOUNT" Then
		If gState = ST_IDLE Then
			gCycles = 0
			gPartsMoved = 0
			Print "HMI: counters cleared"
			Print #201, "OK CLEARCOUNT"
		Else
			Print #201, "ERR BUSY"
		EndIf
	ElseIf Left$(c$, 4) = "SEQ " Then
		HmiSetSequence(LTrim$(RTrim$(Mid$(c$, 5, 99))))
	ElseIf c$ = "STATUS" Then
		HmiStatus
	ElseIf c$ = "PANEL" Then
		HmiPanel
	ElseIf c$ = "" Then
		' ignore empty lines
	Else
		Print #201, "ERR UNKNOWN_COMMAND"
	EndIf
Fend

' SEQ <recipe>: accepted only while idle with an empty tower.
Function HmiSetSequence(seq$ As String)
	Integer chk
	If gState <> ST_IDLE Or gJobPhase <> PH_EMPTY Then
		Print #201, "ERR BUSY"
		Exit Function
	EndIf
	chk = CheckSeq(seq$)
	If chk = 1 Then
		Print #201, "ERR SEQ_LENGTH"
	ElseIf chk = 2 Then
		Print #201, "ERR SEQ_CHAR"
	ElseIf chk = 3 Then
		Print #201, "ERR SEQ_TOKENS"
	ElseIf chk = 4 Then
		Print #201, "ERR SEQ_BLOCKS"
	Else
		SetSeq(seq$)
		UpdateTravelZ
		Print "HMI: recipe set to ", gSeq$
		Print #201, "OK SEQ ", gSeq$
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
	s$ = s$ + " ERR=" + LTrim$(Str$(gLastErr))
#ifdef USE_AIR_SWITCH
	s$ = s$ + " AIR=" + LTrim$(Str$(Sw(AIR_OK_IN)))
#else
	s$ = s$ + " AIR=NA"
#endif
	Print #201, s$
Fend

' PANEL: the same status as STATUS, as one fixed-width line of digits for
' a touch panel (Weintek Free Protocol macro, electrical/hmi-weintek/).
' Character positions (0 = the leading P), see hmi-weintek/PANEL_PROTOCOL.md:
'  1 state  2 mode  3 phase  4 layers  5 recipe length  6-11 recipe codes
'  (0 none, 1 token, 2 block)  12-13 tokens left  14-15 blocks left
'  16-18 token pockets  19-21 block pockets (1 occupied)  22-26 cycles
'  27-31 parts  32 stop request  33 fault  34 busy  35 layer in transfer
'  36-40 last error  41 air (0, 1, 2 = no switch)
Function HmiPanel
	Integer i, st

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
	PanelNum(gLayers, 1)
	PanelNum(gSeqLen, 1)
	For i = 0 To MAX_LAYERS - 1
		If i < gSeqLen Then
			PanelNum(gSeqCode(i), 1)
		Else
			PanelNum(0, 1)
		EndIf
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
	PanelNum(gStepLayer, 1)
	PanelNum(gLastErr, 5)
#ifdef USE_AIR_SWITCH
	PanelNum(Sw(AIR_OK_IN), 1)
#else
	PanelNum(2, 1)
#endif
	Print #201, gPanel$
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
' No part on the nozzle. Visits the travel plane over every station,
' the top approach over the finished tower and every tray pocket, at
' Power Low. On an "out of range" error lower CLEAR_Z or move
' Stack_Base closer to the robot (farthest lab point so far: 556.9 mm).
Function main1
	Integer i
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
	Print "Reach check: tower ", TowerZ(gSeqLen), " mm, travel plane Z ", TravelZ

	RiseToTravel
	Go Retract_Safe
	Go Infeed_Token :Z(TravelZ)
	Go Infeed_Block :Z(TravelZ)
	Go Align_Token :Z(TravelZ)
	Go Align_Block :U(CU(Infeed_Block)) :Z(TravelZ)
	Go Stack_Base :Z(TravelZ)
	Go Stack_Base :U(CU(Align_Block)) :Z(TravelZ)
	Move Stack_Base :U(CU(Align_Block)) +Z(TowerZ(gSeqLen) + STACK_APPROACH)
	Move Stack_Base :U(CU(Align_Block)) :Z(TravelZ)
	For i = 0 To TRAY_SLOTS - 1
		Go Tray_Token +X(TOKEN_PITCH_X * i) +Y(TOKEN_PITCH_Y * i) :Z(TravelZ)
		Go Tray_Block +X(BLOCK_PITCH_X * i) +Y(BLOCK_PITCH_Y * i) +U(BLOCK_PLACE_DU) :Z(TravelZ)
	Next i
	Go Retract_Safe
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

' main3: clear everything, including the counters and the recipe.
Function main3
	FactoryInit
	PrintJob
Fend
