# Task 0 plan: simulation layout and video (Tasks 1–3)

> **Implementation:** the layout specification, the simulation run scripts and the video kit are in [`task0-simulation/`](../task0-simulation/). Sections 2–3 below are implemented there.

**Deliverable (W13 brief, Task 0, 10 points):** "Simulation model and layout (Task 1, 2, 3)", "build the layout and make a video", uploaded to GitHub **before 12/11**. The brief scores it as *Model, layout*: 1. Task 1 layout, 2. Task 2 layout, 3. Task 3 layout. The GitHub item (20 points) separately asks for README, Task 0 layout, Task 1–3 code, ME CAD/3D-printer files and EE wiring/I/O/HMI.

Target: finish by **Thu 12/10** and keep Fri 12/11 as a buffer.

---

## 1. Software: which simulator

| Option | Status | Use |
|---|---|---|
| **Epson RC+ 5.4.7** (the version our programs target) | RC+ 5.0 v5.4 ships the *EPSON RC+ Simulator*: 3D simulation, obstruction objects for collision checks, export of simulations as **AVI** ([Packaging World, 2012](https://www.packworld.com/home/product/13359232/epson-robots-robot-development-technology-with-simulator); [Automation.com, 2012](https://www.automation.com/article/epson-robots-updates-rc-software)) | **Default.** Same SPEL+ dialect, so the task projects open unchanged. |
| Epson RC+ 7.x (used in the course example on slide 4) | Simulator included; CAD import of XV3, VRML, STEP, IGES, DXF; hands imported as CAD that move with the robot; per-object collision check ([DMC, 2026](https://www.dmcinfo.com/blog/44526/epson-rc-plus-robot-simulator-setup-testing-and-debugging/); [Epson Europe](https://neon.epson-europe.com/de/de/robots/index.php?content=692)) | Fallback if the 5.4.7 install has no simulator, or if CAD import of the parts is needed. A trial download exists. Minor SPEL+ differences are possible: rebuild and fix warnings. |

**First action (day 1):** on the PC that will record, open RC+ and confirm that the Simulator window opens with a *virtual* controller. Record which version was used in the README.

---

## 2. Building the cell

### 2.1 Project and virtual controller
1. **Setup > PC to Controller Communications**: add a *virtual* controller, choose the **same robot model** as the lab robot (fill in `docs/workcell-setup.md`, "Robot: Epson _(model)_"), Apply, and select it in the *Connection* drop-down.
2. Create one simulation project per task, or reuse the task projects: copy `task1-pick-and-place/PickPlace`, `task2-stacking/Stacking` and the chosen Task 3 project into `simulation/` and open them against the virtual controller.
3. **Robot Manager > Tools**: define Tool 1 (nozzle TCP) with the same offset as the real nozzle (`TOOL_NOZZLE 1`). Load the shared `Points.pts`.

### 2.2 Layout objects
Place every object at the coordinates of the taught points so that the simulated motion is the real motion. Values from `Points.pts` (re-taught values replace these when they come back from the lab):

| Object | Primitive | Size (mm, measure and correct) | Position (top surface at the point) |
|---|---|---|---|
| Table / work plane | box | 800 × 900 × 20 | below Z = 0 of the parts |
| Token infeed | cylinder tube or box with bore | token Ø + 1 clearance, height 10 × 6 | `Infeed_Token` (468.7, −83.8) |
| Block infeed | box with 20 × 24 pocket | height 10 × 6, U = −43.7° | `Infeed_Block` (469.8, −109.2) |
| Token alignment fixture | cylinder with pocket | | `Align_Token` (469.6, 219.1) |
| Block alignment fixture | box with pocket | U = −43.7° | `Align_Block` (470.4, 194.3) |
| Tray | box with 2 × 3 pockets, pitch Y −30 | | `Tray_Token` (519.7, 67.2), `Tray_Block` (552.6, 69.4) |
| Task 2 stack base | thin disc/plate | | `STACK_BASE` = `Tray_Token` |
| Parts | token: cylinder Ø ? × 6; block: box 20 × 24 × 6 | colour tokens and blocks differently | in the feeders |
| Nozzle (hand) | cylinder on the flange, length = Tool 1 Z | | attached to the robot as the hand |

Tips:
- Use primitives (boxes, cylinders) first; they are enough for the score "model, layout". Replace them with the team's CAD (STEP/IGES/VRML in RC+ 7, check the import dialog in RC+ 5.4) once the ME files exist, which also ties Task 0 to the 3D-printed parts for Task 3.
- Enable **collision check** on the fixtures, tray and table; disable it on reference-only objects. A collision-free run is evidence for the layout.
- For Task 1 the tray position is assigned at the exam: show the tray at the current point and mention in the README that only `Tray_Token`/`Tray_Block` must be re-taught.

### 2.3 Showing parts moving (verify on day 1)
The sources above confirm hands and layout objects, but not a SPEL+ command that picks up a layout object with the hand. On day 1 check the SPEL+ reference of the installed version for simulator commands (search for `SimSet` / `SimGet` and "object pick/place").
- **If available:** add calls next to each `On VAC_OUT` / `Off VAC_OUT` inside a `#ifdef SIM_VIDEO` block so the real programs stay unchanged.
- **If not:** show the parts as static objects and let the nozzle path, the Run-window output and captions carry the sequence. This still satisfies "build the layout and make a video".

### 2.4 Simulation switches in the code
A virtual controller has no vacuum sensor or buttons, so `Wait Sw(...)` would block. Set these before running in the simulator and **revert them before the lab**:

| Program | Switch | Why |
|---|---|---|
| Task 1, Task 2 | none | they only use `Wait VAC_SETTLE` |
| Task 2 | run `main1` (reach check) first | confirms every stack layer is reachable in the model |
| Task 3 `Custom` | uncomment `#define SIM_NO_SENSOR` | every pick counts as held |
| Task 3B `Sorting` | uncomment `#define SIM_NO_SENSOR` **and** `#define ID_BY_SEQUENCE`, set `PART_SEQ` to match the parts placed in the model (for example `"BTTBTB"`), and keep `USE_IO_BOX` commented out | otherwise every probe reads TOKEN and the START button wait never ends |

Recommendation: film **Task 3B (sorting)** as the Task 3 layout, since it also shows the memory-based tray status the brief asks for ("use memory to save status"); the printed tray map in the Run window is a good caption shot.

---

## 3. Recording the video

### 3.1 How
Per the simulator's record/playback function: run the program with recording on (the record button in the simulator toolbar, circled on slide 4 of the brief), switch the simulator to **Playback**, then **Create Movie**: recording name, sampling (2 ms used in the [robotics-university guide](https://www.robotics-university.com/2018/07/record-epson-robot-simulation-result-and-produce-its-video-file.html)), play speed %, output folder, AVI compression. The AVI lands in the project folder. If that path fails, record the screen with OBS Studio or the Windows Game Bar (Win + G).

Then convert to MP4 (HandBrake or `ffmpeg -i in.avi -c:v libx264 -crf 23 out.mp4`), add captions in any editor (Clipchamp, DaVinci Resolve, Shotcut), and upload to YouTube as *unlisted*. Link it from the README; keep files over ~50 MB out of the repo.

### 3.2 Shot list (target 3–4 min)

| # | Length | Shot | Caption |
|---|---|---|---|
| 1 | 10 s | Title card | Course, team A3, members, "Task 0: simulation layout, Epson RC+ x.x" |
| 2 | 20 s | Slow orbit of the full cell, then top view | Labels: robot model, infeeds, fixtures, tray, stack base |
| 3 | 10 s | Robot Manager: Tool 1 and point list | "Nozzle TCP = Tool 1, points from Points.pts" |
| 4 | 45 s | **Task 1** full cycle (real time; long stretches at 2×) | "Task 1: infeed → alignment fixture → tray" |
| 5 | 60 s | **Task 2**: first 4 layers real time, rest at 4×, end on a close-up of the 20-part stack | "Task 2: interfolding, 10 tokens + 10 blocks" |
| 6 | 50 s | **Task 3B**: mixed infeed, sorting, Run window with tray map | "Task 3: sorting by type, tray status in memory bits" |
| 7 | 10 s | Collision check on / no collisions, cycle times | "Cycle time T1 = …, T2 = …, T3 = …" |
| 8 | 5 s | End card | GitHub repo URL |

Keep a real-time segment of each task so the motion is believable; mark every speed-up in the caption.

---

## 4. GitHub structure

```
.
├── README.md                  <- add: Task 0 section with video link + layout image, team roles
├── simulation/
│   ├── README.md              <- RC+ version, how to open, sim switches, video link
│   ├── layout-top.png         <- top view with labels
│   ├── layout-iso.png         <- isometric view
│   └── Task1_Sim/ Task2_Sim/ Task3_Sim/   <- RC+ projects incl. the simulator layout files
├── cad/                       <- ME: STEP + STL of feeder, fixture, gripper/nozzle holder, renders
├── electrical/
│   ├── wiring-diagram.pdf     <- EE: controller I/O, vacuum valve, sensor, I/O box buttons
│   ├── io-map.md              <- moved/linked from docs/workcell-setup.md
│   └── hmi/                   <- HMI/GUI program and screenshots
├── task1-pick-and-place/ task2-stacking/ task3-*/   <- unchanged
├── docs/ (workcell-setup.md, process-log.md, simulation-plan.md)
└── media/                     <- GIF previews (< 10 MB each), photos
```

Commit the full RC+ project folders (the simulator's layout is saved with the project). Add a 10-second GIF of each task to `media/` so the README shows motion without leaving GitHub.

README additions: *Task 0 – Simulation* (image, video link, version), *Task 1–3* (one line each, link), *Mechanical* (CAD list), *Electrical* (wiring, I/O map, HMI), *Team and roles*.

---

## 5. Schedule (12/3 → 12/11)

| Day | Team (needs RC+ / the lab) | Claude (offline) |
|---|---|---|
| **Thu 12/3** | Confirm which PC has the RC+ Simulator; measure token Ø, block size, nozzle length | This plan; repo folders `simulation/`, `cad/`, `electrical/` with README templates |
| **Fri 12/4** | Create virtual controller, robot model, Tool 1, load `Points.pts`; check §2.3 | Simulation copies of the three projects with the sim switches set; layout dimension sheet from measurements |
| **Sat 12/5** | Build table, feeders, fixtures, tray, parts; Task 1 runs without collision | README Task 0 section draft; caption text |
| **Sun 12/6** | Task 2 and Task 3B run in the model; adjust objects until the paths are clean | Fix any code issues found in simulation |
| **Mon 12/7** | Record each task; export AVI | Title/end cards; ffmpeg conversion commands |
| **Tue 12/8** | Edit video, upload unlisted; screenshots of the layout | Insert link, images and GIFs into README; PR |
| **Wed 12/9** | Review video and repo together | Final check against the brief's GitHub list |
| **Thu 12/10** | **Merge and upload (target)** | |
| Fri 12/11 | Buffer / deadline | |

Role suggestion (A3 roles from the brief): RO builds the layout and runs the programs, ME supplies part/fixture dimensions and CAD, EE supplies the I/O map and wiring diagram, PM edits the video and owns the README.

## 6. Risks
- **No simulator on the available RC+ install** → install RC+ 7 trial on a laptop on day 1.
- **Parts cannot be attached to the nozzle** → static parts plus captions (§2.3).
- **Sim switches left on at the lab** → revert them (`SIM_NO_SENSOR`, `ID_BY_SEQUENCE`) before copying to the USB; keep the sim copies only in `simulation/`.
- **Large AVI** → MP4 on YouTube, GIFs in the repo.
