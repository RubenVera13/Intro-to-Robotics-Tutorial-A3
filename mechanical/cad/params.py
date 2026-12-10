"""Shared parameters for the Task 3 printed parts (all values in mm).

Values marked PLACEHOLDER are assumptions and must be replaced with
measurements from the lab before printing. Every part is rebuilt from
these numbers by running build_all.py.
"""
import math

# ---- Parts handled by the robot (official drawings, A. Reimche 2023) ------
# Drawing tolerances are -0.35/-0.45 on 20 / 24 / Ø20, so the mean size is used.
BLOCK_W = 19.6      # "Block Drawing": 20 -0.35/-0.45
BLOCK_L = 23.6      # "Block Drawing": 24 -0.35/-0.45
BLOCK_R = 4.0       # "Block Drawing": 4 x R4 plan corners
TOKEN_D = 19.6      # "Token Drawing" (title "Cylinder"): Ø20 -0.35/-0.45
PART_H = 6.0        # both drawings: 6 +/-0.03 (equal, see Sorting/Main.prg PART_H)
PART_CHAMFER = 1.0  # both drawings: C1 on the top and bottom edges

# ---- End effector -----------------------------------------------------------
CUP_D = 4.0         # PLACEHOLDER: outer diameter of the vacuum nozzle cup (not in the EOAT drawings)
PROBE_MARGIN = 0.5  # gap between the cup edge and the block edges at the probe point

# ---- Printing / fits --------------------------------------------------------
FEED_CLEAR = 0.40   # radial clearance in the feeder (parts must fall freely)
ALIGN_CLEAR = 0.15  # radial clearance in the alignment fixture (locating fit)
TRAY_CLEAR = 0.20   # radial clearance in the tray pockets (official rack is line-to-line
                    # with the nominal size, i.e. 0.2 mm per side on the mean part)

# ---- Mounting: same M6 interface as the official parts --------------------
# The official Alignment-Infeed Fixture and Part Rack have M6x1 tapped
# through holes, so they are screwed from below the cell plate. The printed
# parts copy those hole positions; print the holes at tap-drill size and cut
# an M6 thread, or set MOUNT_HOLE_D = 6.6 and use nuts if screwed from above.
MOUNT_HOLE_D = 5.0  # M6 tap drill (use 6.6 for a clearance hole)
# Alignment-Infeed Fixture: 72 x 48 x 10 plate, M6 at (6, 40) and (66, 10) from
# its lower-left corner (60 x 30 mm diagonal pattern).
FIXTURE_FOOT = (72.0, 48.0)
FIXTURE_HOLES = ((6.0, 40.0), (66.0, 10.0))
# Official fixture pins (Ø5 dowels at (10,16), (10,28), (26,10)) put the block
# corner at (12.5, 12.5): block centre, 20 mm side along X. Pins at (44,16) and
# (61.68,16) form a 45 deg V for the token: token centre at (52.84, 24.84).
OFFICIAL_BLOCK_C = (12.5 + BLOCK_W / 2, 12.5 + BLOCK_L / 2)
OFFICIAL_TOKEN_C = (52.84, 16.0 + math.sqrt((TOKEN_D / 2 + 2.5) ** 2 - (17.68 / 2) ** 2))
# Part Rack: 110 x 60 x 10 plate, M6 on the centre line 100 mm apart.
RACK_FOOT = (110.0, 60.0)
RACK_HOLE_PITCH = 100.0

# ---- Mixed feeder (magazine) ------------------------------------------------
N_LEVELS = 6        # matches N_LEVELS in Sorting/Main.prg
FEEDER_EXTRA_H = 4.0  # wall height above the top level (keeps the top part guided)
FEEDER_WALL = 3.0
FEEDER_WINDOW_W = 8.0  # inspection / loading slot on one long side
FEEDER_FLOOR_HOLE_D = 6.0  # through hole under the stack centre

# ---- Alignment fixture -----------------------------------------------------
ALIGN_POCKET_DEPTH = 3.5  # less than PART_H, so the nozzle never touches the fixture
ALIGN_LEADIN = 1.5        # 45 deg lead-in chamfer that centres a dropped part
ALIGN_THICK = 10.0        # plate thickness, same as the official fixture
# Block and token pockets sit where the official pins hold the parts, so the
# taught points Align_Block / Align_Token stay (almost) valid; the buffer pocket
# is added beyond the official footprint at the same pitch.

# ---- Sorting tray: printed copy of the official "Part Rack" -----------------
TRAY_SLOTS = 3            # matches TRAY_SLOTS in Sorting/Main.prg
TRAY_PITCH = 30.0         # Part Rack: 30 +/-0.02 (= |TOKEN_PITCH_X|, |BLOCK_PITCH_X| in Sorting/Main.prg)
TRAY_ROW_PITCH = 30.0     # Part Rack: token row to block row, 30 +/-0.02
TRAY_THICK = 10.0         # Part Rack: 10 +/-0.1
TRAY_POCKET_DEPTH = 4.0   # Part Rack: 6 +/-0.02 dimension read as the floor thickness (VERIFY)
TRAY_LEADIN = 0.5         # Part Rack: C0.5
TRAY_HOLE_D = 6.0         # small through hole under each pocket (size not dimensioned, VERIFY)
