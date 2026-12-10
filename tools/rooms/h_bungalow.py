"""Builds rooms/h_bungalow: the BRIDGE house (easy-medium) between the Cottage and the Townhouse.

README - the level and its intended routes
==========================================
A low, wide bungalow. Five rooms, NO patrol guard. It teaches what the Townhouse throws at you
all at once: a SECURITY CAMERA and its FUSE BOX, TALKERS who glance about, and one lock.
Front door (an open doorway) at the bottom of the hall, a back doorway in the yard wall of the
kitchen. Par 95 s (house_par in scr_score).

        +---------------+-------------------------+---------------------+
        | BEDROOM       | KITCHEN (tiles)         | STUDY (carpet)      |
        | (carpet)      |  wine + silverware      |  rare book on desk, |
        | SLEEPER, neck-[door]  on the table      [LOCKED 2]  SAFE      |
        | lace, earrings|                         |  (jewels)           |
        +---------------+---[cam]--doorway--+---+--[back]-[FUSE]------+
        | LOUNGE (wood) | HALL (wood)       |       door  BOX   (yard wall:
        | 2 TALKERS at  doorway: camera     |     YARD (snow)    outside!)
        | the card table| sweeps the middle;|
        | cash, TV      | wardrobe (right)  |
        +---------------+----[front]--------+
                          EXIT (outside)

People and security
  * Two TALKERS at a card table in the lounge, facing each other, under a floor lamp. Both
    glance DOWN for 2 s: the left one after 6 s of chat (every 8 s), the right one after 8 s
    (every 10 s). The right one's glance fans down across the middle of the lounge, so getting
    from the hall doorway to the TV or the cash means crossing it between glances. The cash
    lies on the right end of the card table: the only spots close enough to take it are just
    below the right talker, inside his down glance (wait for him to look back up). Every spot
    in reach of the TV (on the TV desk) is inside the left one's down glance the same way.
  * One SLEEPER on the bed in the bedroom (carpet: only the last steps next to the bed need sneaking).
  * One CAMERA on the hall's top wall, looking down the hall towards the front door: a 70 degree
    sweep (6 s per turn, 1 s pause at each end), range 320. The cone never covers the whole hall:
    while it looks left the right side is free and the other way round. The bottom of the hall
    (by the front door) is out of its range, but the kitchen doorway and the lounge doorway
    (y 600-760, on the left wall) can only be reached by crossing the sweep. The wardrobe on the
    right side of the hall is a hiding spot the cone passes over. (A second wardrobe stands in
    the bedroom's far corner.)
  * The FUSE BOX hangs OUTSIDE, on the kitchen's yard wall next to the back doorway. Cutting it
    (2 s) kills the camera and every lamp and makes the night darker (darkness 0.75 -> 0.85):
    the whole house goes DARK (the indoor floor base drops to 0.283 x 0.6 = 0.17, below DARK
    0.22). Only the floor near the lounge fireplace and spots right under a window stay DIM.
No patrol, no lasers. One locked door (2 pins): the study. Loot $2820 in all.

Routes (the lesson: read a camera, use the power, wait for a glance)
  1. FAST, LIT: in through the front door, wait at the bottom of the hall (out of the camera's
     range) and watch the sweep, then cross while it looks the other way (or duck into the
     wardrobe), up the right side to the kitchen doorway. Wine and silverware, then pick the
     study lock (2 pins) for the rare book and the safe.
  2. DARK, ROUND THE HOUSE: turn right outside the front door into the yard (snow: DARK), cut
     the fuse box on the kitchen's yard wall: the camera dies, the lamps go out and the whole
     house goes DARK. In through the back doorway (or the front) and take the house in the
     dark (only the lounge fireplace and the window spots stay DIM).
  3. THE PEOPLE: the lounge (time the camera to the lounge doorway, or cut the fuse first; then
     wait for the glances: the cash from just below the right talker, the TV under the left
     one's glance) and the bedroom off the kitchen (sneak to the necklace next to the sleeper;
     the earrings on the dresser are far enough away to walk). Leave through the front door.

    python3 tools/rooms/h_bungalow.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'h_bungalow', 1664, 1216)   # same view/port as test25: 960x540 -> 1920x1080

r.add('o_world25', 16, 16)   # night, darkness 0.75 and snow: the defaults


def hwall(x1, x2, y, style, windows=0):
    """A horizontal wall whose foot is the strip y .. y+16."""
    r.rect('o_wall25', x1, y, x2, y + 16, style=style, windows=windows)


def vwall(x, y1, y2, style='olive'):
    """A vertical wall whose foot is the strip x .. x+16 (only its top shows)."""
    r.rect('o_wall25', x, y1, x + 16, y2, style=style)


def prop(kind, ax, ay, flip=False):
    """Furniture standing with its bottom middle at (ax, ay)."""
    if flip:
        r.stand('o_prop25', ax, ay, kind=kind, flip=True)
    else:
        r.stand('o_prop25', ax, ay, kind=kind)


def decor(kind, ax, ay):
    r.stand('o_decor25', ax, ay, kind=kind)


def item(name, value, cx, cy):
    """Loot centred on (cx, cy): a 20x20 block (scale 0.625)."""
    r.add('o_item', cx - 10, cy - 10, 0.625, 0.625, item_name=name, item_value=value)


# --- Layout (room pixels)
# The back row (bedroom, kitchen, study) is wider than the front row (lounge, hall): the house is
# an L, and the yard (snow) sits in the corner under the kitchen and the study.
# Outer walls: top foot y 192-208 (x 192-1504), left x 192-208, the study's right wall
# x 1488-1504, the front foot y 960-976 (x 192-960), the hall's right wall x 944-960 (y 544-976).
# The divider between the back and the front rows has its foot at y 528-544; right of the
# hall (x 960-1504) that same line is the yard wall (outside: siding).

# --- Floors
r.rect('o_floor25', 0, 0, 1664, 1216, style='snow')
r.rect('o_floor25', 200, 192, 600, 536, style='carpet')       # bedroom
r.rect('o_floor25', 600, 192, 1176, 536, style='tiles')       # kitchen
r.rect('o_floor25', 1176, 192, 1496, 536, style='carpet')     # study
r.rect('o_floor25', 200, 536, 600, 968, style='wood')         # lounge
r.rect('o_floor25', 600, 536, 952, 968, style='wood')         # hall

# --- Outer walls
hwall(192, 600, 192, 'stripes', windows=1)                    # bedroom back wall
hwall(600, 1176, 192, 'brick', windows=2)                     # kitchen back wall
hwall(1176, 1504, 192, 'panel', windows=1)                    # study back wall
vwall(192, 208, 960, 'siding')                                # left wall
vwall(1488, 208, 544, 'siding')                               # the study's right wall
hwall(192, 744, 960, 'siding', windows=2)                     # front wall, left of the door
hwall(808, 960, 960, 'siding')                                # front wall, right of the door
vwall(944, 544, 960, 'siding')                                # the hall's right wall (the yard side)
# The yard wall: the kitchen's back doorway x 1024-1088, the fuse box hangs right of it.
hwall(960, 1024, 528, 'siding')
hwall(1088, 1184, 528, 'siding')
hwall(1184, 1504, 528, 'siding', windows=2)                   # the study's yard wall

# --- Inner walls
hwall(208, 592, 528, 'olive')                                 # bedroom | lounge (solid)
hwall(592, 848, 528, 'olive')                                 # over the hall: the camera hangs here
hwall(928, 960, 528, 'olive')                                 #   kitchen doorway x 848-928
vwall(592, 208, 320, 'brick')                                 # bedroom | kitchen, door y 320-448
vwall(592, 448, 528, 'brick')
vwall(1168, 208, 320, 'brick')                                # kitchen | study, locked door y 320-448
vwall(1168, 448, 528, 'brick')
vwall(592, 544, 600)                                          # lounge | hall, doorway y 600-760:
vwall(592, 760, 960)                                          #   inside the camera's sweep

# --- Doors
# Kitchen -> study: locked, 2 pins (the house's only locked door).
r.rect('o_door25', 1168, 320, 1184, 448, locked=True, pins=2, vertical=True, style='brick')
# Kitchen -> bedroom: unlocked (quiet creak).
r.rect('o_door25', 592, 320, 608, 448, vertical=True, style='brick')

# --- Bedroom (x 208-592, y 208-528; the bottom 96 px hide behind the divider's face)
prop('dresser', 250, 236)
prop('nightstand', 330, 230)
decor('table lamp', 330, 192)          # on the left nightstand
prop('bed double', 400, 300)           # the sleeper's bed (feet of a sleeper on a bed: ax, ay - 26)
prop('nightstand', 470, 230)
prop('wardrobe', 232, 420)
decor('rug', 420, 420)

# --- Kitchen (x 608-1168, y 208-528)
prop('counter', 700, 240)
prop('stove', 805, 240)
prop('fridge', 866, 236)
prop('sink', 930, 232)
prop('plant', 1140, 222)
prop('table', 1000, 400)
prop('chair', 932, 394)
prop('chair', 1068, 394, flip=True)
r.add('o_light25', 1000, 330, radius=60, colour='warm', intensity=0.8)

# --- Study (x 1184-1488, y 208-528)
prop('bookshelf', 1230, 230)
prop('desk', 1300, 330)
prop('chair', 1300, 366)
decor('table lamp', 1326, 292)
prop('plant', 1468, 222)
decor('rug', 1330, 440)
# The safe: x 1376-1424, y 248-276 (o_safe's origin is its middle), 40+ px clear of every wall.
r.add('o_safe', 1400, 262, 48 / 64, 28 / 64, item_name='Jewels', item_value=900, pins=2)

# --- Lounge (x 208-592, y 544-960; the bottom 96 px hide behind the front wall)
prop('fireplace', 250, 572)
prop('bookshelf low', 520, 566)
prop('floor lamp', 560, 610)           # next to the talkers: Lights Out can switch it off
decor('rug', 400, 740)
prop('table', 400, 680)                # the card table
prop('chair', 294, 692)
prop('chair', 506, 692, flip=True)
prop('tv desk', 300, 852)
prop('sofa', 440, 860)

# --- Hall (x 608-944, y 544-960)
prop('drawers', 650, 566)
decor('table lamp', 650, 538)
prop('coat rack', 900, 868)
prop('wardrobe', 916, 740)             # the hiding spot on the right side, under the sweep
decor('rug long', 776, 800)
# The hall light below the camera: the middle of the hall is lit (the fast, lit route).
r.add('o_light25', 776, 680, radius=60, colour='warm', intensity=0.8)

# --- Loot (7 items + the safe: $2820 in all)
item('TV', 300, 300, 806)              # lounge, on the TV desk: every reach of it is in the left one's glance
item('Cash', 200, 430, 634)            # card table, right end: reached only from under the right one's glance
item('Wine', 120, 985, 380)            # kitchen table
item('Silverware', 300, 1015, 360)     # kitchen table
item('Necklace', 350, 470, 270)        # bedroom, in front of the nightstand next to the sleeper
item('Earrings', 250, 250, 264)        # bedroom, on the dresser
item('Rare book', 400, 1300, 306)      # study desk

# --- People (stand() takes the feet: bottom middle)
r.stand('o_npc25', 400, 274, kind='sleeper', facing='down')
r.stand('o_npc25', 340, 646, kind='talker', facing='right', look_every=6, look_dir='down', outfit='house')
r.stand('o_npc25', 460, 646, kind='talker', facing='left', look_every=8, look_dir='down', outfit='dress')

# --- Security
# The camera on the hall's top wall, looking down the hall: a 70 degree sweep round 270 (down).
r.rect('o_camera25', 768, 528, 784, 544, angle_a=235, angle_b=305, sweep_time=6, wait=1, range=320)
# The fuse box on the OUTSIDE of the kitchen's yard wall (used from the snow below it).
r.rect('o_fusebox25', 1120, 528, 1144, 544)

# --- The exit and the burglar
r.add('o_exit', 744, 1136, 2.0, 1.0)
r.add('o_player', 762, 1060)

# ======================================================================= dressing
# Walk-over decor only (o_decor25: it never blocks the burglar or the people), plus a few props
# out in the snow away from the routes. Things hung on a wall stand on the FOOT of their wall.
# Bedroom
decor('picture', 410, 208)
decor('picture small', 520, 208)
decor('books', 470, 212)               # on the right nightstand
decor('vase', 240, 218)                # on the dresser
decor('candle', 268, 218)
decor('plant small', 224, 300)
# Kitchen
decor('wall shelf', 1000, 208)
decor('wall clock', 1100, 208)
decor('picture small', 640, 208)
decor('candle', 1040, 372)
decor('rug oval', 1000, 424)
decor('jar', 1150, 262)
decor('bottle', 628, 270)
# Study
decor('picture', 1400, 208)
decor('wall clock', 1240, 208)
decor('books', 1284, 296)              # on the desk
decor('box', 1460, 300)
# Lounge
decor('picture', 330, 544)
decor('wall sconce', 420, 544)
decor('picture small', 470, 544)
decor('mug', 380, 664)                 # on the card table
decor('vase', 520, 548)                # on the low bookshelf
decor('plant small', 224, 700)
# Hall
decor('picture', 700, 544)
decor('picture small', 860, 544)
decor('plant small', 630, 640)
# Outside: a porch sconce beside the front door, a mailbox, pines, a fence along the bottom
decor('wall sconce', 724, 976)
r.stand('o_prop25', 660, 1070, kind='mailbox')
r.stand('o_prop25', 70, 1180, kind='pine')
r.stand('o_prop25', 1590, 1180, kind='pine')
r.stand('o_prop25', 1590, 300, kind='pine')
r.stand('o_prop25', 80, 150, kind='pine')
for _x in range(896, 1600, 64):
    r.stand('o_prop25', _x + 32, 1208, kind='fence')
    r.stand('o_decor25', _x + 32, 1208, kind='string lights')

# ======================================================================= 1.0 floor talk: creaky boards
# Loose planks on the wood (scr_stealth "floor talk"): stepping onto one creaks, 140 px walking,
# 100 px sneaking. The hall one is on the line from the front door up the left side; the lounge
# one in front of the TV, inside the talkers' hearing.
decor('creak board', 690, 840)
decor('creak board', 360, 768)

r.save(order_after='h_cottage')
