'==============================================================
' Task 0 simulation copy of Task 3 (variant B) - Sorting by type
' Tokens and blocks are loaded together, in any order, in ONE mixed
' infeed stack. For every part, from the top of the stack down, the
' robot:
'   1. identifies the part from the loading order declared by the
'      operator (PART_SEQ, or the HMI command SEQ). This is the default
'      (ID_BY_SEQUENCE): with the official part drawings (token D20,
'      block 20 x 24 mm with R4 corners and a 1 mm chamfer) the token
'      fits inside the block outline, so no vacuum touch can tell them
'      apart (mechanical/drawings/probe_check.txt). The vacuum "corner
'      probe" is kept as an option for parts that differ more.
'   2. picks the part at its centre (with one retry, as in Task 3); the
'      vacuum sensor confirms the pick, so an empty level is detected,
'   3. aligns it in the matching fixture (Align_Token / Align_Block),
'   4. places it in the next VACANT slot of the matching tray row
'      (Tray_Token / Tray_Block).
' Tray status (occupied / vacant) is kept in robot memory bits, so it
' survives between runs, and is mirrored in Global Preserve variables,
' so it also survives a controller power cut. At start the tray can be
' scanned with the vacuum sensor (SCAN_TRAY).
' At the end a run report and a tray map are printed.
'
' Electrical / HMI layer (electrical/README.md in the repository):
'   - The lab's operator I/O box (W6/W7 slides): green START, red STOP,
'     orange RESET, blue AUTO, white MANUAL, and a buzzer (USE_IO_BOX,
'     USE_BUZZER). Wired to the standard I/O connector as in the course.
'   - Optional external stack light green / yellow / red (USE_LAMPS)
'   - Optional compressed-air pressure switch (USE_AIR_SWITCH)
'   - PC HMI over TCP/IP, port #201 (USE_HMI, electrical/hmi/)
'   AUTO   = the whole feeder is processed after one START.
'   MANUAL = step mode at Power Low: one START per feeder level.
'   STOP   = cycle stop after the current part (tray status kept).
'   RESET  = when idle: clear the tray status (tray emptied);
'            after a fault: acknowledge the fault.
'   The emergency stop remains the hardware E-stop circuit.
' Controller software: Epson RC+ 5.4.7 (SPEL+)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define TOOL_NOZZLE 1
' Output bit that switches the vacuum on/off
#define VAC_OUT 8
' PLACEHOLDER: input bit of the vacuum pressure sensor (1 = part held)
#define VAC_IN 13
' Seconds to wait after switching vacuum (0.8 s as validated in the lab
' on 2026-12-10 for Tasks 1 and 2)
#define VAC_SETTLE 0.8
' Seconds to wait for the sensor to confirm a part
#define VAC_TIMEOUT 1.0
' Pick slightly below the nominal level so the nozzle seals on the part
' (mm, negative = lower). Lab 2026-12-10: Task 2 (tall stack) -0.5,
' Task 1 -1.
#define PICK_DZ -0.5
' Z offset of the retry pick (mm, negative = lower)
#define RETRY_DZ -1.0
' Uncomment to run in the RC+ simulator, where the sensor input never
' turns on (every pick then counts as successful). Keep ID_BY_SEQUENCE
' defined in the simulator.
#define SIM_NO_SENSOR

' ---- Mixed infeed
' Point of the BOTTOM part of the mixed stack. Default: Infeed_Block.
' To use another magazine: teach a new point labelled Infeed_Mixed in
' Robot Manager and replace Infeed_Block below with Infeed_Mixed.
#define INFEED_MIXED Infeed_Block
' Number of levels in the mixed stack (levels 0..N-1, 0 = bottom)
#define N_LEVELS 6
' Part thickness (mm). Tokens and blocks must have the SAME thickness,
' otherwise the level heights of a mixed stack are not predictable.
#define PART_H 6.0

' ---- Corner probe (identification, used only WITHOUT ID_BY_SEQUENCE)
' Not usable with the official parts (see the header). The block is 20 x 24 mm. The probe point lies just inside one block
' corner, in WORLD coordinates relative to the stack centre (mm).
' PLACEHOLDERS: jog (Tool 1) from INFEED_MIXED to a point with the
' nozzle cup fully on the block, about 0.5 mm from both edges of a
' corner, and enter the X / Y difference here. The point must also be
' OUTSIDE the token: sqrt(DX^2 + DY^2) > token radius + cup radius.
' See README.md, "Optional: vacuum corner probe".
' Default 7.1 / 9.1 mm: worst-case value for a 4 mm cup and 0.4 mm feeder
' clearance (mechanical/drawings/probe_check.txt).
#define PROBE_DX 7.1
#define PROBE_DY 9.1
' Probe two diagonally opposite corners (+DX/+DY and -DX/-DY) and report
' BLOCK only if BOTH seal. A token that floats in the block-sized pocket
' can cover one corner but not both (robust up to about 19 mm token
' diameter). Comment out for the faster single-corner probe.
#define PROBE_TWO_CORNERS
' Extra Z offset of the probe touch-down (mm, 0 = same height as a pick)
#define PROBE_DZ 0.0
' Seconds to wait for vacuum during the probe
#define PROBE_TIMEOUT 0.6

' ---- Identification mode
' Default: the operator declares the loading order. Comment out to try
' the vacuum corner probe instead (only for parts that differ in shape).
#define ID_BY_SEQUENCE
' Default loading order, one character per level, BOTTOM part first
' (B = block, T = token, - = empty level). Length must be N_LEVELS.
' The PC HMI can change it before each cycle (command SEQ BTTBTB).
#define PART_SEQ "BTTBTB"

' ---- Part types (do not change)
#define PART_NONE 0
#define PART_TOKEN 1
#define PART_BLOCK 2

' ---- Trays
' Slots per tray row (the course tray has 3 round + 3 rectangular pockets)
#define TRAY_SLOTS 3
' Robot memory bits holding the tray status (1 = occupied):
' token slots MEM_TOKEN .. MEM_TOKEN+2, block slots MEM_BLOCK .. MEM_BLOCK+2.
' Visible in the I/O Monitor (Memory tab).
#define MEM_TOKEN 0
#define MEM_BLOCK 8
' Scratch point number used for tray probing (not stored in Points.pts)
#define P_PROBE P50
' Scan the tray with the vacuum sensor at start and rebuild the status
' bits (comment out to trust the bits left by the previous run)
' (Simulator: no sensor, so the scan would read every pocket as vacant
' and only cost time. SIM_RESET_TRAY clears the status instead.)
' #define SCAN_TRAY

' ---- Operator I/O box of the lab (I/O map and wiring: electrical/README.md)
' Five push buttons and a buzzer (W6/W7 slides "I/O Box Introduce").
' Uncomment when the box is connected. Without the I/O box and without
' the HMI, main runs ONE cycle at once, as before.
' #define USE_IO_BOX
' Input bits = the course wiring to the remote-control inputs of the
' standard I/O connector (W6/W7 slides "Remote Control" and "I/O Bus").
' VERIFY in the I/O Monitor that each button changes this bit.
' IMPORTANT: Setup > Controller > Configuration > Control Device must be
' "PC" for this program. With "Remote I/O" the controller itself reacts
' to these inputs (green starts main, red stops ALL tasks, orange resets),
' see REMOTE_START below.
#define BTN_START 0
#define BTN_STOP 4
#define BTN_AUTO 5
#define BTN_MANUAL 6
#define BTN_RESET 7
' Input level of STOP while it is pressed (1 = normally open button)
#define STOP_PRESSED 1
' Buzzer of the I/O box (yellow wire). PLACEHOLDER: output bit the yellow
' wire is connected to (VAC_OUT is 8; outputs 0-7 are the remote status
' outputs when Control Device = Remote I/O).
#define USE_BUZZER
#define BUZZER_OUT 9
' Uncomment ONLY if the controller stays in "Remote I/O" mode: the green
' press that started main then also starts the first cycle.
' #define REMOTE_START
' Optional pressure switch on the compressed-air supply (1 = air OK).
' Input 16 (pin 35) is outside the remote-control inputs 0-7.
' #define USE_AIR_SWITCH
#define AIR_OK_IN 16
' Optional external stack light (not part of the lab I/O box).
' PLACEHOLDERS: output bits
' #define USE_LAMPS
#define LAMP_GREEN 10
#define LAMP_YELLOW 11
#define LAMP_RED 12

' ---- PC HMI over TCP/IP (electrical/hmi/)
' Uncomment to start the HMI server task. Configure port #201 first:
' Setup > System Configuration > Controller > TCP/IP, port 201:
' Host = PC address, Port = 2001, Terminator = CRLF, Server mode.
' #define USE_HMI

' ---- Derived switches (do not change)
#ifdef USE_IO_BOX
#define SUPERVISOR
#endif
#ifdef USE_HMI
#ifndef SUPERVISOR
#define SUPERVISOR
#endif
#endif

' ---- Memory bits of the control layer (I/O Monitor > Memory)
' Requests are latched here by the I/O box task and by the HMI task, and
' consumed by main, so a short button press is never missed.
#define MEM_REQ_START 16
#define MEM_REQ_STOP 17
#define MEM_REQ_RESET 18
#define MEM_MODE_AUTO 19
#define MEM_FAULT 20
#define MEM_RUNNING 21

' ---- Cell states (gState)
#define ST_IDLE 0
#define ST_RUN 1
#define ST_STEP 2
#define ST_FAULT 3

' ---- Speeds per mode
#define AUTO_SPEED 30
#define MANUAL_SPEED 10

' ---- Tray slots (same layout and settings as Task 1, run in the lab on
' 2026-12-10). Slot n = Tray_Token / Tray_Block + n * (PITCH_X, PITCH_Y).
' Slot 0 is the taught point. Both rows run along X: token slots toward
' -X (X 487.3, 457.3, 427.3 at Y 153.5), block slots toward +X
' (X 427.0, 457.0, 487.0 at Y 182.4) with the points of 2026-12-10.
' If the tray is moved: re-teach Tray_Token and Tray_Block on slot 0 of
' each row and set the pitch (sign = direction), exactly as in Task 1.
' Token slot spacing in X (mm per slot)
#define TOKEN_PITCH_X -30.0
' Token slot spacing in Y (mm per slot)
#define TOKEN_PITCH_Y 0.0
' Block slot spacing in X (mm per slot)
#define BLOCK_PITCH_X 30.0
' Block slot spacing in Y (mm per slot)
#define BLOCK_PITCH_Y 0.0
' Z offset of the tray scan touch-down (mm, negative = lower). The tray
' points are taught with a part on the nozzle, so at the taught Z the
' nozzle just touches the top of a part already in the slot; go a little
' lower so the cup seals (same idea as PICK_DZ).
#define TRAY_SCAN_DZ -0.5

' ---- Motion
#define CLEAR_Z 50
#define ALIGN_Z 20
' Linear speed (mm/s) and linear acceleration (mm/s2). The low AccelS
' is the Task 2 lab value (2026-12-10): less vibration of the table.
#define NORMAL_SPEEDS 500
#define NORMAL_ACCELS 800
' Linear acceleration during the alignment push (Tasks 1 and 2 lab value,
' so the token does not bounce in the fixture)
#define PUSH_ACCELS 5000

' ---- Simulation switches (Task 0 video). THIS COPY IS FOR THE RC+ SIMULATOR.
' The lab program is in task3b-sorting-by-type/Sorting; do not copy this file to the lab USB.
' Prints step captions and the cycle time in the Run window
#define SIM_VIDEO
' Calls the SimSet lines in SimAttach / SimDetach so that the part objects
' follow the nozzle. Leave commented out until the SimSet syntax has been
' confirmed in the installed RC+ (task0-simulation/layout/layout-spec.md, section 5).
' #define SIM_OBJECTS
' Clears the tray status (memory bits and preserved copy) at start, so the
' run can be repeated for the video
#define SIM_RESET_TRAY

Global String HeldObj$
Global Integer NToken, NBlock, NMissing
Global Integer gState, gLevel
' Number of short buzzer beeps still to play (IoTask)
Global Integer gBeeps
' Loading order in use (PART_SEQ at start, changed by the HMI)
Global String gSeq$
' Kept by the controller across power-off (bClearGlobalPreserves=False):
' tray status copy (0..2 token slots, 3..5 block slots), cycle flag,
' last feeder level handled and last error number.
Global Preserve Integer gTraySave(5)
Global Preserve Integer gInCycle, gLastLevel, gLastErr

Function main
	OnErr GoTo Fault

	Motor On
	ApplyModeSpeed
	Tool TOOL_NOZZLE
	Off VAC_OUT
	MemOff MEM_REQ_START
	MemOff MEM_REQ_STOP
	MemOff MEM_REQ_RESET
	MemOff MEM_FAULT
	MemOff MEM_RUNNING
	' Default mode AUTO; the blue / white buttons or the HMI change it
	MemOn MEM_MODE_AUTO
	gBeeps = 0
	gState = ST_IDLE
	gLevel = -1
	gSeq$ = PART_SEQ

	RestoreTray
	CheckRecovery
#ifdef SIM_RESET_TRAY
	ResetTray
#endif

#ifdef SUPERVISOR
	Xqt IoTask
#endif
#ifdef USE_HMI
	Xqt HmiServer
#endif

	Go Retract_Safe

#ifdef REMOTE_START
	' The green button started main through the controller: run at once
	MemOn MEM_REQ_START
#endif

Supervisor:
	Do
#ifdef SUPERVISOR
		WaitForStart
#endif
		RunCycle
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
#ifdef SUPERVISOR
	Print "Remove any part from the nozzle and the fixtures, then press RESET"
	MemOff MEM_REQ_RESET
	Wait MemSw(MEM_REQ_RESET) = 1
	MemOff MEM_REQ_RESET
	MemOff MEM_FAULT
	gInCycle = 0
	gState = ST_IDLE
	Print "Fault acknowledged. Tray status kept."
	EResume Supervisor
#else
	' No operator interface: stop the program with the original error
	Error gLastErr
#endif
Fend

'---------------- One sorting cycle ----------------
Function RunCycle
	Integer level, kind, slot

	NToken = 0
	NBlock = 0
	NMissing = 0
	MemOff MEM_REQ_STOP
	MemOff MEM_REQ_START
	Motor On
	ApplyModeSpeed
	Tool TOOL_NOZZLE
	Off VAC_OUT
	Go Retract_Safe
	TmReset 0

	gInCycle = 1
	gState = ST_RUN
	MemOn MEM_RUNNING
	SelfCheck

#ifdef SCAN_TRAY
	ScanTray
#endif
	PrintTrayMap
#ifdef ID_BY_SEQUENCE
	Print "Declared loading order (bottom first): ", gSeq$
#endif

	For level = N_LEVELS - 1 To 0 Step -1
		gLevel = level
		gLastLevel = level
		If Not StepPermit(level) Then Exit For
		CheckAir
		kind = IdentifyPart(level)

		If kind = PART_BLOCK Then
			Print "Level ", level, ": BLOCK"
			slot = FreeSlot(MEM_BLOCK, "block")
			If PickPart(level, PART_BLOCK) Then
				AlignBlock
				CheckHeld("after block alignment")
				PlaceBlock(slot)
				SetSlot(MEM_BLOCK, slot, 1)
				NBlock = NBlock + 1
			EndIf
		ElseIf kind = PART_TOKEN Then
			Print "Level ", level, ": TOKEN"
			slot = FreeSlot(MEM_TOKEN, "token")
			If PickPart(level, PART_TOKEN) Then
				AlignToken
				CheckHeld("after token alignment")
				PlaceToken(slot)
				SetSlot(MEM_TOKEN, slot, 1)
				NToken = NToken + 1
			EndIf
		Else
			Print "Level ", level, ": declared empty - skipped"
		EndIf
	Next level

	Go Retract_Safe
	gInCycle = 0
	gLevel = -1
	Print "===== Task 3 sorting report ====="
	Print "Tokens sorted this run : ", NToken
	Print "Blocks sorted this run : ", NBlock
	Print "Empty feeder levels    : ", NMissing
	PrintTrayMap
#ifdef SIM_VIDEO
	Print "Task 3 cycle time: ", Tmr(0), " s"
#endif
	Print "================================="
	gBeeps = 1
	MemOff MEM_RUNNING
	gState = ST_IDLE
Fend

'---------------- Operator control ----------------
' Waits for START. RESET while idle clears the tray status (the operator
' has emptied the tray). Requests come from the I/O box or the HMI.
Function WaitForStart
	gState = ST_IDLE
	MemOff MEM_RUNNING
	Do
		If MemSw(MEM_MODE_AUTO) = 1 Then
			Print "READY (AUTO). START = run the feeder, RESET = clear the tray status"
		Else
			Print "READY (MANUAL). START = first step, RESET = clear the tray status"
		EndIf
		Wait MemSw(MEM_REQ_START) = 1 Or MemSw(MEM_REQ_RESET) = 1
		If MemSw(MEM_REQ_RESET) = 1 Then
			MemOff MEM_REQ_RESET
			ResetTray
			PrintTrayMap
		Else
			MemOff MEM_REQ_START
			Exit Do
		EndIf
	Loop
Fend

' Called before every feeder level. Returns False when the cycle must
' end (STOP requested). In MANUAL mode it waits for START (one step);
' the START that began the cycle already counts as the first step.
Function StepPermit(level As Integer) As Boolean
	ApplyModeSpeed
	If MemSw(MEM_REQ_STOP) = 1 Then
		Print "STOP: cycle stopped before level ", level, " (tray status kept)"
		StepPermit = False
		Exit Function
	EndIf
	If MemSw(MEM_MODE_AUTO) = 0 And level < N_LEVELS - 1 Then
		gState = ST_STEP
		Print "MANUAL: START = process level ", level, ", STOP = end the cycle"
		Wait MemSw(MEM_REQ_START) = 1 Or MemSw(MEM_REQ_STOP) = 1
		If MemSw(MEM_REQ_STOP) = 1 Then
			Print "STOP: cycle stopped before level ", level, " (tray status kept)"
			StepPermit = False
			Exit Function
		EndIf
		MemOff MEM_REQ_START
		gState = ST_RUN
	EndIf
	StepPermit = True
Fend

' AUTO: full power, production speed. MANUAL: Power Low, slow.
Function ApplyModeSpeed
	If MemSw(MEM_MODE_AUTO) = 0 Then
		Power Low
		Speed MANUAL_SPEED
		Accel MANUAL_SPEED, MANUAL_SPEED
	Else
		Power High              ' Use Power Low for the first run after re-teaching points
		Speed AUTO_SPEED
		Accel AUTO_SPEED, AUTO_SPEED
	EndIf
	SpeedS NORMAL_SPEEDS
	AccelS NORMAL_ACCELS
Fend

'---------------- Self-diagnosis and unexpected issues ----------------
' Before each cycle: with the vacuum OFF the sensor must read 0.
' Otherwise a part is stuck on the nozzle or the sensor is faulty.
Function SelfCheck
	Print "Self-check..."
#ifndef SIM_NO_SENSOR
	Off VAC_OUT
	Wait VAC_SETTLE
	If Sw(VAC_IN) = 1 Then
		Print "ERROR: vacuum sensor ON with the vacuum off (part stuck on the nozzle or sensor fault)"
		Error 8004
	EndIf
#endif
	CheckAir
	Print "Self-check OK"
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

' After a power cut, an E-stop or an aborted program the preserved
' cycle flag is still set: warn the operator where the cycle stopped.
Function CheckRecovery
	If gInCycle = 1 Then
		Print "WARNING: the previous cycle was interrupted at feeder level ", gLastLevel
		Print "(power cut, E-stop or program abort). Check the nozzle, the fixtures"
		Print "and the tray before START. The tray status was restored from memory."
		gInCycle = 0
	EndIf
	If gLastErr <> 0 Then
		Print "Last error recorded: ", gLastErr
	EndIf
	PrintTrayMap
Fend

'---------------- I/O box, buzzer and stack light task ----------------
' Runs in parallel with main (Xqt). Latches button presses into memory
' request bits, sets the mode and drives the buzzer (and the optional
' stack light). Buzzer: 1 beep = AUTO selected or cycle finished,
' 2 beeps = MANUAL selected, 3 beeps every 2 s = fault, press RESET.
' Stack light: yellow = ready (blinking in MANUAL), green = running
' (blinking: MANUAL, waiting for START), green + yellow = stop requested,
' red blinking = fault.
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
	' Lamp test at start-up (self-diagnosis of the outputs)
	On LAMP_GREEN
	On LAMP_YELLOW
	On LAMP_RED
	Wait 1.0
	Off LAMP_GREEN
	Off LAMP_YELLOW
	Off LAMP_RED
#endif
	' Buzzer test at start-up
	gBeeps = 1
	Do
		tick = tick + 1
		If tick >= 20 Then tick = 0
		If tick < 10 Then blink = 1 Else blink = 0

#ifdef USE_IO_BOX
		' Rising edges of START, RESET, AUTO and MANUAL
		If Sw(BTN_START) = 1 Then
			If prevStart = 0 Then MemOn MEM_REQ_START
			prevStart = 1
		Else
			prevStart = 0
		EndIf
		If Sw(BTN_RESET) = 1 Then
			If prevReset = 0 Then MemOn MEM_REQ_RESET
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
		' STOP is level-triggered (a held button keeps stopping)
		If Sw(BTN_STOP) = STOP_PRESSED Then MemOn MEM_REQ_STOP
#endif

		' Fault: 3 beeps every 2 s until RESET
		If gState = ST_FAULT Then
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

Function UpdateLamps(blink As Integer)
	Integer g, y, r
	g = 0
	y = 0
	r = 0
	If gState = ST_FAULT Then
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
' Protocol: one ASCII command per line (CRLF), one reply line each.
'   START | STOP | RESET | AUTO | MANUAL  ->  OK <cmd>  or  ERR <reason>
'   SEQ BTTBTB -> OK SEQ BTTBTB  or  ERR BUSY / SEQ_LENGTH / SEQ_CHAR
'   STATUS -> STATUS STATE=RUN MODE=AUTO STOPREQ=0 FAULT=0 LEVEL=3
'             TOKENS=1 BLOCKS=2 EMPTY=0 TRAYT=X-- TRAYB=XX- ERR=0 VAC=0
'             AIR=1 SEQ=BTTBTB
' Full description: electrical/hmi/PROTOCOL.md in the repository.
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
	Print "HMI: PC disconnected"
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
		If gState = ST_IDLE Or gState = ST_FAULT Then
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
	ElseIf Left$(c$, 4) = "SEQ " Then
		HmiSetSequence(Mid$(c$, 5, 99))
	ElseIf c$ = "STATUS" Then
		HmiStatus
	ElseIf c$ = "" Then
		' ignore empty lines
	Else
		Print #201, "ERR UNKNOWN_COMMAND"
	EndIf
Fend

' SEQ <order>: new loading order, accepted only while idle. Exactly
' N_LEVELS characters B, T or -, bottom part first.
Function HmiSetSequence(arg$ As String)
	Integer i
	String c$, seq$
	seq$ = LTrim$(RTrim$(arg$))
	If gState <> ST_IDLE Then
		Print #201, "ERR BUSY"
		Exit Function
	EndIf
	If Len(seq$) <> N_LEVELS Then
		Print #201, "ERR SEQ_LENGTH"
		Exit Function
	EndIf
	For i = 1 To N_LEVELS
		c$ = Mid$(seq$, i, 1)
		If c$ <> "B" And c$ <> "T" And c$ <> "-" Then
			Print #201, "ERR SEQ_CHAR"
			Exit Function
		EndIf
	Next i
	gSeq$ = seq$
	Print "HMI: loading order set to ", gSeq$
	Print #201, "OK SEQ ", gSeq$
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
	Else
		s$ = "STATUS STATE=IDLE"
	EndIf
	If MemSw(MEM_MODE_AUTO) = 1 Then s$ = s$ + " MODE=AUTO" Else s$ = s$ + " MODE=MANUAL"
	s$ = s$ + " STOPREQ=" + LTrim$(Str$(MemSw(MEM_REQ_STOP)))
	s$ = s$ + " FAULT=" + LTrim$(Str$(MemSw(MEM_FAULT)))
	s$ = s$ + " LEVEL=" + LTrim$(Str$(gLevel))
	s$ = s$ + " TOKENS=" + LTrim$(Str$(NToken))
	s$ = s$ + " BLOCKS=" + LTrim$(Str$(NBlock))
	s$ = s$ + " EMPTY=" + LTrim$(Str$(NMissing))
	t$ = ""
	b$ = ""
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(MEM_TOKEN + i) = 1 Then t$ = t$ + "X" Else t$ = t$ + "-"
		If MemSw(MEM_BLOCK + i) = 1 Then b$ = b$ + "X" Else b$ = b$ + "-"
	Next i
	s$ = s$ + " TRAYT=" + t$ + " TRAYB=" + b$
	s$ = s$ + " ERR=" + LTrim$(Str$(gLastErr))
	s$ = s$ + " VAC=" + LTrim$(Str$(Sw(VAC_IN)))
#ifdef USE_AIR_SWITCH
	s$ = s$ + " AIR=" + LTrim$(Str$(Sw(AIR_OK_IN)))
#else
	s$ = s$ + " AIR=NA"
#endif
	s$ = s$ + " SEQ=" + gSeq$
	Print #201, s$
Fend

'---------------- Identification ----------------
' Returns PART_BLOCK, PART_TOKEN or PART_NONE for one infeed level.
Function IdentifyPart(level As Integer) As Integer
#ifdef ID_BY_SEQUENCE
	IdentifyPart = PartFromSequence(level)
#else
	IdentifyPart = ProbeCorner(level)
#endif
Fend

' Corner probe: touch down off-centre, switch vacuum on and read the
' sensor. Only the square block covers the nozzle at that point.
' With PROBE_TWO_CORNERS the opposite corner is probed too, and the part
' is a BLOCK only if both corners seal.
' An empty level also reads "no vacuum", so it is reported as a token;
' the centred pick that follows then finds nothing and counts it empty.
Function ProbeCorner(level As Integer) As Integer
	Print "Probing level ", level
	If Not ProbeOffset(level, PROBE_DX, PROBE_DY) Then
		ProbeCorner = PART_TOKEN
		Exit Function
	EndIf
#ifdef PROBE_TWO_CORNERS
	If Not ProbeOffset(level, -PROBE_DX, -PROBE_DY) Then
		Print "Level ", level, ": only one corner sealed - token off-centre"
		ProbeCorner = PART_TOKEN
		Exit Function
	EndIf
#endif
	ProbeCorner = PART_BLOCK
Fend

' One vacuum touch at (dx, dy) from the stack centre on one level.
' Returns True when the sensor reaches vacuum (the cup is sealed).
Function ProbeOffset(level As Integer, dx As Double, dy As Double) As Boolean
	Double z
	z = level * PART_H + PROBE_DZ
	Go INFEED_MIXED +X(dx) +Y(dy) +Z(CLEAR_Z + level * PART_H) CP
	Move INFEED_MIXED +X(dx) +Y(dy) +Z(z)
	On VAC_OUT
	Wait Sw(VAC_IN) = 1, PROBE_TIMEOUT
	If TW = True Then
		ProbeOffset = False
	Else
		ProbeOffset = True
	EndIf
	Off VAC_OUT
	Wait VAC_SETTLE
	Move INFEED_MIXED +X(dx) +Y(dy) +Z(CLEAR_Z + level * PART_H) CP
Fend

' Operator-declared order: character (level + 1) of gSeq$.
Function PartFromSequence(level As Integer) As Integer
	String c$
	c$ = UCase$(Mid$(gSeq$, level + 1, 1))
	If c$ = "B" Then
		PartFromSequence = PART_BLOCK
	ElseIf c$ = "T" Then
		PartFromSequence = PART_TOKEN
	Else
		PartFromSequence = PART_NONE
	EndIf
Fend

'---------------- Tray status in robot memory ----------------
' Returns the first vacant slot of a tray row. Stops before picking
' if the row is full, so the part stays in the feeder.
Function FreeSlot(memBase As Integer, kind$ As String) As Integer
	Integer i
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(memBase + i) = 0 Then
			FreeSlot = i
			Exit Function
		EndIf
	Next i
	Print "ERROR: ", kind$, " tray full (", TRAY_SLOTS, " slots occupied)"
	Off VAC_OUT
	Go Retract_Safe
	Error 8002
Fend

' Writes one tray slot: memory bit (I/O Monitor, HMI) and the preserved
' copy (survives a power cut).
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

' Rebuilds the memory bits from the preserved copy (after power-on).
Function RestoreTray
	Integer i
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, gTraySave(i))
		SetSlot(MEM_BLOCK, i, gTraySave(TRAY_SLOTS + i))
	Next i
Fend

' Clears all tray status bits (operator has emptied the tray).
Function ResetTray
	Integer i
	For i = 0 To TRAY_SLOTS - 1
		SetSlot(MEM_TOKEN, i, 0)
		SetSlot(MEM_BLOCK, i, 0)
	Next i
	gLastErr = 0
	Print "Tray status reset: all slots vacant"
Fend

' Touches every tray slot at part-top height with the vacuum on.
' Vacuum reached = slot occupied. Rebuilds the status bits.
Function ScanTray
	Integer i
	Print "Scanning tray..."
	For i = 0 To TRAY_SLOTS - 1
		P_PROBE = Tray_Token +X(TOKEN_PITCH_X * i) +Y(TOKEN_PITCH_Y * i)
		If ProbeAt() Then
			SetSlot(MEM_TOKEN, i, 1)
		Else
			SetSlot(MEM_TOKEN, i, 0)
		EndIf
		P_PROBE = Tray_Block +X(BLOCK_PITCH_X * i) +Y(BLOCK_PITCH_Y * i)
		If ProbeAt() Then
			SetSlot(MEM_BLOCK, i, 1)
		Else
			SetSlot(MEM_BLOCK, i, 0)
		EndIf
	Next i
Fend

' Vacuum touch at point P_PROBE: True if the sensor reaches vacuum.
Function ProbeAt() As Boolean
	Go P_PROBE +Z(ALIGN_Z) CP
	Move P_PROBE +Z(TRAY_SCAN_DZ)
	On VAC_OUT
	Wait Sw(VAC_IN) = 1, PROBE_TIMEOUT
	If TW = True Then
		ProbeAt = False
	Else
		ProbeAt = True
	EndIf
	Off VAC_OUT
	Wait VAC_SETTLE
	Move P_PROBE +Z(ALIGN_Z) CP
Fend

' Prints the tray as  Token: [X][ ][ ]   Block: [X][X][ ]
Function PrintTrayMap
	Integer i
	String t$, b$
	t$ = ""
	b$ = ""
	For i = 0 To TRAY_SLOTS - 1
		If MemSw(MEM_TOKEN + i) = 1 Then t$ = t$ + "[X]" Else t$ = t$ + "[ ]"
		If MemSw(MEM_BLOCK + i) = 1 Then b$ = b$ + "[X]" Else b$ = b$ + "[ ]"
	Next i
	Print "Tray  Token: ", t$, "   Block: ", b$
Fend

'---------------- Vacuum sensor (from Task 3) ----------------
' Returns True when the sensor confirms a part on the nozzle.
Function PartHeld() As Boolean
#ifdef SIM_NO_SENSOR
	PartHeld = True
#else
	Wait Sw(VAC_IN) = 1, VAC_TIMEOUT
	If TW = True Then
		PartHeld = False
	Else
		PartHeld = True
	EndIf
#endif
Fend

' Stops the program safely if the part was dropped.
Function CheckHeld(stage$ As String)
	If Not PartHeld() Then
		Print "ERROR: part lost ", stage$
		Off VAC_OUT
		Go Retract_Safe
		Error 8001
	EndIf
Fend

'---------------- Infeed pick (centred, with one retry) ----------------
' The nozzle angle follows the part type: U of Infeed_Token for tokens,
' U of Infeed_Block for blocks, so the block reaches its fixture with
' the same orientation as in Tasks 1-3.
Function PickPart(level As Integer, kind As Integer) As Boolean
	Integer attempt
	Double dz, u

	If kind = PART_BLOCK Then
		u = CU(Infeed_Block)
	Else
		u = CU(Infeed_Token)
	EndIf

	PickPart = False
	For attempt = 1 To 2
		If attempt = 1 Then dz = PICK_DZ Else dz = RETRY_DZ
		Print "Picking level ", level, ", attempt ", attempt
		Go INFEED_MIXED :U(u) +Z(CLEAR_Z + level * PART_H) CP
		Move INFEED_MIXED :U(u) +Z(level * PART_H + dz)
		On VAC_OUT
		Wait VAC_SETTLE
		If PartHeld() Then
			If kind = PART_BLOCK Then
				SimAttach("T3_L" + LTrim$(Str$(level)) + "_Block")
			Else
				SimAttach("T3_L" + LTrim$(Str$(level)) + "_Token")
			EndIf
			Move INFEED_MIXED :U(u) +X(-1) +Y(1) +Z(CLEAR_Z + level * PART_H) CP
			PickPart = True
			Exit Function
		EndIf
		Off VAC_OUT
		Move INFEED_MIXED :U(u) +Z(CLEAR_Z + level * PART_H) CP
	Next attempt
	Print "No part detected at infeed level ", level, " - counted as empty"
	NMissing = NMissing + 1
Fend

'---------------- Alignment fixture ----------------
' Push sequences of Task 2 as run on the real robot on 2026-12-10
' (20 parts without a failure): release the part in the fixture, wait
' briefly, push it against the fixture walls at PUSH_ACCELS, then pick
' it up again at a known position. Entered with Move (not Go) from the
' pick retract, as in Task 1 (a Go turned the block in the PTP path).
' Blocks keep the infeed U angle (:U(CU(Infeed_Block))), the angle
' PickPart uses for blocks.
Function AlignToken
	Print "Aligning token"
	Move Align_Token +Z(ALIGN_Z) CP
	Move Align_Token +Y(1) +X(-3)
	Off VAC_OUT
	SimDetach("Align_Token")
	Wait 0.2
	AccelS PUSH_ACCELS
	Move Align_Token +X(6)
	Move Align_Token +X(5) +Z(3) CP
	Move Align_Token +Z(8) CP
	Move Align_Token +Z(-2) +X(-1)
	AccelS NORMAL_ACCELS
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
	AccelS PUSH_ACCELS
	Move Align_Block :U(CU(Infeed_Block)) +Y(-5) +Z(-7)
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) CP
	Move Align_Block :U(CU(Infeed_Block)) +X(8) +Y(-8) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block)) +Z(5) CP
	Move Align_Block :U(CU(Infeed_Block))
	AccelS NORMAL_ACCELS
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(HeldObj$)
	Move Align_Block :U(CU(Infeed_Block)) +Z(ALIGN_Z) CP
Fend

'---------------- Trays (one counter per row) ----------------
Function PlaceToken(slot As Integer)
	Print "Placing token in tray slot ", slot
	Go Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot)
	Off VAC_OUT
	SimDetach("Tray_Token slot " + LTrim$(Str$(slot)))
	Wait VAC_SETTLE
	Move Tray_Token +X(TOKEN_PITCH_X * slot) +Y(TOKEN_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend

Function PlaceBlock(slot As Integer)
	Print "Placing block in tray slot ", slot
	Go Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot)
	Off VAC_OUT
	SimDetach("Tray_Block slot " + LTrim$(Str$(slot)))
	Wait VAC_SETTLE
	Move Tray_Block +X(BLOCK_PITCH_X * slot) +Y(BLOCK_PITCH_Y * slot) +Z(CLEAR_Z) CP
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
