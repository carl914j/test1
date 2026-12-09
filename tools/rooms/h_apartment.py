"""Builds rooms/h_apartment: the third (MEDIUM-HARD) 2.5D house, a luxury penthouse apartment.

README - the level and its intended routes
==========================================
The top floor of a tower: outside the walls there is nothing but the night (no floor). You come
up the stairs to the LANDING, the front door (unlocked) opens into a narrow ENTRY CORRIDOR.
A HALLWAY SPINE runs across the middle. Par 140 s (house_par in scr_score).

  +------------------------------------------+-------------------+
  | LIVING ROOM / KITCHEN (open plan,        | OFFICE            |  B
  | 5 big windows)  wine, cash, TV,          | laptop, SAFE      [door]  A
  | headphones                               | (cash stash)      |  L
  +--archway--+--[camA]--+--archway--+[camB]-+-[LOCKED 3]--------+  C
  | HALLWAY   <---- guard patrol (long loop, also through the living room) ---->  O
  +-----------+----+--[door]--+---[door]---+------[door]---------+  N
  | UTILITY   [LOCK| BATHROOM | BEDROOM 2  | MASTER BEDROOM      |  Y
  | CLOSET    3] E | earrings | tablet     | SLEEPER on the bed, [door] (snow,
  | fuse box  |  N |          |            | watch, necklace     |  dark)
  +-----------+-[front]-------+------------+---------------------+
              LANDING (stairs: EXIT)

  Entry corridor (the column under "E N"): two BLINKING LASERS across it with an offset rhythm
  (both 2 s on / 2 s off; the upper one is off from 1 s after the lower one goes off, so walk
  through the lower one the moment it goes off and the upper one is off when you get there).
  That rhythm only works walking UP. On the way out (down) no walking timing passes both
  beams in one go: go through the upper one when it turns off, then STOP between the beams
  and wait for the lower one to turn off. Sneaking down in one go also works, but only if you
  go through the upper beam in the last second before it comes back on.
  The locked CLOSET door (3 pins) is between the two lasers.

People and security
  * GUARD (patrol, security uniform), one long loop of about 77 s (at 60 fps): hall west end (waits 2 s
    facing the dead end) -> the whole hall east (waits 2 s at the east end) -> back to the right
    archway -> up into the living room (waits 3 s) -> across to the kitchen (waits 2 s) -> back
    to the left archway and down into the hall.
  * SLEEPER on the double bed in the master bedroom. Footsteps within 120 px wake her: sneak.
  * CAMERA A (left of the middle archway) and CAMERA B (right of the right archway) hang on the
    hall's top wall and sweep the hall (4 s per turn, 1 s pause, B is 5 s behind A). Their
    sweeps overlap in the middle of the hall; for about 1 s of every 10 s A looks west while B
    looks east, and the middle of the hall is clear (the gap). The office door is under B.
  * FUSE BOX in the utility closet (behind the locked closet door): kills both cameras, both
    lasers and every lamp. The closet walls muffle its click (200 px, half that through a
    wall): only someone in the corridor by the open closet door would hear it.

Routes
  1. FAST, LIT: time the lasers, up the corridor into the hall while the guard is in the living
     room, cross under the cameras in their gap and pick the office lock (3 pins) while camera B
     looks west. Laptop + safe, out the same way.
  2. POWER CUT: pick the closet lock between the lasers (stand clear of the upper beam), cut the
     power, then the hall is dark and the cameras and lasers are dead: only the guard is left.
  3. DARK SIDE ROUTE: through the master bedroom door, sneak past the sleeper to the balcony
     door, along the snowy balcony (dark, nobody looks there) and in through the office's
     balcony door - no lock to pick, no camera on the office door.
  The bedrooms and the bathroom hold small loot; the living room/kitchen is the guard's.
  Leave through the front door and down the stairs (the exit on the landing): stop between the
  two corridor lasers on the way down (see above).

    python3 tools/rooms/h_apartment.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'h_apartment', 2560, 1600)   # same view/port as test25: 960x540 -> 1920x1080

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
# Outer walls: top foot y 192-208, bottom foot y 1296-1312, left x 192-208, right x 2288-2304.
# Top band y 208-656 (the hall's top wall has its foot at y 656-672), the hall y 672-896,
# the hall's bottom wall y 896-912, bottom band y 912-1296.
# The balcony is outside the right wall: x 2304-2480, with a parapet at x 2480-2496.
# The landing is below the front door: x 448-880, y 1312 down to the bottom of the room.

# --- Floors (nothing outside the walls: the tower drops away into the night)
r.rect('o_floor25', 200, 200, 768, 664, style='tiles')         # kitchen end of the open plan
r.rect('o_floor25', 768, 200, 1592, 664, style='wood')         # living room end
r.rect('o_floor25', 1592, 200, 2296, 664, style='carpet')      # office
r.rect('o_floor25', 200, 664, 2296, 904, style='wood light')   # hallway
r.rect('o_floor25', 200, 904, 568, 1304, style='tiles')        # utility closet
r.rect('o_floor25', 568, 904, 760, 1304, style='wood light')   # entry corridor
r.rect('o_floor25', 760, 904, 1112, 1304, style='tiles')       # bathroom
r.rect('o_floor25', 1112, 904, 1592, 1304, style='carpet')     # bedroom 2
r.rect('o_floor25', 1592, 904, 2296, 1304, style='carpet')     # master bedroom
r.rect('o_floor25', 2296, 192, 2496, 1312, style='snow')       # balcony
r.rect('o_floor25', 440, 1304, 888, 1600, style='tiles')       # landing

# --- Outer walls
hwall(192, 1600, 192, 'panel', windows=5)       # living room / kitchen: the big windows
hwall(1600, 2304, 192, 'olive', windows=2)      # office
vwall(192, 208, 1296, 'siding')                 # left
vwall(2288, 208, 352, 'siding')                 # right: office balcony door y 352-480
vwall(2288, 480, 1040, 'siding')                #        master bedroom balcony door y 1040-1168
vwall(2288, 1168, 1296, 'siding')
hwall(192, 632, 1296, 'panel')                  # front: the front door x 632-696
hwall(696, 2304, 1296, 'panel')
# Balcony parapet
hwall(2304, 2496, 192, 'siding')
vwall(2480, 208, 1296, 'siding')
hwall(2304, 2496, 1296, 'siding')
# Landing (the stairwell walls)
vwall(432, 1312, 1600, 'panel')
vwall(880, 1312, 1600, 'panel')

# --- The hall's top wall (its face looks into the hall)
hwall(208, 800, 656, 'stripes')        # left archway x 800-944
hwall(944, 1300, 656, 'stripes')       # right archway x 1300-1444
hwall(1444, 1700, 656, 'stripes')      # office door x 1700-1764
hwall(1764, 2288, 656, 'stripes')
vwall(1584, 208, 656, 'olive')         # living room | office (solid)

# --- The hall's bottom wall (faces look into the bottom rooms)
hwall(208, 576, 896, 'brick')          # closet (the fuse box hangs on it); corridor opening x 576-752
hwall(752, 880, 896, 'brick')          # bathroom door x 880-944
hwall(944, 1300, 896, 'panel')         # bedroom 2 door x 1300-1364
hwall(1364, 1900, 896, 'panel')        # master bedroom door x 1900-1964
hwall(1964, 2288, 896, 'olive')
vwall(560, 912, 1024, 'brick')         # closet | corridor, closet door y 1024-1152
vwall(560, 1152, 1296, 'brick')
vwall(752, 912, 1296)                  # corridor | bathroom (solid)
vwall(1104, 912, 1296)                 # bathroom | bedroom 2 (solid)
vwall(1584, 912, 1296)                 # bedroom 2 | master bedroom (solid)

# --- Doors (phase B)
r.rect('o_door25', 632, 1296, 696, 1312, vertical=False, style='panel')                  # front door
r.rect('o_door25', 560, 1024, 576, 1152, locked=True, pins=3, vertical=True, style='brick')   # closet
r.rect('o_door25', 1700, 656, 1764, 672, locked=True, pins=3, vertical=False, style='stripes')  # office
r.rect('o_door25', 880, 896, 944, 912, vertical=False, style='brick')                    # bathroom
r.rect('o_door25', 1300, 896, 1364, 912, vertical=False, style='panel')                  # bedroom 2
r.rect('o_door25', 1900, 896, 1964, 912, vertical=False, style='olive')                  # master bedroom
r.rect('o_door25', 2288, 352, 2304, 480, vertical=True, style='siding')                  # office -> balcony
r.rect('o_door25', 2288, 1040, 2304, 1168, vertical=True, style='siding')                # bedroom -> balcony

# --- Kitchen end (x 208-768, y 208-560 visible; the bottom 96 px hide behind the hall wall)
prop('fridge', 250, 246)
prop('counter', 370, 250)
prop('stove', 490, 250)
prop('counter', 630, 250)
prop('table', 360, 470)
prop('chair', 290, 462)
prop('chair', 430, 462, flip=True)
r.add('o_light25', 360, 400, radius=70, colour='warm', intensity=0.8)

# --- Living room end (x 768-1584)
prop('bookshelf', 820, 252)
prop('floor lamp', 900, 240)
prop('tv desk', 1150, 262)
prop('plant', 1060, 232)
prop('plant', 1240, 232)
prop('clock', 1330, 248)
prop('bookshelf dark', 1470, 250)
decor('rug', 1150, 524)
prop('coffee table', 1150, 496)
prop('sofa', 1150, 548)
prop('armchair side', 1020, 520)
prop('armchair side', 1280, 520, flip=True)

# --- Office (x 1600-2288)
prop('bookshelf', 1660, 252)
prop('bookshelf dark', 1760, 250)
prop('clock', 1850, 248)
prop('desk', 2120, 380)
prop('chair', 2120, 410)
prop('plant', 2250, 232)
prop('armchair', 1700, 520)
# The safe: x 1886-1934, y 446-474 (o_safe's origin is its middle), well clear of every wall.
r.add('o_safe', 1910, 460, 48 / 64, 28 / 64, item_name='Cash stash', item_value=2000, pins=3)

# --- Hallway (x 208-2288, y 672-896; props stand against its top wall)
prop('coat rack', 250, 684)
prop('plant', 760, 684)
prop('drawers', 1120, 690)
decor('table lamp', 1120, 662)
prop('mirror', 1520, 690)
prop('plant', 1820, 684)
prop('bookshelf low', 2200, 700)
decor('rug long', 1372, 860)
# The hall light by the corridor junction: entering the hall is lit (cut the power for the dark).
r.add('o_light25', 664, 760, radius=80, colour='white', intensity=0.8)
r.add('o_light25', 1600, 760, radius=70, colour='white', intensity=0.6)

# --- Utility closet (x 208-560, y 912-1296)
prop('bookshelf low', 470, 942)
prop('ironing board', 300, 1060)
prop('drawers', 240, 940)

# --- Entry corridor (x 576-752)
prop('coat rack', 600, 950)
decor('rug long', 664, 1120)

# --- Bathroom (x 768-1104)
prop('bath', 840, 950)
prop('toilet', 950, 944)
prop('sink', 1060, 936)
decor('rug oval', 930, 1100)

# --- Bedroom 2 (guest room, x 1120-1584)
prop('bed single', 1210, 980)
prop('nightstand', 1150, 940)
prop('wardrobe', 1540, 960)
prop('desk', 1440, 1120)
prop('chair', 1440, 1150)

# --- Master bedroom (x 1600-2288)
prop('nightstand', 1730, 940)
decor('table lamp', 1730, 902)
prop('bed double', 1800, 1010)          # the sleeper's bed (feet of a sleeper on a bed: ax, ay - 26)
prop('nightstand', 1870, 940)
prop('dresser', 2060, 950)
prop('wardrobe', 2140, 956)
prop('mirror', 2220, 954)
prop('armchair', 2120, 1160)
decor('rug', 1820, 1130)

# --- Balcony (x 2304-2480): a couple of plants in the snow, no light at all
prop('plant', 2420, 300)
prop('plant', 2420, 900)

# --- Loot (9 items + the safe: $5320 in all)
item('Wine', 120, 370, 236)            # kitchen counter
item('Cash', 250, 360, 450)            # kitchen table
item('TV', 400, 1150, 240)             # living room, on the TV desk
item('Headphones', 200, 1150, 480)     # coffee table
item('Laptop', 700, 2120, 330)         # office desk
item('Earrings', 250, 1000, 966)       # bathroom, by the sink (y >= 960: out of reach from the hall)
item('Tablet', 300, 1440, 1080)        # bedroom 2 desk
item('Watch', 450, 1870, 962)          # master bedroom, in front of the nightstand next to the sleeper
item('Necklace', 500, 2060, 966)       # master bedroom, in front of the dresser
item('Drill', 150, 300, 1040)          # utility closet, on the ironing board

# --- People (stand() takes the feet: bottom middle)
r.stand('o_npc25', 1800, 984, kind='sleeper', facing='down')
r.stand('o_npc25', 400, 766, kind='patrol', facing='left', outfit='guard',
        route='400,760,2; 2180,760,2; 1372,760,0; 1372,400,3; 560,400,2; 872,400,0; 872,760,0')

# --- Security (phase C)
# Cameras on the hall's top wall, sweeping the hall. B runs 5 s behind A (offset), so for about
# a second of every 10 A looks west while B looks east and the middle of the hall is clear.
r.rect('o_camera25', 1032, 656, 1048, 672, angle_a=200, angle_b=340, sweep_time=4, wait=1, range=380, offset=0)
r.rect('o_camera25', 1572, 656, 1588, 672, angle_a=200, angle_b=340, sweep_time=4, wait=1, range=380, offset=5)
# Two blinking lasers across the entry corridor: 2 s on, 2 s off; the upper one is shifted by
# 3 s, so it is off from 1 s after the lower one switches off (time to walk up the corridor).
r.rect('o_laser25', 576, 1166, 752, 1170, blink=True, on_time=2, off_time=2, offset=0)
r.rect('o_laser25', 576, 974, 752, 978, blink=True, on_time=2, off_time=2, offset=3)
# The fuse box on the closet's top wall (used from the closet floor below it).
r.rect('o_fusebox25', 380, 896, 404, 912)

# --- The landing: a lamp, the stairs down (the exit) and the burglar
r.add('o_light25', 664, 1380, radius=70, colour='white', intensity=0.7)
r.add('o_exit', 600, 1536, 4.0, 1.0)
r.add('o_player', 650, 1440)

r.save(order_after='h_townhouse')
