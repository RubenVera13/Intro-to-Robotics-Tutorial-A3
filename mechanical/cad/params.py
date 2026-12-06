"""Shared parameters for the Task 3 printed parts (all values in mm).

Values marked PLACEHOLDER are assumptions and must be replaced with
measurements from the lab before printing. Every part is rebuilt from
these numbers by running build_all.py.
"""

# ---- Parts handled by the robot -------------------------------------------
BLOCK_W = 20.0      # block short side (W05 slides: 20 x 24 mm)
BLOCK_L = 24.0      # block long side
PART_H = 6.0        # token and block thickness (must be equal, see Sorting/Main.prg PART_H)
TOKEN_D = 18.0      # PLACEHOLDER: token diameter, measure with a caliper

# ---- End effector -----------------------------------------------------------
CUP_D = 4.0         # PLACEHOLDER: outer diameter of the vacuum nozzle cup
PROBE_MARGIN = 0.5  # gap between the cup edge and the block edges at the probe point

# ---- Printing / fits --------------------------------------------------------
FEED_CLEAR = 0.40   # radial clearance in the feeder (parts must fall freely)
ALIGN_CLEAR = 0.15  # radial clearance in the alignment fixture (locating fit)
TRAY_CLEAR = 0.30   # radial clearance in the tray pockets
CORNER_RELIEF_D = 2.0  # relief holes in rectangular pocket corners (printed corners are round)

# ---- Mounting on the lab plate ----------------------------------------------
GRID = 25.0         # PLACEHOLDER: hole pitch of the work-cell plate
SCREW_CLEAR = 6.6   # PLACEHOLDER: clearance hole for M6
WASHER_D = 12.0     # M6 washer, used to keep slots clear of walls
SLOT_TRAVEL = 4.0   # +/- adjustment of the slotted mounting holes

# ---- Mixed feeder (magazine) ------------------------------------------------
N_LEVELS = 6        # matches N_LEVELS in Sorting/Main.prg
FEEDER_EXTRA_H = 4.0  # wall height above the top level (keeps the top part guided)
FEEDER_WALL = 3.0
FEEDER_FLOOR = 4.0
FEEDER_WINDOW_W = 8.0  # inspection / loading slot on one long side
FEEDER_FLOOR_HOLE_D = 6.0  # through hole under the stack centre

# ---- Alignment fixture -----------------------------------------------------
ALIGN_POCKET_DEPTH = 3.5  # less than PART_H, so the nozzle never touches the fixture
ALIGN_LEADIN = 1.5        # 45 deg lead-in chamfer that centres a dropped part
ALIGN_FLOOR = 4.0
ALIGN_PITCH = 34.0        # centre distance between pockets

# ---- Sorting tray (3 token + 3 block pockets) ---------------------------------
TRAY_SLOTS = 3            # matches TRAY_SLOTS in Sorting/Main.prg
TRAY_PITCH = 30.0         # matches TRAY_PITCH_Y = -30.0 in Sorting/Main.prg
TRAY_COL_PITCH = 34.0     # distance between the token column and the block column
TRAY_POCKET_DEPTH = 3.0
TRAY_LEADIN = 1.0
TRAY_FLOOR = 3.0
