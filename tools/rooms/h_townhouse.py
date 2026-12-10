"""Builds rooms/h_townhouse: the second (MEDIUM) 2.5D house, a long townhouse.

README - the level and its intended routes
==========================================
A wide floor with a HALLWAY SPINE across the middle. Back rooms above it, front rooms below.
Front door (open doorway) in the entry, a back door (unlocked) in the kitchen's right wall.
Par 120 s (house_par in scr_score).

  +-------------------+-----------------+----------------------[fuse]+
  | LIVING ROOM       | DINING ROOM     | KITCHEN                     |
  | TV, camera        | 2 TALKERS at the| cash on the table      back |
  | fireplace         | table, silver   |                        door |
  +---doorway---------+---doorway--[cam]+-------[door]----------------+
  | HALLWAY  <-- patrol loop (west half) -->      camera sweeps here  |
  +-doorway---[LOCKED 3]--------------+-archway-+-----[LOCKED 3]------+
  | BATH |  MASTER BEDROOM            |  ENTRY  |  STUDY              |
  |     [door]  SLEEPER on the bed,   |         |  laptop on the desk,|
  |      |  necklace, watch           |         |  SAFE (gold coins)  |
  +------+----------------------------+-[front]-+---------------------+
                                        EXIT

People and security
  * PATROL (guard): a loop through the west half, waits at each corner:
      hall west (2 s) -> hall middle (1 s) -> up into the dining room (2 s) -> across into the
      living room (3 s) -> back down into the hall. About 33 s per loop (at 60 fps). Facing the way he walks.
  * TALKERS at the dining table, facing each other. The left one chats 5 s, then glances DOWN
    (towards the hall doorway) for 2 s (every 7 s); the right one chats 7 s, then glances RIGHT
    (towards the kitchen doorway) for 2 s (every 9 s).
    Right below the table is a blind spot of the TALKERS only: the table blocks both of them,
    and the silver is in reach from there. It is NOT safe from the guard: about every 33 s he
    walks up the dining doorway, facing it, and stands at (1256,400) for 2 s. Take the silver
    while he is in the west hall or the living room, and be gone before he comes up.
  * SLEEPER on the bed in the master bedroom. Sneak near the nightstands.
  * CAMERA on the hall's top wall next to the dining doorway, sweeping the hall around the
    entry (4 s per turn, 1 s pause). The FUSE BOX in the kitchen's top-right corner kills it
    (and every lamp: the hall goes dark).

Routes
  1. FAST, LIT: front door -> entry (lamp) -> hall under the camera (time the sweep) ->
     study lock (3 pins, outside the camera's range) -> laptop + safe -> back out.
  2. DARK, SIDE ROUTE: walk round the right side of the house in the snow to the kitchen's back
     door -> cash -> fuse box (2 s, the camera and lamps die) -> through the kitchen door into
     the dark hall -> study and the west rooms at your leisure.
  3. WEST: the patrol owns the west half. Either pick the bedroom lock (3 pins) in the gap of
     his loop, or slip into the bathroom (open doorway at the far west end, out of his cone) and
     through the en-suite door into the bedroom. The living room is free while he is in the hall.
  Leave through the front door (or the back door and round the house).

    python3 tools/rooms/h_townhouse.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'h_townhouse', 2496, 1440)   # same view/port as test25: 960x540 -> 1920x1080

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
# Outer walls: top foot y 192-208, bottom foot y 1232-1248, left x 192-208, right x 2288-2304.
# Back rooms y 208-592, the north divider's foot y 592-608, the hall y 608-832,
# the south divider's foot y 832-848, front rooms y 848-1232.

# --- Floors
r.rect('o_floor25', 0, 0, 2496, 1440, style='snow')
r.rect('o_floor25', 200, 192, 952, 600, style='wood')          # living room
r.rect('o_floor25', 952, 192, 1560, 600, style='wood light')   # dining room
r.rect('o_floor25', 1560, 192, 2296, 600, style='tiles')       # kitchen
r.rect('o_floor25', 200, 600, 2296, 840, style='wood')         # hallway
r.rect('o_floor25', 200, 840, 568, 1240, style='tiles')        # bathroom
r.rect('o_floor25', 568, 840, 1176, 1240, style='carpet')      # master bedroom
r.rect('o_floor25', 1176, 840, 1512, 1240, style='wood light') # entry
r.rect('o_floor25', 1512, 840, 2296, 1240, style='carpet')     # study

# --- Outer walls
hwall(192, 952, 192, 'olive', windows=2)                       # living room back wall
hwall(952, 1560, 192, 'panel', windows=1)                      # dining room back wall
hwall(1560, 2304, 192, 'brick', windows=2)                     # kitchen back wall
vwall(192, 208, 1232, 'siding')                                # left
vwall(2288, 208, 352, 'siding')                                # right, above the back door
vwall(2288, 480, 1232, 'siding')                               #        below it (door y 352-480)
hwall(192, 1312, 1232, 'siding', windows=4)                    # front, left of the front door
hwall(1376, 2304, 1232, 'siding', windows=3)                   # front, right of it

# --- North divider (its face looks into the hall: striped wallpaper)
hwall(208, 600, 592, 'stripes')        # living room doorway x 600-680
hwall(680, 1216, 592, 'stripes')       # dining room doorway x 1216-1296
hwall(1296, 1888, 592, 'stripes')      # kitchen door x 1888-1952
hwall(1952, 2288, 592, 'stripes')
vwall(944, 208, 336)                   # living | dining, doorway y 336-464
vwall(944, 464, 592)
vwall(1552, 208, 336, 'brick')         # dining | kitchen, doorway y 336-464
vwall(1552, 464, 592, 'brick')

# --- South divider (faces look into the front rooms)
hwall(208, 288, 832, 'brick')          # bathroom doorway x 288-352
hwall(352, 576, 832, 'brick')
hwall(576, 832, 832, 'panel')          # bedroom door x 832-896
hwall(896, 1184, 832, 'panel')
hwall(1184, 1280, 832, 'olive')        # entry archway x 1280-1408
hwall(1408, 1520, 832, 'olive')
hwall(1520, 1760, 832, 'panel')        # study door x 1760-1824
hwall(1824, 2288, 832, 'panel')
vwall(560, 848, 960, 'brick')          # bathroom | bedroom, en-suite door y 960-1088
vwall(560, 1088, 1232, 'brick')
vwall(1168, 848, 1232)                 # bedroom | entry (solid)
vwall(1504, 848, 1232)                 # entry | study (solid)

# --- Doors (phase B)
r.rect('o_door25', 1888, 592, 1952, 608, vertical=False, style='stripes')               # hall -> kitchen
r.rect('o_door25', 2288, 352, 2304, 480, vertical=True, style='siding')                 # back door
r.rect('o_door25', 832, 832, 896, 848, locked=True, pins=3, vertical=False, style='panel')    # bedroom
r.rect('o_door25', 1760, 832, 1824, 848, locked=True, pins=3, vertical=False, style='panel')  # study
r.rect('o_door25', 560, 960, 576, 1088, vertical=True, style='brick')                   # en-suite

# --- Living room (x 208-944, y 208-592; the bottom 96 px hide behind the hall wall's face)
prop('plant', 232, 222)
prop('fireplace', 330, 232)
prop('bookshelf', 470, 230)
prop('clock', 560, 226)
prop('floor lamp', 650, 218)
prop('cabinet', 760, 230)
prop('bookshelf low', 860, 230)
prop('tv desk', 380, 300)
decor('rug', 380, 432)
prop('sofa side', 270, 440)
prop('coffee table', 380, 410)
prop('armchair side', 490, 430, flip=True)

# --- Dining room (x 960-1552)
prop('drawers', 1000, 224)
decor('table lamp', 1000, 196)
prop('bookshelf dark', 1100, 230)
prop('plant', 1400, 222)
prop('clock', 1480, 226)
decor('rug long', 1256, 372)
prop('table', 1256, 340)
prop('chair', 1150, 352)
prop('chair', 1362, 352, flip=True)
r.add('o_light25', 1256, 270, radius=76, colour='warm', intensity=0.9)   # v0.5 art: radius 90 x 0.85 (ART_DIRECTION G6)

# --- Kitchen (x 1568-2288)
prop('counter', 1680, 240)
prop('stove', 1796, 240)
prop('fridge', 1862, 236)
prop('plant', 2120, 222)
prop('table', 2020, 420)
prop('chair', 1950, 412)
prop('chair', 2090, 412, flip=True)
r.add('o_light25', 2020, 350, radius=60, colour='warm', intensity=0.8)   # v0.5 art: radius 70 x 0.85 (ART_DIRECTION G6)

# --- Hallway (x 208-2288, y 608-832; props stand against its top wall)
prop('coat rack', 260, 618)
prop('plant', 730, 622)
prop('drawers', 1060, 626)
decor('table lamp', 1060, 598)
prop('floor lamp', 1440, 618)
prop('mirror', 1640, 624)
prop('plant', 2050, 622)
prop('bookshelf low', 2200, 638)
decor('rug long', 1344, 800)
# The hall light over the entry junction: the camera's patch of the hall is lit (fast, lit route).
r.add('o_light25', 1344, 680, radius=68, colour='warm', intensity=0.8)   # v0.5 art: radius 80 x 0.85 (ART_DIRECTION G6)

# --- Bathroom (x 208-560)
prop('sink', 240, 864)
prop('bath', 430, 876)
prop('toilet', 520, 872)
decor('rug oval', 400, 1000)

# --- Master bedroom (x 576-1168)
prop('wardrobe', 620, 868)
prop('dresser', 700, 870)
prop('nightstand', 950, 870)
decor('table lamp', 950, 832)
prop('bed double', 1020, 944)          # the sleeper's bed (their feet: ax, ay - 26)
prop('nightstand', 1090, 870)
prop('mirror', 1140, 868)

# --- Entry (x 1184-1504)
prop('coat rack', 1220, 868)
prop('drawers', 1470, 866)
decor('table lamp', 1470, 838)
decor('rug', 1344, 1120)

# --- Study (x 1520-2288)
prop('bookshelf', 1580, 870)
prop('bookshelf dark', 1690, 868)
prop('clock', 1880, 866)
prop('bookshelf low', 1980, 868)
prop('desk', 2080, 1010)
prop('chair', 2080, 1044)
prop('armchair', 1700, 1040)
prop('plant', 2140, 862)
# The safe stands near the right wall: x 2200-2248, y 888-916 (o_safe's origin is its middle).
# 40 px clear of the wall, so it cannot be cracked from the snow outside (no wall check for safes).
r.add('o_safe', 2224, 902, 48 / 64, 28 / 64, item_name='Gold coins', item_value=1800, pins=3)

# --- Loot (7 items + the safe: $4550 in all)
item('TV', 350, 380, 270)              # living room, on the TV desk
item('Camera', 250, 760, 256)          # living room, in front of the cabinet (y >= 244: not reachable from the snow)
item('Silverware', 300, 1256, 316)     # dining table, between the talkers
item('Cash', 200, 2020, 400)           # kitchen table
item('Necklace', 450, 1090, 900)       # bedroom, in front of the nightstand next to the sleeper
                                       # (y >= 886: out of reach from the hall through the wall)
item('Watch', 400, 720, 900)           # bedroom, in front of the dresser
item('Laptop', 700, 2080, 966)         # study desk

# --- People (stand() takes the feet: bottom middle)
r.stand('o_npc25', 1020, 918, kind='sleeper', facing='down')
r.stand('o_npc25', 1196, 306, kind='talker', facing='right', look_every=5, look_dir='down', outfit='house')
r.stand('o_npc25', 1316, 306, kind='talker', facing='left', look_every=7, look_dir='right', outfit='dress')
r.stand('o_npc25', 640, 696, kind='patrol', facing='right',
        route='640,690,2; 1256,690,1; 1256,400,2; 640,400,3')

# --- Security (phase C)
# Camera on the hall's top wall, right of the dining doorway: sweeps the hall round the entry.
r.rect('o_camera25', 1336, 592, 1352, 608, angle_a=205, angle_b=335, sweep_time=4, wait=1, range=380)
# The fuse box in the kitchen's top-right corner (used from the kitchen floor below it).
r.rect('o_fusebox25', 2232, 192, 2256, 208)

# --- Porch light, the exit and the burglar
r.add('o_light25', 1344, 1272, radius=51, colour='warm')   # v0.5 art: radius 60 x 0.85 (ART_DIRECTION G6)
r.add('o_exit', 1312, 1376, 2.0, 1.0)
r.add('o_player', 1330, 1300)

# ======================================================================= v0.5 art: dressing
# (art track, ART_DIRECTION G10 / 3.5) Walk-over decor only (o_decor25: it never blocks the
# burglar or the people), plus a few props out in the snow away from the routes.
# Things hung on a wall stand on the FOOT of their wall: (x, the y of the foot's bottom edge).
# Living room: a picture by the low bookshelf, a mug on the coffee table
decor('picture small', 915, 208)
r.stand('o_decor25', 368, 396, kind='mug')
# Dining room: a picture, a sconce between the window and the plant, a candle and plates
decor('picture', 1180, 208)
decor('wall sconce', 1330, 208)
decor('candle', 1284, 314)                                    # on the table, clear of the silverware and the talker
decor('mug', 1228, 320)                                       # a mug, not a plate: a plate looks just like the Silverware loot
# Kitchen: a shelf and a clock on the back wall, a candle on the table
decor('wall shelf', 1990, 208)
decor('wall clock', 2170, 208)                                # between the window (to 2144) and the fuse box (from 2232)
decor('candle', 2050, 398)
# Hallway: pictures and a clock along the top wall (no extra lights: the camera's hall)
decor('picture', 400, 608)
decor('picture small', 560, 608)
decor('picture', 1150, 608)
decor('wall clock', 1780, 608)
decor('picture', 2140, 608)
# Bathroom: a sconce over the bath (it had no light)
decor('wall sconce', 380, 848)
# Master bedroom: pictures, a candle on the right nightstand, a rug
decor('picture', 790, 848)
decor('picture small', 1020, 848)
decor('candle', 1090, 852)
decor('rug', 820, 1110)
# Entry: a picture
decor('picture small', 1440, 848)
# Study: a lamp on the desk, a candle on the low bookshelf, a picture, a rug
decor('table lamp', 2106, 972)                                # art 2094-2120: centre on the desk art (to 2110) so it draws in front; right of the laptop (to 2094)
decor('candle', 1980, 846)
decor('picture', 1990, 848)
decor('rug', 1900, 1120)
# Outside: porch sconces either side of the front door, a mailbox, pines in the corners
decor('wall sconce', 1290, 1248)
decor('wall sconce', 1398, 1248)
r.stand('o_prop25', 1200, 1330, kind='mailbox')
r.stand('o_prop25', 80, 1410, kind='pine')
r.stand('o_prop25', 2440, 1410, kind='pine')
r.stand('o_prop25', 80, 150, kind='pine')


# ======================================================================= v0.5 art: clutter (G10)
# (art track, review fix) More small things so the rooms get closer to the G10 density: about 1 thing
# per 10,000 room px2 of floor (corridors about half, to keep them clear) and 1 wall-hung item per
# 48 art px of back wall. All o_decor25 (walk-over, never blocks), along the walls, in the corners and
# on tables/desks/dressers, kept away from the patrol routes, the people, the loot, doors, cameras and
# the fuse box. No new lights, so the stealth numbers (style25_light_at) do not change.
# "hung" = on the FOOT of the wall above the room; "on <prop>" = on top of that piece of furniture.
# other (wood) x 200-952, y 192-600: had 15 of 30
decor('picture', 228, 208)   # hung
decor('picture small', 284, 208)   # hung
decor('picture', 600, 208)   # hung
decor('picture small', 680, 208)   # hung
decor('picture', 812, 208)   # hung
decor('wall shelf', 868, 208)   # hung
decor('mug', 390, 392)   # on coffee table
decor('vase', 758, 212)   # on cabinet
decor('plant small', 842, 212)   # on bookshelf low
decor('vase', 864, 212)   # on bookshelf low
decor('plant small', 932, 222)   # floor
decor('books', 236, 246)   # floor
decor('box', 924, 286)   # floor
decor('vase', 932, 350)   # floor
decor('plant small', 220, 358)   # floor
decor('books', 364, 230)   # floor
decor('box', 724, 222)   # floor
decor('vase', 524, 230)   # floor
# other (wood light) x 952-1560, y 192-600: had 13 of 24
decor('picture small', 1028, 208)   # hung
decor('wall clock', 1360, 208)   # hung
decor('picture small', 1416, 208)   # hung
decor('picture small', 1516, 208)   # hung
decor('plant small', 1532, 238)   # floor
decor('books', 980, 246)   # floor
decor('box', 1540, 302)   # floor
decor('vase', 1444, 222)   # floor
decor('plant small', 972, 350)   # floor
decor('books', 1156, 230)   # floor
decor('box', 1348, 222)   # floor
decor('vase', 1308, 230)   # floor
decor('crate', 1220, 222)   # floor
# kitchen (tiles) x 1560-2296, y 192-600: had 9 of 30
decor('picture', 1908, 208)   # hung
decor('picture small', 2036, 208)   # hung
decor('picture small', 2208, 208)   # hung
decor('jar', 1588, 222)   # floor
decor('bottle', 1580, 262)   # floor
decor('plant small', 2196, 222)   # floor
decor('box', 1588, 382)   # floor
decor('jar', 2068, 222)   # floor
decor('bottle', 1964, 222)   # floor
# other (wood) x 200-2296, y 600-840: had 12 of 50
decor('picture', 292, 608)   # hung
decor('wall shelf', 348, 608)   # hung
decor('picture small', 444, 608)   # hung
decor('picture', 496, 608)   # hung
decor('picture small', 708, 608)   # hung
decor('picture', 760, 608)   # hung
decor('wall shelf', 816, 608)   # hung
decor('picture small', 880, 608)   # hung
decor('picture', 932, 608)   # hung
decor('picture small', 988, 608)   # hung
decor('picture small', 1088, 608)   # hung
decor('picture small', 1372, 608)   # hung
decor('picture small', 1472, 608)   # hung
decor('picture', 1524, 608)   # hung
decor('picture small', 1580, 608)   # hung
decor('picture small', 1680, 608)   # hung
decor('plant small', 2182, 620)   # on bookshelf low
decor('vase', 2204, 620)   # on bookshelf low
decor('plant small', 220, 630)   # floor
decor('books', 2276, 630)   # floor
decor('box', 300, 638)   # floor
decor('vase', 2156, 638)   # floor
decor('crate', 364, 630)   # floor
decor('plant small', 2028, 630)   # floor
decor('books', 484, 638)   # floor
decor('box', 580, 638)   # floor
decor('vase', 1820, 630)   # floor
decor('crate', 684, 630)   # floor
decor('plant small', 1740, 630)   # floor
decor('books', 820, 630)   # floor
decor('box', 892, 630)   # floor
decor('plant small', 1604, 630)   # floor
decor('books', 1508, 630)   # floor
decor('box', 1012, 638)   # floor
decor('vase', 1412, 630)   # floor
# bath (tiles) x 200-568, y 840-1240: had 4 of 14
decor('picture', 236, 848)   # hung
decor('picture small', 412, 848)   # hung
decor('jar', 220, 886)   # floor
decor('plant small', 484, 878)   # floor
decor('box', 324, 878)   # floor
decor('bottle', 220, 982)   # floor
# bed (carpet) x 568-1176, y 840-1240: had 10 of 24
decor('picture small', 652, 848)   # hung
decor('picture', 744, 848)   # hung
decor('wall clock', 980, 848)   # hung
decor('picture small', 1060, 848)   # hung
decor('vase', 690, 852)   # on dresser
decor('books', 710, 852)   # on dresser
decor('books', 940, 852)   # on nightstand
decor('books', 1148, 894)   # floor
decor('box', 652, 878)   # floor
decor('plant small', 1156, 934)   # floor
decor('vase', 764, 878)   # floor
# other (wood light) x 1176-1512, y 840-1240: had 3 of 13
decor('plant small', 1492, 894)   # floor
decor('books', 1204, 894)   # floor
decor('box', 1428, 870)   # floor
decor('vase', 1492, 934)   # floor
decor('crate', 1324, 870)   # floor
decor('plant small', 1196, 1022)   # floor
decor('books', 1484, 1030)   # floor
# other (carpet) x 1512-2296, y 840-1240: had 12 of 31
decor('picture small', 1916, 848)   # hung
decor('picture', 2032, 848)   # hung
decor('wall clock', 2088, 848)   # hung
decor('picture small', 2144, 848)   # hung
decor('picture', 2196, 848)   # hung
decor('picture', 2252, 848)   # hung
decor('plant small', 1962, 850)   # on bookshelf low
decor('vase', 1996, 850)   # on bookshelf low
decor('plant small', 1532, 870)   # floor
decor('books', 2188, 870)   # floor
decor('box', 1532, 966)   # floor
decor('vase', 2268, 990)   # floor
decor('crate', 2068, 878)   # floor
decor('plant small', 1932, 870)   # floor


# ======================================================================= v0.5 art: G10 lights and rugs
# (art track, review fix) ART_DIRECTION G10: at least 2 light sources in every room over 4000 art px2
# and a rug in every room over 3000 art px2. Only walk-over o_decor25, against walls or on furniture,
# away from loot and patrol paths. Mostly candles (light radius 14 art px, fire, they stay lit after
# a power cut), so the stealth light (style25_light_at) only changes in a small spot round each one.
# Bathroom (only the sconce): a candle on the end of the bath
decor('candle', 410, 856)
# Entry (only the lamp on the drawers): a sconce on the back wall, left of the archway
decor('wall sconce', 1256, 848)
# Kitchen (no rug): a rug under the kitchen table
decor('rug', 2020, 444)

# ======================================================================= 1.0 floor talk: creaky boards
# (scr_stealth "floor talk") Loose planks (o_decor25 "creak board") in the hall right in front of
# the two locked doors, where you stand to pick them, and on the diagonal from the entry archway
# to the study door. The guard's loop runs along y 690 through the west one. Stepping onto one
# creaks: 140 px walking, 100 px sneaking (tools/reach.py --floor checks where they are).
decor('creak board', 864, 716)    # in front of the master bedroom door
decor('creak board', 1792, 716)   # in front of the study door
decor('creak board', 1660, 670)   # archway -> study door shortcut

r.save(order_after='h_cottage')
