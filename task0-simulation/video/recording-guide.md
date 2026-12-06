# Task 0: video recording guide

Goal: one video of 3–4 minutes that shows the simulated layout and a full run of Task 1, Task 2 and Task 3, uploaded as an **unlisted** YouTube video and linked from [`../README.md`](../README.md) before **12/11**. Everything except the recording itself is prepared in this folder: title and task cards, the run scripts ([`../scripts/`](../scripts/)), and a script that assembles the final MP4 ([`build_video.py`](build_video.py)).

## 0. What you need

- The PC with **Epson RC+ 5.0 v5.4.7** and the Simulator, a virtual controller with the lab robot model (see [`../layout/layout-spec.md`](../layout/layout-spec.md) §1).
- **OBS Studio** (free, obsproject.com) or the Windows Game Bar (Win + G) for screen recording.
- **ffmpeg** (`winget install Gyan.FFmpeg`) and **Python 3** to run `build_video.py`. If Python is not available, run `python build_video.py --dry-run` on any other machine and copy the printed ffmpeg commands.
- About 2 hours: 1 h to build the three layouts, 30 min to record, 30 min to assemble and upload.

## 1. Build and check the layouts (once)

1. Open `SimTask1/SimTask1.sprj`, select the virtual controller, **Project > Rebuild**. Repeat for SimTask2 and SimTask3. Report any build error in the project thread.
2. Open the Simulator window. In RC+ 7 it is under **Tools > Simulator**; in RC+ 5.4 look for *Simulator* in the **Tools** or **View** menu or on the toolbar. Note the exact path here for the team: ____________
3. Do the reference-point check from `layout-spec.md` §2, then place the fixed objects (§3) and the parts of the task (§4). Save the project after each layout.
4. Run each task once (Task 2: `main1` first) and complete the checklist in `layout-spec.md` §6. Fix collisions before recording.
5. Take two screenshots of the empty cell, a top view and an isometric view, and save them as `../layout/layout-top.png` and `../layout/layout-iso.png`.

## 2. Screen set-up for recording

Recording the screen (method A) shows the 3D view **and** the Run window output side by side, which explains the program without extra captions. Use the built-in AVI export (method B) only if the screen recording is choppy.

- Screen resolution 1920 × 1080, Windows scaling 100 % if possible.
- Simulator window on the left ~70 % of the screen, **Run window** on the right ~30 %, font large enough to read (`[pick]`, `[release]`, tray map and cycle time are printed there).
- Close notifications (Windows Focus Assist on), hide the taskbar if possible.
- In the Simulator: hide the floor grid if it is distracting, choose distinct colours (tokens red, blocks yellow, tray blue), and show the robot in full at the start.

### Method A: OBS Studio (recommended)
1. **Settings > Video**: base and output 1920 × 1080, 30 fps. **Settings > Output > Recording**: format *mkv*, encoder *hardware* if offered, else *x264*.
2. Add a source **Display Capture** (or **Window Capture** of RC+).
3. Start recording, then start the program in the Run window. Stop recording a few seconds after the program ends.
4. **File > Remux Recordings** to turn the MKV into MP4 (lossless, a few seconds).

### Method B: built-in record and playback
Per the record/playback function of the simulator ([robotics-university guide](https://www.robotics-university.com/2018/07/record-epson-robot-simulation-result-and-produce-its-video-file.html)): press the **record** button in the simulator toolbar, run the program, stop, switch the simulator to **Playback**, then **Create Movie**: name, sampling 2 ms, play speed 100 %, output folder, AVI compression. The AVI is written to the project folder.

## 3. Shot list and camera moves

Record each item as a separate file and save it in **this folder** with the name in the last column (any of .mp4 / .avi / .mkv).

| # | What to record | Camera | Length | File name |
|---|---|---|---|---|
| 1 | Empty cell: slow orbit of the full cell, then end on the top view; optionally open Robot Manager > Points / Tools for 5 s | Isometric → orbit 360° → top | 20–30 s | `layout` |
| 2 | **Task 1**, function `main`, from start to "Task 1 cycle time" | Isometric; zoom to the feeder for the first pick and to the alignment fixture for the first alignment, then back out | full run, ~45–60 s | `task1` |
| 3 | **Task 2**: `main1` once (not recorded), then reload the parts and record `main` until "Task 2 cycle time" | Side view at the height of the stack, so the stack grows on screen; end on a close-up of the 20-part stack | full run (sped up 2–4× in the edit) | `task2` |
| 4 | **Task 3**, function `main`, until the sorting report | Isometric; zoom to the mixed feeder for the first pick; keep the Run window visible for the declared order, the tray map and the report | full run, ~60–90 s | `task3` |

Tips:
- Restore the parts to their start positions before each take (the programs assume full feeders). If `SIM_OBJECTS` is on, reset the simulator objects (or reload the project) between takes.
- Do not change the program speed for the video. The cycle time printed at the end is then a fair estimate; speed-ups are done in step 4 and labelled in the caption.
- A take with a collision or an error is evidence of a layout problem: fix it rather than cutting it out.

## 4. Assemble the video

```
cd task0-simulation\video
python build_video.py --speed2 3
```

This writes `Task0_simulation.mp4`: title card, layout, Task 1 card + run, Task 2 card + run (at 3×), Task 3 card + run, end card, with a caption bar on every run (`--speed1`, `--speed2`, `--speed3` set the speed-up per task; the caption says "[3x speed]" automatically). A missing clip is skipped with a message. Check the result from start to end before uploading.

If you prefer a video editor (Clipchamp is built into Windows 11), import the same cards and clips in this order instead.

Do **not** commit the video files: `*.mp4`, `*.avi` and `*.mkv` in this folder are ignored by git (see `.gitignore`).

## 5. Upload and link

1. YouTube > Create > Upload video. Visibility **Unlisted**.
   - Title: `Intro to Robotics A3 – Task 0: Epson RC+ simulation (Tasks 1–3)`
   - Description: team members, RC+ 5.0 v5.4.7 Simulator, robot model, one line per task, link to the GitHub repository.
2. Copy the link into the *Video* line of [`../README.md`](../README.md), and add the two layout screenshots. Commit and push, or send the link in the project thread and it will be added.

## 6. Timeline to the 12/11 deadline

| Day | Step |
|---|---|
| Mon 12/7 | Sections 1–2: layouts built and checked, screenshots |
| Tue 12/8 | Section 3: record the four clips |
| Wed 12/9 | Sections 4–5: assemble, review together, upload unlisted |
| Thu 12/10 | Link and screenshots in the README, merge (target) |
| Fri 12/11 | Deadline / buffer |
