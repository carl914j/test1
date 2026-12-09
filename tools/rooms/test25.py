"""Builds rooms/test25: the 2.5D test house (living room, kitchen, bathroom) plus the
stealth test people (phase A): a sleeper by the sofa, two talkers at the kitchen table and
a guard patrolling the living room, plus (phase B) an unlocked door to the kitchen, a locked
door to the bathroom and a safe with jewels in the bathroom, plus (phase C) a security camera
in the kitchen, a blinking laser across the front doorway, a static laser in front of the safe
and a fuse box on the outside wall next to the front door.

    python3 tools/rooms/test25.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'test25', 1600, 1152)

r.add('o_world25', 16, 16)

# --- Floors
r.rect('o_floor25', 0, 0, 1600, 1152, style='snow')
r.rect('o_floor25', 208, 256, 896, 928, style='wood')        # living room
r.rect('o_floor25', 896, 256, 1392, 576, style='tiles')      # kitchen
r.rect('o_floor25', 896, 576, 1392, 912, style='carpet')     # bathroom

# --- Walls (rectangles are the walls' feet)
r.rect('o_wall25', 192, 256, 896, 272, style='olive', windows=2)
r.rect('o_wall25', 896, 256, 1408, 272, style='brick', windows=1)
r.rect('o_wall25', 192, 272, 208, 912, style='siding')
r.rect('o_wall25', 1392, 272, 1408, 912, style='siding')
r.rect('o_wall25', 192, 912, 560, 928, style='siding', windows=1)
r.rect('o_wall25', 624, 912, 1408, 928, style='siding', windows=2)
r.rect('o_wall25', 880, 272, 896, 400, style='olive')
r.rect('o_wall25', 880, 560, 896, 688, style='olive')
r.rect('o_wall25', 880, 848, 896, 912, style='olive')
r.rect('o_wall25', 896, 560, 1392, 576, style='stripes')

# --- Doors (phase B): each one exactly fills the doorway gap of the vertical wall x 880-896.
# Living room -> kitchen: unlocked (E opens it with a quiet creak).
r.rect('o_door25', 880, 400, 896, 560, vertical=True, style='olive')
# Living room -> bathroom: locked, 3 pins (E picks it, F kicks it in - loud!).
r.rect('o_door25', 880, 688, 896, 848, vertical=True, locked=True, pins=3, style='olive')

# --- Living room
r.add('o_prop25', 224, 268, kind='plant')
r.add('o_prop25', 284, 264, kind='clock')
r.add('o_prop25', 404, 268, kind='fireplace')
r.add('o_prop25', 564, 268, kind='bookshelf dark')
r.add('o_prop25', 684, 262, kind='floor lamp')
r.add('o_prop25', 804, 272, kind='nightstand')
r.add('o_decor25', 804, 234, kind='table lamp')
r.add('o_decor25', 434, 578, kind='rug')
r.add('o_prop25', 434, 558, kind='coffee table')
r.add('o_prop25', 314, 596, kind='sofa side')
r.add('o_prop25', 556, 572, kind='armchair side', flip=True)
r.add('o_prop25', 434, 728, kind='tv desk')
# A wardrobe against the top wall between the floor lamp and the nightstand (0.5: hide in it
# with E). The guard walks past it: hide when he comes, but not while he can see you.
r.add('o_prop25', 736, 268, kind='wardrobe')

# --- Kitchen
r.add('o_prop25', 984, 280, kind='counter')
r.add('o_prop25', 1094, 280, kind='stove')
r.add('o_prop25', 1184, 274, kind='fridge')
r.add('o_prop25', 1284, 268, kind='plant')
r.add('o_prop25', 1134, 408, kind='table')
r.add('o_prop25', 1064, 402, kind='chair')
r.add('o_prop25', 1204, 402, kind='chair', flip=True)

# --- Bathroom
r.add('o_prop25', 964, 594, kind='bath')
r.add('o_prop25', 1084, 588, kind='toilet')
r.add('o_prop25', 1184, 584, kind='sink')
r.add('o_decor25', 1074, 692, kind='rug oval')

# --- Loot
r.add('o_item', 440, 558, 0.625, 0.625, item_name='Laptop', item_value=900)
r.add('o_item', 1140, 390, 0.625, 0.625, item_name='Cash', item_value=400)
# (loot stays > 54 px from the far side of any wall: the game has no wall check for
# grabbing an o_item, see reach.py)
r.add('o_item', 1180, 620, 0.625, 0.625, item_name='Watch', item_value=650)

# --- A safe in the bathroom, against the right wall (phase B). o_safe's sprite is 64x64 with
# its origin in the middle, so x, y is the centre and the scale is size / 64.
r.add('o_safe', 1368, 610, 48 / 64, 28 / 64, item_name='Jewels', item_value=2500, pins=3)

# --- Extra lights
r.add('o_light25', 592, 940, radius=60, colour='warm')
r.add('o_light25', 1150, 360, radius=80, colour='warm', intensity=0.8)

# --- People (phase A: stealth). stand() takes where the feet are (bottom middle).
# Dad asleep on the floor by the sofa, just below the laptop's coffee table:
# grab the laptop from above, or sneak (Shift) when you come from below.
r.stand('o_npc25', 390, 676, kind='sleeper', facing='down')
# Two people chatting between the counter and the kitchen table, facing each other.
# (The strip below the table is hidden behind the bathroom wall's face: people standing
# there could not be seen, but the burglar can sneak there, shielded by the table.)
# The left one chats 5 s, then glances at the doorway for 2 s (every 7 s); the right one chats
# 7 s, then glances down past the table for 2 s (every 9 s).
r.stand('o_npc25', 1086, 372, kind='talker', facing='right', look_every=5, look_dir='left', outfit='house')
r.stand('o_npc25', 1214, 372, kind='talker', facing='left', look_every=7, look_dir='down', outfit='dress')
# A guard walking a loop on the right side of the living room (clockwise, feet positions).
r.stand('o_npc25', 640, 406, kind='patrol', facing='right',
        route='640,400,2; 820,400,1; 820,760,2; 640,760,1')

# --- Security (phase C, see scr_security)
# A camera high up in the top-right corner of the kitchen (on the foot of the kitchen's top
# wall, right of the plant), sweeping from the left (195) down to straight down (265): it
# guards the cash on the table. 4 s per turn, 1 s pause at each end.
r.rect('o_camera25', 1344, 256, 1360, 272, angle_a=195, angle_b=265, sweep_time=4, wait=1, range=320)
# A blinking laser across the front doorway (the gap x 560-624 in the bottom wall): 2 s on,
# 2 s off. The posts stand just inside the gap. Wait for it to go off, then walk through.
r.rect('o_laser25', 564, 916, 620, 920, blink=True, on_time=2, off_time=2, offset=0)
# A static laser in the bathroom, from the top wall down to y 720, left of the safe:
# walk round its bottom end to reach the safe from the right.
r.rect('o_laser25', 1296, 580, 1300, 720)
# The fuse box on the outside of the front wall, just right of the front door. Cutting the
# power switches the camera and both lasers off (and every lamp in the house).
r.rect('o_fusebox25', 656, 912, 680, 928)

# --- Exit and the burglar
r.add('o_exit', 560, 1088, 2.0, 1.0)
r.add('o_player', 576, 1010)

r.save()
