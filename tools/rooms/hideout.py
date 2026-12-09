"""Builds rooms/hideout: the burglar's den between runs, in the 2.5D night look (phase F).

A small brick-walled basement/garage: a lounge corner (sofa, rug, coffee table, armchair) on the
left, the PLANNING BOARD (o_board25, a cork board on the top wall's face) next to it, a workbench
(counter with a lamp), cabinets and a planning table on the right, the STASH safe (o_stash25)
in the bottom right corner, and the front door at the bottom leading out into the snow, where
the START zone (o_exit) is. Nobody else is here: no people, cameras or lasers.

    E at the board  -> the planning panel (upgrades, ENTER starts a run)   see scr_hideout
    next to stash   -> shows stash, reputation and best time
    out the door    -> a fresh run (run_start) and the route map

    python3 tools/rooms/hideout.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'hideout', 1024, 768)

r.add('o_world25', 16, 16)          # night, darkness 0.75, snow (the defaults, as in test25)

# --- Floors: snow outside, wood in the den, tiles under the workbench side
r.rect('o_floor25', 0, 0, 1024, 768, style='snow')
r.rect('o_floor25', 160, 224, 608, 576, style='wood')
r.rect('o_floor25', 608, 224, 864, 576, style='tiles')
r.rect('o_floor25', 432, 576, 528, 592, style='wood')       # the doorway

# --- Walls (rectangles are the walls' feet). Front door: the gap x 432-528 in the bottom wall.
r.rect('o_wall25', 144, 208, 880, 224, style='brick')
r.rect('o_wall25', 144, 224, 160, 576, style='brick')
r.rect('o_wall25', 864, 224, 880, 576, style='brick')
r.rect('o_wall25', 144, 576, 432, 592, style='siding', windows=1)
r.rect('o_wall25', 528, 576, 880, 592, style='siding', windows=1)

# --- Along the top wall: plant, the planning board, a floor lamp lighting it, a bookshelf
r.stand('o_prop25', 182, 250, kind='plant')
# The planning board: a block on the foot of the top wall (like a fuse box), 48 art px wide.
# It is used from the floor below it, so nothing stands in front of it.
r.rect('o_board25', 224, 208, 320, 224)
r.stand('o_prop25', 346, 250, kind='floor lamp')
r.stand('o_prop25', 420, 252, kind='bookshelf')

# --- The workshop side: workbench (counter) with a lamp on it, cabinet and drawers
r.stand('o_prop25', 640, 256, kind='counter')
r.stand('o_decor25', 592, 226, kind='table lamp')
r.stand('o_prop25', 764, 252, kind='cabinet')
r.stand('o_prop25', 824, 250, kind='drawers')
# The planning table with two chairs
r.stand('o_prop25', 712, 400, kind='table')
r.stand('o_prop25', 642, 396, kind='chair')
r.stand('o_prop25', 782, 396, kind='chair', flip=True)

# --- The lounge corner: rug, couch, coffee table, armchair, a lamp
r.stand('o_decor25', 300, 474, kind='rug')
r.stand('o_prop25', 300, 420, kind='sofa pillows')
r.stand('o_prop25', 300, 466, kind='coffee table')
r.stand('o_prop25', 208, 418, kind='floor lamp')
r.stand('o_prop25', 396, 456, kind='armchair side', flip=True)

# --- The stash: a safe in the bottom right corner (spr_block rectangle = where it stands)
r.rect('o_stash25', 792, 440, 840, 468)

# --- Extra lights: over the stash, and a cold lamp outside the front door
r.add('o_light25', 816, 400, radius=50, colour='warm', intensity=0.7)
r.add('o_light25', 480, 640, radius=70, colour='cool', intensity=0.8)

# --- The planning panel's controller (no sprite, draws only on the HUD)
r.add('o_hideout', 0, 0)

# --- Out the front door: START (a fresh run, then the route map)
r.rect('o_exit', 432, 624, 528, 672)

# --- The burglar starts inside, below the planning board (0.5 map track: was (466, 460), right
#     above the front door, so the first step down walked straight out to START)
r.add('o_player', 272, 300)

r.save()
