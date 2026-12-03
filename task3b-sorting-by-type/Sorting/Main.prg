'==============================================================
' Task 3 (variant B) - Sorting by type
' Tokens and blocks are loaded together, in any order, in ONE mixed
' infeed stack. For every part, from the top of the stack down, the
' robot:
'   1. identifies the part with a vacuum "corner probe": the nozzle is
'      lowered at an XY offset that lies on a corner of the square
'      block but outside the round token. Vacuum sensed = BLOCK,
'      no vacuum = TOKEN (or empty level).
'   2. picks the part at its centre (with one retry, as in Task 3),
'   3. aligns it in the matching fixture (Align_Token / Align_Block),
'   4. places it in the next free slot of the matching tray column
'      (Tray_Token / Tray_Block), each column with its own counter.
' Fallback: PART_SEQ mode, where the operator declares the loading
' order instead of probing (see ID_BY_SEQUENCE below).
' At the end a run report is printed.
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
' #define SIM_NO_SENSOR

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
' PLACEHOLDER: distance from the part centre to the probe point (mm).
' Must satisfy  D_TOKEN/2 + R_NOZZLE  <  PROBE_R  <=  sqrt(2)*(S_BLOCK/2 - R_NOZZLE)
' (see README.md). Measure the parts before the first run.
#define PROBE_R 18.0
' PLACEHOLDER: direction of the block corner in WORLD coordinates (deg,
' 0 = +X, 90 = +Y). Find it by jogging over the corner of a block.
#define PROBE_ANG 45.0
' Extra Z offset of the probe touch-down (mm, 0 = same height as a pick)
#define PROBE_DZ 0.0
' Seconds to wait for vacuum during the probe
#define PROBE_TIMEOUT 0.6

' ---- Identification mode
' Uncomment to skip the probe and use the operator-declared order:
' #define ID_BY_SEQUENCE
' Loading order, one character per level, BOTTOM part first
' (B = block, T = token, - = empty level). Length must be N_LEVELS.
#define PART_SEQ "BTTBTB"

' ---- Part types (do not change)
#define PART_NONE 0
#define PART_TOKEN 1
#define PART_BLOCK 2

' ---- Trays
' Slots per tray column
#define TRAY_SLOTS 3
#define TRAY_PITCH_X -0.05
#define TRAY_PITCH_Y -30.0

' ---- Motion
#define CLEAR_Z 50
#define ALIGN_Z 20

Global Integer NToken, NBlock, NMissing

Function main
	Integer level, kind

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

	For level = N_LEVELS - 1 To 0 Step -1
		kind = IdentifyPart(level)

		If kind = PART_BLOCK Then
			Print "Level ", level, ": BLOCK"
			CheckCapacity(NBlock, "block")
			If PickPart(level, PART_BLOCK) Then
				AlignBlock
				CheckHeld("after block alignment")
				PlaceBlock(NBlock)
				NBlock = NBlock + 1
			EndIf
		ElseIf kind = PART_TOKEN Then
			Print "Level ", level, ": TOKEN"
			CheckCapacity(NToken, "token")
			If PickPart(level, PART_TOKEN) Then
				AlignToken
				CheckHeld("after token alignment")
				PlaceToken(NToken)
				NToken = NToken + 1
			EndIf
		Else
			Print "Level ", level, ": declared empty - skipped"
		EndIf
	Next level

	Go Retract_Safe
	Print "===== Task 3 sorting report ====="
	Print "Tokens sorted : ", NToken, " / ", TRAY_SLOTS
	Print "Blocks sorted : ", NBlock, " / ", TRAY_SLOTS
	Print "Empty levels  : ", NMissing
	Print "================================="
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
' An empty level also reads "no vacuum", so it is reported as a token;
' the centred pick that follows then finds nothing and counts it empty.
Function ProbeCorner(level As Integer) As Integer
	Double dx, dy, z

	dx = PROBE_R * Cos(DegToRad(PROBE_ANG))
	dy = PROBE_R * Sin(DegToRad(PROBE_ANG))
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

' Stops before picking if the tray column for this type is full, so the
' part stays in the infeed.
Function CheckCapacity(used As Integer, kind$ As String)
	If used >= TRAY_SLOTS Then
		Print "ERROR: ", kind$, " tray full (", TRAY_SLOTS, " slots)"
		Off VAC_OUT
		Go Retract_Safe
		Error 8002
	EndIf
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

'---------------- Trays (one counter per column) ----------------
Function PlaceToken(slot As Integer)
	Print "Placing token in tray slot ", slot
	Go Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Token +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend

Function PlaceBlock(slot As Integer)
	Print "Placing block in tray slot ", slot
	Go Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(ALIGN_Z) CP
	Move Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot)
	Off VAC_OUT
	Wait VAC_SETTLE
	Move Tray_Block +X(TRAY_PITCH_X * slot) +Y(TRAY_PITCH_Y * slot) +Z(CLEAR_Z) CP
Fend
