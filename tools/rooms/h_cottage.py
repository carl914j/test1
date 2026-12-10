"""Builds rooms/h_cottage: the first (EASY) 2.5D house, a small snowy cottage.

README - the level and its intended routes
==========================================
Four rooms. Front door (an open doorway) in the middle of the bottom wall, a back doorway in
the kitchen's left wall. Par 75 s (house_par in scr_score).

        +-----------------+--------------------------------+
        | KITCHEN (tiles) | BEDROOM (carpet, dark)          |
   back   cash + wine on  |  laptop on the desk,            |
   door   the table,      |  watch by the nightstand next   |
        | patrol's fridge |  to the SLEEPER on the bed      |
        +--doorway--------+---[LOCKED 2 pins]---+----------+
        | LIVING ROOM (wood): fireplace, sofa,   | BATHROOM |
        | TV ($300); floor lamp by the bedroom   [door]     |
        | door                                   | necklace |
        +-----------[front door]-----------------+----------+
                         EXIT (outside)

People
  * Mum, the PATROL, fetches a snack: she walks the straight line between the fridge (kitchen,
    waits 3 s facing the fridge = facing UP) and the sofa (living room, waits 4 s facing DOWN,
    her eyes at about (440,660)). Walking down she looks down the living room, walking up she
    looks up into the kitchen. One full trip is about 17 s.
  * Dad, the SLEEPER, lies on the bed in the bedroom. The bedroom is carpet: walking footsteps
    there carry only 70 px (120 px on wood, 160 px on tiles: floor talk, scr_stealth), so only the
    last steps next to the bed need sneaking.
No cameras, no lasers.

Routes (the lesson: watch a rhythm, use the dark, pick your first lock)
  1. FAST, LIT: in through the front door while Mum is in the kitchen (facing the fridge), grab
     the TV, go right past the floor lamp and pick the bedroom lock (2 pins). Mum on her way
     down cannot see the bedroom door (it is outside her cone). The danger is her WALK down the
     living room: her cone sweeps the whole middle of the room. Once she waits at the sofa the
     front door is out of her range and the TV is just outside her cone - only its lower-left
     side is watched (and the sofa end hides part of that), so grab it from the right or above.
  2. DARK, SLOW: walk round the cottage in the snow to the back doorway. Steal the wine and the
     cash in the kitchen while Mum is at the sofa (her back to the kitchen), hide behind the
     table or in the strip behind the bottom kitchen wall while she comes back.
     The armchair and the cabinet on the dark right-hand side are places to wait unseen.
  3. Bathroom (unlocked door, quiet creak): the necklace on the sink, out of everyone's sight.
  In the bedroom: sneak (Shift) to the watch next to Dad, the laptop on the desk is far enough
  away to walk. Leave through the front door to the exit.

    python3 tools/rooms/h_cottage.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'h_cottage', 1536, 1216)   # same view/port as test25: 960x540 -> 1920x1080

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


# --- Layout (room pixels). Outer walls: top foot y 192-208, bottom foot y 960-976,
# left x 192-208, right x 1328-1344. The divider between the back rooms (kitchen, bedroom)
# and the front rooms (living room, bathroom) has its foot at y 528-544.

# --- Floors
r.rect('o_floor25', 0, 0, 1536, 1216, style='snow')
r.rect('o_floor25', 200, 192, 648, 536, style='tiles')        # kitchen
r.rect('o_floor25', 648, 192, 1336, 536, style='carpet')      # bedroom
r.rect('o_floor25', 200, 536, 1016, 968, style='wood')        # living room
r.rect('o_floor25', 1016, 536, 1336, 968, style='tiles')      # bathroom

# --- Outer walls
hwall(192, 640, 192, 'brick', windows=1)                      # kitchen back wall
hwall(640, 1344, 192, 'stripes', windows=2)                   # bedroom back wall
# The back doorway is the gap y 272-416. A vertical wall is drawn 96 px taller upwards, so the
# lower piece's top covers y 320-416 on screen and about 48 px of floor shows through the gap.
vwall(192, 208, 272, 'siding')                                # left wall, above the back doorway
vwall(192, 416, 960, 'siding')                                # left wall, below it
vwall(1328, 208, 960, 'siding')                               # right wall
hwall(192, 560, 960, 'siding', windows=1)                     # front wall, left of the door
hwall(624, 1344, 960, 'siding', windows=2)                    # front wall, right of the door

# --- Inner walls
hwall(208, 400, 528, 'olive')                                 # divider: kitchen doorway x 400-480
hwall(480, 848, 528, 'olive')                                 #          bedroom door x 848-912
hwall(912, 1008, 528, 'olive')
hwall(1008, 1328, 528, 'brick')                               # over the bathroom (tiled)
vwall(640, 208, 528, 'brick')                                 # kitchen | bedroom (solid)
vwall(1008, 544, 656)                                         # living room | bathroom
vwall(1008, 784, 960)                                         #   (door y 656-784)

# --- Doors (phase B)
# Living room -> bedroom: locked, 2 pins, in the divider (seen from the front).
r.rect('o_door25', 848, 528, 912, 544, locked=True, pins=2, vertical=False, style='olive')
# Living room -> bathroom: unlocked (quiet creak).
r.rect('o_door25', 1008, 656, 1024, 784, vertical=True, style='olive')

# --- Kitchen (x 208-640, y 208-528; the bottom 96 px hide behind the divider's face)
prop('counter', 300, 240)
prop('stove', 405, 240)
prop('fridge', 466, 236)
prop('plant', 610, 222)
prop('table', 300, 400)
prop('chair', 232, 394)
prop('chair', 368, 394, flip=True)
r.add('o_light25', 300, 330, radius=60, colour='warm', intensity=0.8)   # v0.5 art: radius 70 x 0.85 (ART_DIRECTION G6)

# --- Bedroom (x 656-1328, y 208-528)
prop('wardrobe', 690, 228)
prop('dresser', 760, 230)
prop('nightstand', 930, 230)
decor('table lamp', 930, 192)          # on the left nightstand: the only light in here
prop('bed double', 1000, 300)          # Dad sleeps on it (feet of a sleeper on a bed: ax, ay - 26)
prop('nightstand', 1070, 230)
prop('desk', 1220, 300)
prop('chair', 1220, 336)
prop('mirror', 1300, 220)

# --- Living room (x 208-1008, y 544-960; the bottom 96 px hide behind the front wall)
prop('plant', 232, 562)
prop('fireplace', 320, 572)
prop('clock', 540, 564)
prop('bookshelf dark', 650, 566)
prop('floor lamp', 790, 556)
decor('rug', 560, 742)
prop('sofa side', 440, 770)
prop('coffee table', 560, 726)
prop('armchair side', 680, 750, flip=True)
prop('tv desk', 560, 852)
# The dark right-hand side: somewhere to wait out of sight on the way to the bedroom door.
prop('cabinet', 962, 566)
prop('armchair', 880, 690)
prop('drawers', 985, 840)

# --- Bathroom (x 1024-1328, y 544-960)
prop('bath', 1090, 574)
prop('toilet', 1180, 568)
prop('sink', 1270, 562)
decor('rug oval', 1170, 720)

# --- Loot (6 items, $1790 in all)
item('Cash', 150, 300, 380)            # kitchen table
item('Wine', 90, 330, 360)             # kitchen table, next to the cash (not by the back wall:
                                       # loot within 52 px of an outer wall can be grabbed from the snow)
item('Watch', 400, 1070, 270)          # bedroom: in front of the nightstand, right next to the sleeper
item('Laptop', 600, 1220, 276)         # bedroom desk
item('TV', 300, 560, 820)              # living room, on the TV desk
item('Necklace', 250, 1270, 550)       # bathroom sink

# --- People (stand() takes the feet: bottom middle)
# Dad asleep on the bed in the bedroom.
r.stand('o_npc25', 1000, 274, kind='sleeper', facing='down')
# Mum fetching a snack: fridge (kitchen) <-> sofa (living room), straight through the doorway.
r.stand('o_npc25', 440, 326, kind='patrol', facing='up', outfit='house',
        route='440,320,3; 440,660,4')

# --- Porch light, the exit and the burglar
# (v0.5 art: the bare porch light is now a wall sconce beside the door, see the dressing below)
r.add('o_exit', 560, 1136, 2.0, 1.0)
r.add('o_player', 578, 1060)

# ======================================================================= v0.5 art: dressing
# (art track, ART_DIRECTION G10 / 3.5) Walk-over decor only (o_decor25: it never blocks the
# burglar or the patrol), plus pines and a fence out in the snow away from the routes.
# Things hung on a wall stand on the FOOT of their wall: (x, the y of the foot's bottom edge).
# Kitchen: a shelf and a clock on the back wall, a candle and a plate on the table, a rug
decor('wall shelf', 560, 208)
decor('wall clock', 250, 208)
decor('candle', 268, 368)
# (no plate: the table is full with the candle, the Cash and the Wine, and a plate here covered the Cash)
decor('rug oval', 300, 424)
# Bedroom: pictures on the back wall, a sconce by the desk, a rug, a mug on the desk
decor('picture', 760, 208)
decor('wall clock', 1250, 208)
decor('wall sconce', 1100, 208)
decor('rug', 1150, 420)
decor('mug', 1244, 262)
# Living room: pictures either side, a mug and a book on the coffee table
decor('picture small', 380, 544)
decor('picture', 720, 544)
decor('mug', 548, 712)
decor('book open', 574, 714)
decor('books', 985, 812)
# Bathroom: a sconce between the toilet and the sink
decor('wall sconce', 1225, 544)
decor('jar', 1100, 552)
# Outside: the porch light is a sconce beside the front door (it replaces the bare light
# above), a mailbox, pines in the corners and a low fence along the bottom of the yard.
decor('wall sconce', 536, 976)
r.stand('o_prop25', 470, 1070, kind='mailbox')
r.stand('o_prop25', 70, 1180, kind='pine')
r.stand('o_prop25', 1470, 1180, kind='pine')
r.stand('o_prop25', 1470, 300, kind='pine')
for _x in range(704, 1472, 64):
    r.stand('o_prop25', _x + 32, 1208, kind='fence')
    r.stand('o_decor25', _x + 32, 1208, kind='string lights')


# ======================================================================= v0.5 art: clutter (G10)
# (art track, review fix) More small things so the rooms get closer to the G10 density: about 1 thing
# per 10,000 room px2 of floor (corridors about half, to keep them clear) and 1 wall-hung item per
# 48 art px of back wall. All o_decor25 (walk-over, never blocks), along the walls, in the corners and
# on tables/desks/dressers, kept away from the patrol routes, the people, the loot, doors, cameras and
# the fuse box. No new lights, so the stealth numbers (style25_light_at) do not change.
# "hung" = on the FOOT of the wall above the room; "on <prop>" = on top of that piece of furniture.
# kitchen (tiles) x 200-648, y 192-536: had 12 of 15
decor('picture small', 508, 208)   # hung
decor('picture small', 608, 208)   # hung
decor('jar', 628, 246)   # floor
decor('bottle', 564, 222)   # floor
decor('crate', 228, 278)   # floor
# bed (carpet) x 648-1336, y 192-536: had 13 of 23
decor('picture', 868, 208)   # hung
decor('picture small', 964, 208)   # hung
decor('picture', 1016, 208)   # hung
decor('picture small', 1072, 208)   # hung
decor('vase', 750, 212)   # on dresser
decor('books', 770, 212)   # on dresser
decor('books', 920, 212)   # on nightstand
decor('books', 1060, 212)   # on nightstand
decor('books', 1200, 250)   # on desk
decor('mug', 1220, 250)   # on desk
decor('books', 1316, 246)   # floor
decor('plant small', 668, 254)   # floor
decor('books', 796, 222)   # floor
decor('box', 1156, 230)   # floor
# other (wood) x 200-1016, y 536-968: had 17 of 35
decor('picture', 236, 544)   # hung
decor('picture small', 580, 544)   # hung
decor('picture small', 760, 544)   # hung
decor('vase', 960, 548)   # on cabinet
decor('books', 220, 582)   # floor
decor('box', 364, 566)   # floor
decor('vase', 220, 710)   # floor
decor('crate', 756, 566)   # floor
decor('plant small', 484, 566)   # floor
decor('books', 708, 566)   # floor
decor('box', 580, 566)   # floor
# bath (tiles) x 1016-1336, y 536-968: had 6 of 13
decor('picture', 1060, 544)   # hung
decor('wall shelf', 1116, 544)   # hung
decor('bottle', 1316, 566)   # floor
decor('jar', 1308, 686)   # floor
decor('plant small', 1308, 766)   # floor


# ======================================================================= v0.5 art: G10 lights and rugs
# (art track, review fix) ART_DIRECTION G10: at least 2 light sources in every room over 4000 art px2
# and a rug in every room over 3000 art px2. Only walk-over o_decor25, against walls or on furniture,
# away from loot and patrol paths. Mostly candles (light radius 14 art px, fire, they stay lit after
# a power cut), so the stealth light (style25_light_at) only changes in a small spot round each one.
# Bathroom (only the sconce): a candle on the end of the bath
decor('candle', 1070, 556)

# ======================================================================= 1.0 floor talk: creaky boards
# (scr_stealth "floor talk") Loose planks (o_decor25 "creak board", drawn as a thin seam with two
# nails) on the wood of the living room, on the lines a hurried burglar takes. Stepping onto one
# creaks: 140 px walking, 100 px sneaking (half a "?" / a quarter). Kept 24+ px off the walls,
# off the doorways, the patrol points and the loot (tools/reach.py --floor checks it).
# The door -> TV line, left of the TV: Mum waiting at the sofa (440,660) hears a WALKING creak
# here (137 px), not a sneaking one.
decor('creak board', 500, 778)
# On the way up the dark right-hand side to the locked bedroom door, by the armchair.
decor('creak board', 820, 620)

r.save(order_after='test25')
