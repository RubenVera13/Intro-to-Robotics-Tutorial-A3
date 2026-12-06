'==============================================================
' Task 0 simulation copy of Task 3 (variant B) - Sorting by type
' Tokens and blocks are loaded together, in any order, in ONE mixed
' infeed stack. For every part, from the top of the stack down, the
' robot:
'   1. identifies the part with a vacuum "corner probe": the nozzle is
'      lowered at an XY offset that lies on a corner of the square
'      block but outside the round token. Vacuum sensed = BLOCK,
'      no vacuum = TOKEN (or empty level).
'   2. picks the part at its centre (with one retry, as in Task 3),
'   3. aligns it in the matching fixture (Align_Token / Align_Block),
'   4. places it in the next VACANT slot of the matching tray column
'      (Tray_Token / Tray_Block).
' Tray status (occupied / vacant) is kept in robot memory bits, so it
' survives between runs. At start the tray can be scanned with the
' vacuum sensor (SCAN_TRAY). An optional I/O box gives START / RESET /
' STOP buttons (USE_IO_BOX).
' Fallback: PART_SEQ mode, where the operator declares the loading
' order instead of probing (see ID_BY_SEQUENCE below).
' At the end a run report and a tray map are printed.
' Controller software: Epson RC+ 5.4.7 (SPEL+)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define TOOL_NOZZLE 1
' Output bit that switches the vacuum on/off
#define VAC_OUT 8
' PLACEHOLDER: input bit of the vacuum pressure sensor (1 = part held)
#define VAC_IN 13
' Seconds to wait after switching vacuum
#define VAC_SETTLE 0.5
' Seconds to wait for the sensor to confirm a part
#define VAC_TIMEOUT 1.0
' Extra Z offset on the retry pick (mm, negative = lower)
#define RETRY_DZ -0.5
' Uncomment to run in the RC+ simulator, where the sensor input never
' turns on (every pick then counts as successful). In the simulator also
' uncomment ID_BY_SEQUENCE, otherwise every probe reads TOKEN.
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

' ---- Corner probe (identification)
' The block is 20 x 24 mm. The probe point lies just inside one block
' corner, in WORLD coordinates relative to the stack centre (mm).
' PLACEHOLDERS: jog (Tool 1) from INFEED_MIXED to a point with the
' nozzle cup fully on the block, about 0.5 mm from both edges of a
' corner, and enter the X / Y difference here. The point must also be
' OUTSIDE the token: sqrt(DX^2 + DY^2) > token radius + cup radius.
' See README.md, "Probe geometry".
#define PROBE_DX 7.5
#define PROBE_DY 9.5
' Extra Z offset of the probe touch-down (mm, 0 = same height as a pick)
#define PROBE_DZ 0.0
' Seconds to wait for vacuum during the probe
#define PROBE_TIMEOUT 0.6

' ---- Identification mode
' Uncomment to skip the probe and use the operator-declared order:
#define ID_BY_SEQUENCE
' Loading order, one character per level, BOTTOM part first
' (B = block, T = token, - = empty level). Length must be N_LEVELS.
#define PART_SEQ "BTTBTB"

' ---- Part types (do not change)
#define PART_NONE 0
#define PART_TOKEN 1
#define PART_BLOCK 2

' ---- Trays
' Slots per tray column (the course tray has 3 round + 3 rectangular pockets)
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
' and only cost time. SIM_RESET_TRAY clears the bits instead.)
' #define SCAN_TRAY

' ---- Operator I/O box (Start green, Reset orange, Stop red)
' Uncomment when the I/O box is wired. Without it, main runs at once.
' #define USE_IO_BOX
' PLACEHOLDERS: input bits of the buttons (check in the I/O Monitor)
#define BTN_START 0
#define BTN_RESET 1
#define BTN_STOP 2

' ---- Tray slot pitch (mm)
#define TRAY_PITCH_X -0.05
#define TRAY_PITCH_Y -30.0

' ---- Motion
#define CLEAR_Z 50
#define ALIGN_Z 20

' ---- Simulation switches (Task 0 video). THIS COPY IS FOR THE RC+ SIMULATOR.
' The lab program is in task3b-sorting-by-type/Sorting; do not copy this file to the lab USB.
' Prints step captions and the cycle time in the Run window
#define SIM_VIDEO
' Calls the SimSet lines in SimAttach / SimDetach so that the part objects
' follow the nozzle. Leave commented out until the SimSet syntax has been
' confirmed in the installed RC+ (task0-simulation/layout/layout-spec.md, section 5).
' #define SIM_OBJECTS
' Clears the tray status bits at start, so the run can be repeated for the video
#define SIM_RESET_TRAY
' Performs the corner-probe motion before each part (type still comes from PART_SEQ)
#define SIM_SHOW_PROBE

Global String HeldObj$
Global Integer NToken, NBlock, NMissing

Function main
	Integer level, kind, slot

	Motor On
	Power High              ' Use Power Low for the first run after re-teaching points
	Speed 30
	Accel 30, 30
	SpeedS 500
	AccelS 5000
	Tool TOOL_NOZZLE
	Off VAC_OUT
	NToken = 0
	NBlock = 0
	NMissing = 0

	Go Retract_Safe
	TmReset 0

#ifdef USE_IO_BOX
	WaitForStart
#endif

#ifdef SIM_RESET_TRAY
	ResetTray
#endif

#ifdef SCAN_TRAY
	ScanTray
#endif
	PrintTrayMap

	For level = N_LEVELS - 1 To 0 Step -1
#ifdef USE_IO_BOX
		If Sw(BTN_STOP) = 1 Then
			Print "STOP pressed: cycle stopped before level ", level
			Exit For
		EndIf
#endif
		kind = IdentifyPart(level)

		If kind = PART_BLOCK Then
			Print "Level ", level, ": BLOCK"
			slot = FreeSlot(MEM_BLOCK, "block")
			If PickPart(level, PART_BLOCK) Then
				AlignBlock
				CheckHeld("after block alignment")
				PlaceBlock(slot)
				MemOn MEM_BLOCK + slot
				NBlock = NBlock + 1
			EndIf
		ElseIf kind = PART_TOKEN Then
			Print "Level ", level, ": TOKEN"
			slot = FreeSlot(MEM_TOKEN, "token")
			If PickPart(level, PART_TOKEN) Then
				AlignToken
				CheckHeld("after token alignment")
				PlaceToken(slot)
				MemOn MEM_TOKEN + slot
				NToken = NToken + 1
			EndIf
		Else
			Print "Level ", level, ": declared empty - skipped"
		EndIf
	Next level

	Go Retract_Safe
	Print "===== Task 3 sorting report ====="
	Print "Tokens sorted this run : ", NToken
	Print "Blocks sorted this run : ", NBlock
	Print "Empty feeder levels    : ", NMissing
	PrintTrayMap
#ifdef SIM_VIDEO
	Print "Task 3 cycle time: ", Tmr(0), " s"
#endif
	Print "================================="
Fend

'---------------- Identification ----------------
' Returns PART_BLOCK, PART_TOKEN or PART_NONE for one infeed level.
Function IdentifyPart(level As Integer) As Integer
#ifdef SIM_SHOW_PROBE
	ProbeMotion(level)
#endif
#ifdef ID_BY_SEQUENCE
	IdentifyPart = PartFromSequence(level)
#else
	IdentifyPart = ProbeCorner(level)
#endif
Fend

' Corner probe: touch down off-centre, switch vacuum on and read the
' sensor. Only the square block covers the nozzle at that point.
' An empty level also reads "no vacuum", so it is reported as a token;
' the centred pick that follows then finds nothing and counts it empty.
Function ProbeCorner(level As Integer) As Integer
	Double dx, dy, z

	dx = PROBE_DX
	dy = PROBE_DY
	z = level * PART_H + PROBE_DZ

	Print "Probing level ", level
	Go INFEED_MIXED +X(dx) +Y(dy) +Z(CLEAR_Z + level * PART_H) CP
	Move INFEED_MIXED +X(dx) +Y(dy) +Z(z)
	On VAC_OUT
	Wait Sw(VAC_IN) = 1, PROBE_TIMEOUT
	If TW = True Then
		ProbeCorner = PART_TOKEN
	Else
		ProbeCorner = PART_BLOCK
	EndIf
	Off VAC_OUT
	Wait VAC_SETTLE
	Move INFEED_MIXED +X(dx) +Y(dy) +Z(CLEAR_Z + level * PART_H) CP
Fend

' Operator-declared order: character (level + 1) of PART_SEQ.
Function PartFromSequence(level As Integer) As Integer
	String c$
	c$ = UCase$(Mid$(PART_SEQ, level + 1, 1))
	If c$ = "B" Then
		PartFromSequence = PART_BLOCK
	ElseIf c$ = "T" Then
		PartFromSequence = PART_TOKEN
	Else
		PartFromSequence = PART_NONE
	EndIf
Fend

'---------------- Tray status in robot memory ----------------
' Returns the first vacant slot of a tray column. Stops before picking
' if the column is full, so the part stays in the feeder.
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

' Clears all tray status bits (operator has emptied the tray).
Function ResetTray
	Integer i
	For i = 0 To TRAY_SLOTS - 1
		MemOff MEM_TOKEN + i
		MemOff MEM_BLOCK + i
	Next i
	Print "Tray status reset: all slots vacant"
Fend

' Touches every tray slot at part-top height with the vacuum on.
' Vacuum reached = slot occupied. Rebuilds the status bits.
Function ScanTray
	Integer i
	Print "Scanning tray..."
	For i = 0 To TRAY_SLOTS - 1
		P_PROBE = Tray_Token +X(TRAY_PITCH_X * i) +Y(TRAY_PITCH_Y * i)
		If ProbeAt() Then
			MemOn MEM_TOKEN + i
		Else
			MemOff MEM_TOKEN + i
		EndIf
		P_PROBE = Tray_Block +X(TRAY_PITCH_X * i) +Y(TRAY_PITCH_Y * i)
		If ProbeAt() Then
			MemOn MEM_BLOCK + i
		Else
			MemOff MEM_BLOCK + i
		EndIf
	Next i
Fend

' Vacuum touch at point P_PROBE: True if the sensor reaches vacuum.
Function ProbeAt() As Boolean
	Go P_PROBE +Z(ALIGN_Z) CP
	Move P_PROBE +Z(PROBE_DZ)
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

'---------------- Operator I/O box ----------------
' START runs the cycle; RESET clears the tray status (after the operator
' empties the tray) and waits again.
Function WaitForStart
	Do
		Print "Press START (green) to run, RESET (orange) to clear the tray status"
		Wait Sw(BTN_START) = 1 Or Sw(BTN_RESET) = 1
		If Sw(BTN_RESET) = 1 Then
			ResetTray
			Wait Sw(BTN_RESET) = 0
		Else
			Wait Sw(BTN_START) = 0
			Exit Do
		EndIf
	Loop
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
		If attempt = 1 Then dz = 0 Else dz = RETRY_DZ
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

'---------------- Alignment fixture (from Task 3) ----------------
Function AlignToken
	Print "Aligning token"
	Go Align_Token +Z(ALIGN_Z) CP
	Move Align_Token
	Off VAC_OUT
	SimDetach("Align_Token")
	Move Align_Token +X(5)
	Move Align_Token +X(5) +Z(5) CP
	Go Align_Token +Z(5) CP
	Move Align_Token
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(HeldObj$)
	Move Align_Token +Z(ALIGN_Z) CP
Fend

Function AlignBlock
	Print "Aligning block"
	Go Align_Block +Z(ALIGN_Z) CP
	Move Align_Block
	Off VAC_OUT
	SimDetach("Align_Block")
	Move Align_Block +Y(-5)
	Move Align_Block +X(5) +Y(-6) CP
	Move Align_Block +X(5) +Y(-6) +Z(5) CP
	Go Align_Block +Z(5) CP
	Move Align_Block
	On VAC_OUT
	Wait VAC_SETTLE
	SimAttach(HeldObj$)
	Move Align_Block +Z(ALIGN_Z) CP
Fend

'---------------- Trays (one counter per column) ----------------
Function PlaceToken(slot As Integer)
	Print "Placing token in tray slot ", slot
	Go Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot)
	Off VAC_OUT
	SimDetach("Tray_Token slot " + LTrim$(Str$(slot)))
	Wait VAC_SETTLE
	Move Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend

Function PlaceBlock(slot As Integer)
	Print "Placing block in tray slot ", slot
	Go Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot)
	Off VAC_OUT
	SimDetach("Tray_Block slot " + LTrim$(Str$(slot)))
	Wait VAC_SETTLE
	Move Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend

' Simulator only: the corner-probe motion without the sensor read, so the
' video shows the identification step. The type comes from PART_SEQ.
Function ProbeMotion(level As Integer)
	Print "Probing level ", level, " (simulated: type taken from PART_SEQ)"
	Go INFEED_MIXED +X(PROBE_DX) +Y(PROBE_DY) +Z(CLEAR_Z + level * PART_H) CP
	Move INFEED_MIXED +X(PROBE_DX) +Y(PROBE_DY) +Z(level * PART_H + PROBE_DZ)
	On VAC_OUT
	Wait PROBE_TIMEOUT
	Off VAC_OUT
	Move INFEED_MIXED +X(PROBE_DX) +Y(PROBE_DY) +Z(CLEAR_Z + level * PART_H) CP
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
