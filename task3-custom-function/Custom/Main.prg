'==============================================================
' Task 3 - Custom function: vacuum-verified pick and place
' Same flow as Task 1 (infeed -> alignment -> tray), but every pick
' is confirmed with the vacuum pressure sensor:
'   * no part sensed after a pick  -> retry once, 0.5 mm lower
'   * still no part                -> mark the infeed level as empty, continue
'   * part lost during transport   -> stop with an error at Retract_Safe
' At the end a run report is printed (placed / missing parts).
' Controller software: Epson RC+ 5.4.7 (SPEL+)
'==============================================================

' ---- Cell configuration (verify in the lab, see docs/workcell-setup.md)
#define TOOL_NOZZLE 1      ' Tool number of the vacuum nozzle TCP (Robot Manager > Tools)
#define VAC_OUT 8          ' Output bit that switches the vacuum on/off
#define VAC_IN 13          ' PLACEHOLDER: input bit of the vacuum pressure sensor (1 = part held)
#define VAC_SETTLE 0.5     ' Seconds to wait after switching vacuum
#define VAC_TIMEOUT 1.0    ' Seconds to wait for the sensor to confirm a part
#define RETRY_DZ -0.5      ' Extra Z offset on the retry pick (mm, negative = lower)
' Uncomment to run in the RC+ simulator, where the sensor input never turns on:
' #define SIM_NO_SENSOR

' ---- Parts
#define N_TOKENS 3
#define N_BLOCKS 3
#define TOKEN_H 6.0
#define BLOCK_H 6.0

' ---- Motion
#define CLEAR_Z 50
#define ALIGN_Z 20
#define TRAY_PITCH_X -0.05
#define TRAY_PITCH_Y -30.0

Global Integer Placed, Missing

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
	Placed = 0
	Missing = 0

	Go Retract_Safe

	For level = N_TOKENS - 1 To 0 Step -1
		If PickToken(level) Then
			AlignToken
			CheckHeld("after token alignment")
			PlaceToken(level)
			Placed = Placed + 1
		EndIf
	Next level

	For level = N_BLOCKS - 1 To 0 Step -1
		If PickBlock(level) Then
			AlignBlock
			CheckHeld("after block alignment")
			PlaceBlock(level)
			Placed = Placed + 1
		EndIf
	Next level

	Go Retract_Safe
	Print "===== Task 3 run report ====="
	Print "Parts placed : ", Placed
	Print "Parts missing: ", Missing
	Print "============================="
Fend

'---------------- Vacuum sensor ----------------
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

'---------------- Infeed (with verification and retry) ----------------
Function PickToken(level As Integer) As Boolean
	Integer attempt
	Double dz
	PickToken = False
	For attempt = 1 To 2
		If attempt = 1 Then dz = 0 Else dz = RETRY_DZ
		Print "Picking token, level ", level, ", attempt ", attempt
		Go Infeed_Token +Z(CLEAR_Z + level * TOKEN_H) CP
		Move Infeed_Token +Z(level * TOKEN_H + dz)
		On VAC_OUT
		Wait VAC_SETTLE
		If PartHeld() Then
			Move Infeed_Token +X(-1) +Z(CLEAR_Z + level * TOKEN_H) CP
			PickToken = True
			Exit Function
		EndIf
		Off VAC_OUT
		Move Infeed_Token +Z(CLEAR_Z + level * TOKEN_H) CP
	Next attempt
	Print "No token detected at infeed level ", level, " - skipped"
	Missing = Missing + 1
Fend

Function PickBlock(level As Integer) As Boolean
	Integer attempt
	Double dz
	PickBlock = False
	For attempt = 1 To 2
		If attempt = 1 Then dz = 0 Else dz = RETRY_DZ
		Print "Picking block, level ", level, ", attempt ", attempt
		Go Infeed_Block +Z(CLEAR_Z + level * BLOCK_H) CP
		Move Infeed_Block +Z(level * BLOCK_H + dz)
		On VAC_OUT
		Wait VAC_SETTLE
		If PartHeld() Then
			Move Infeed_Block +X(-1) +Y(1) +Z(CLEAR_Z + level * BLOCK_H) CP
			PickBlock = True
			Exit Function
		EndIf
		Off VAC_OUT
		Move Infeed_Block +Z(CLEAR_Z + level * BLOCK_H) CP
	Next attempt
	Print "No block detected at infeed level ", level, " - skipped"
	Missing = Missing + 1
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

'---------------- Tray ----------------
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
