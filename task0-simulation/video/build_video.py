#!/usr/bin/env python3
"""
Task 0 - assemble the simulation video from the RC+ recordings.

Input  (put them in this folder, any of AVI / MP4 / MKV):
  layout.*   optional: orbit / top view of the cell (screen recording)
  task1.*    Task 1 run          task2.*   Task 2 run (main)
  task3.*    Task 3 run
Output: Task0_simulation.mp4 (1920 x 1080, 30 fps, H.264), ready for YouTube.

Sequence: title card, layout, Task 1 card + run, Task 2 card + run,
Task 3 card + run, end card. Each run gets a caption bar at the bottom,
including the speed-up factor when it is not 1x.

  python build_video.py              build
  python build_video.py --dry-run    only print the ffmpeg commands
  python build_video.py --speed2 4   play Task 2 at 4x (default 2x)

Needs ffmpeg on the PATH (Windows: winget install Gyan.FFmpeg).
Standard library only.
"""

import argparse
import glob
import os
import platform
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CARD_SECONDS = 4
W, H, FPS = 1920, 1080, 30


def font():
    for f in ("C:/Windows/Fonts/arial.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
              "/Library/Fonts/Arial.ttf", "/System/Library/Fonts/Supplemental/Arial.ttf"):
        if os.path.exists(f):
            return f
    return None


def esc_path(p):
    # drawtext fontfile: forward slashes, escape the drive colon
    return p.replace("\\", "/").replace(":", "\\:")


def esc_text(t):
    return t.replace("\\", "\\\\").replace(":", "\\:").replace("'", "\u2019").replace("%", "\\%")


def find(name):
    for ext in ("avi", "mp4", "mkv", "mov", "wmv"):
        hits = glob.glob(os.path.join(HERE, "%s.%s" % (name, ext)))
        if hits:
            return hits[0]
    return None


def normalise(src, dst, caption, speed, fnt):
    vf = ["scale=%d:%d:force_original_aspect_ratio=decrease" % (W, H),
          "pad=%d:%d:(ow-iw)/2:(oh-ih)/2:color=black" % (W, H),
          "setpts=PTS/%s" % speed, "fps=%d" % FPS]
    if caption and fnt:
        text = caption + ("" if float(speed) == 1 else "   [%sx speed]" % speed)
        vf.append("drawbox=x=0:y=ih-90:w=iw:h=90:color=black@0.55:t=fill")
        vf.append("drawtext=fontfile='%s':text='%s':fontcolor=white:fontsize=40:x=40:y=h-65"
                  % (esc_path(fnt), esc_text(text)))
    return ["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-an", "-vf", ",".join(vf),
            "-c:v", "libx264", "-preset", "medium", "-crf", "23", "-pix_fmt", "yuv420p", dst]


def card(png, dst):
    return ["ffmpeg", "-y", "-loglevel", "error", "-loop", "1", "-t", str(CARD_SECONDS), "-i", png,
            "-vf", "scale=%d:%d,fps=%d" % (W, H, FPS), "-c:v", "libx264", "-preset", "medium",
            "-crf", "20", "-pix_fmt", "yuv420p", dst]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--speed1", default="1", help="Task 1 speed-up factor (default 1)")
    ap.add_argument("--speed2", default="2", help="Task 2 speed-up factor (default 2)")
    ap.add_argument("--speed3", default="1", help="Task 3 speed-up factor (default 1)")
    ap.add_argument("--out", default=os.path.join(HERE, "Task0_simulation.mp4"))
    a = ap.parse_args()

    if not a.dry_run and not shutil.which("ffmpeg"):
        sys.exit("ffmpeg not found on the PATH. Windows: winget install Gyan.FFmpeg, then open a new terminal.")
    fnt = font()
    if not fnt:
        print("No font found: the caption bars are skipped.")

    plan = [("card", "title-card.png", None, None),
            ("clip", "layout", "Cell layout: robot, feeder, alignment fixture, tray (RC+ Simulator)", "1"),
            ("card", "task1-card.png", None, None),
            ("clip", "task1", "Task 1: infeed -> alignment fixture -> tray, 3 tokens + 3 blocks", a.speed1),
            ("card", "task2-card.png", None, None),
            ("clip", "task2", "Task 2: interfolded stack, 10 blocks + 10 tokens", a.speed2),
            ("card", "task3-card.png", None, None),
            ("clip", "task3", "Task 3: tower build and disassembly, status kept in robot memory", a.speed3),
            ("card", "end-card.png", None, None)]

    tmp = tempfile.mkdtemp(prefix="task0_")
    parts, cmds = [], []
    for i, (kind, name, caption, speed) in enumerate(plan):
        dst = os.path.join(tmp, "%02d.mp4" % i)
        if kind == "card":
            cmds.append(card(os.path.join(HERE, name), dst))
        else:
            src = find(name)
            if not src:
                print("missing %s.(avi|mp4|mkv): skipped" % name)
                continue
            cmds.append(normalise(src, dst, caption, speed, fnt))
        parts.append(dst)

    lst = os.path.join(tmp, "list.txt")
    with open(lst, "w") as f:
        for p in parts:
            f.write("file '%s'\n" % p.replace("\\", "/"))
    cmds.append(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst,
                 "-c", "copy", "-movflags", "+faststart", a.out])

    for c in cmds:
        if a.dry_run:
            print(subprocess.list2cmdline(c) if platform.system() == "Windows" else " ".join(
                "'%s'" % x if (" " in x or "(" in x) else x for x in c))
        else:
            print("> " + os.path.basename(c[-1]))
            subprocess.run(c, check=True)
    if not a.dry_run:
        print("Done: %s" % a.out)
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
