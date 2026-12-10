"""Builds rooms/hideout: the burglar's base between runs, in the 2.5D night look.

v0.5 (art track): dressed like the owner's reference picture (/home/user/gm-tools/reference.png,
"Your Base"): a small cluttered house in a snowy fenced yard at night. See ART_DIRECTION.md.

        pines       fence with string lights                               pines
      +------------------+------------+------------------------------+
      | BEDROOM (carpet) | BATH       | OFFICE (wood): PLANNING BOARD |
      | bed, wardrobe    | (tiles)    | on the back wall, desk, map   |
      | nightstand+lamp  | toilet,sink| table, STASH in the corner    |
      +---doorway--------+--doorway---+-----------doorway------------+
      | WORKSHOP  |  LIVING ROOM (wood): fireplace, sofa, TV, fridge,  |
      | bench,    |  kitchen corner, floor lamp                        |
      | toolbox   doorway                                            |
      +-----------+-------------[front door]-------------------------+
         barrel fire, tyres      mailbox | Christmas tree       street lamp
                                 START (o_exit)
      fence with string lights ..... gap ..... fence

    E at the board  -> the planning panel (upgrades, ENTER starts a run)   see scr_hideout
    next to stash   -> shows stash, reputation and best time
    out the door    -> a fresh run (run_start) and the route map
Nobody else is here: no people, cameras or lasers. Every doorway is an open gap (no o_door25).

    python3 tools/rooms/hideout.py         (then: python3 tools/reach.py hideout)
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'hideout', 1408, 1056)

r.add('o_world25', 16, 16)          # night, darkness 0.75, snow (the defaults, as in test25)


def hwall(x1, x2, y, style, windows=0):
    """A horizontal wall whose foot is the strip y .. y+16."""
    r.rect('o_wall25', x1, y, x2, y + 16, style=style, windows=windows)


def vwall(x, y1, y2, style='brick'):
    """A vertical wall whose foot is the strip x .. x+16 (only its top shows)."""
    r.rect('o_wall25', x, y1, x + 16, y2, style=style)


def prop(kind, ax, ay, flip=False):
    """Furniture (blocks the burglar) standing with its bottom middle at (ax, ay)."""
    if flip:
        r.stand('o_prop25', ax, ay, kind=kind, flip=True)
    else:
        r.stand('o_prop25', ax, ay, kind=kind)


def decor(kind, ax, ay, flip=False):
    """Walk-over decoration (o_decor25) with its bottom middle at (ax, ay). On a table: put ay
    on the table's top so it is drawn in front of it. Things hung on a wall (picture, sconce,
    shelf, clock, string lights): (ax, the y of the wall's foot BOTTOM edge)."""
    if flip:
        r.stand('o_decor25', ax, ay, kind=kind, flip=True)
    else:
        r.stand('o_decor25', ax, ay, kind=kind)


def fence(x1, x2, y, lights=False):
    """A fence along y (its foot's bottom edge) from x1 to x2, in 64 px pieces; with string
    lights along its top if lights."""
    for x in range(x1, x2, 64):
        prop('fence', x + 32, y)
        if lights:
            decor('string lights', x + 32, y)


def fence_down(x, y1, y2):
    """A fence running down the screen at x (its middle), from y1 to y2, in 64 px pieces."""
    for y in range(y1, y2, 64):
        prop('fence side', x, y + 64)


# ======================================================================= layout (room px)
# House: outer walls' feet top y 272-288, bottom y 848-864, left x 256-272, right x 1104-1120.
# The divider between the back rooms and the front rooms: foot y 528-544.
# Walls are drawn 96 px taller than their foot, so the back 96 px of each room hide behind the
# face of the wall below it; furniture is kept clear of that strip unless it is meant to hide.

# --- Floors: snow outside, the rooms inside
r.rect('o_floor25', 0, 0, 1408, 1056, style='snow')
# Bare frozen dirt in the yard (v0.5): snow is left in patches along the front of the house,
# around the Christmas tree and outside the fence, like the reference.
r.rect('o_floor25', 64, 176, 256, 880, style='dirt')          # left side of the yard
r.rect('o_floor25', 1120, 176, 1344, 880, style='dirt')       # right side: the drive
r.rect('o_floor25', 64, 944, 832, 1040, style='dirt')         # front yard, left of the tree
r.rect('o_floor25', 992, 944, 1344, 1040, style='dirt')       # front yard, right of the tree
r.rect('o_floor25', 672, 864, 768, 944, style='dirt')         # the path from the front door
r.rect('o_floor25', 272, 288, 528, 544, style='carpet')       # bedroom
r.rect('o_floor25', 544, 288, 688, 544, style='tiles')        # bathroom
r.rect('o_floor25', 704, 288, 1104, 544, style='wood')        # office
r.rect('o_floor25', 272, 544, 496, 848, style='wood light')   # workshop
r.rect('o_floor25', 512, 544, 1104, 848, style='wood')        # living room
r.rect('o_floor25', 384, 528, 448, 544, style='carpet')       # doorway bedroom
r.rect('o_floor25', 576, 528, 640, 544, style='tiles')        # doorway bathroom
r.rect('o_floor25', 784, 528, 848, 544, style='wood')         # doorway office
r.rect('o_floor25', 496, 672, 512, 752, style='wood')         # doorway workshop
r.rect('o_floor25', 672, 848, 768, 864, style='wood')         # front doorway

# --- Outer walls
hwall(256, 528, 272, 'stripes')                               # bedroom back wall
hwall(528, 704, 272, 'brick')                                 # bathroom back wall
hwall(704, 1120, 272, 'panel')                                # office back wall
vwall(256, 288, 848, 'siding')                                # left
vwall(1104, 288, 848, 'siding')                               # right
hwall(256, 672, 848, 'siding', windows=2)                     # front wall, left of the door
hwall(768, 1120, 848, 'siding', windows=2)                    # front wall, right of the door

# --- Inner walls (doorways are gaps)
vwall(528, 288, 528, 'brick')                                 # bedroom | bathroom
vwall(688, 288, 528, 'brick')                                 # bathroom | office
hwall(272, 384, 528, 'stripes')                               # divider: bedroom doorway x 384-448
hwall(448, 576, 528, 'stripes')                               #          bathroom doorway x 576-640
hwall(640, 784, 528, 'olive')                                 #          office doorway x 784-848
hwall(848, 1104, 528, 'olive')
vwall(496, 544, 672, 'olive')                                 # workshop | living room
vwall(496, 752, 848, 'olive')                                 #   (doorway y 672-752)

# ======================================================================= the back rooms
# --- Bedroom (x 272-528, y 288-528): bed, wardrobe, nightstand with a lamp, a plant, a rug
decor('picture small', 322, 288)                              # on the back wall
decor('wall sconce', 470, 288)
prop('wardrobe', 296, 318)
prop('bed double', 380, 380)
prop('nightstand', 446, 318)
decor('table lamp', 446, 300)                                 # on the nightstand
prop('plant', 508, 318)
decor('rug', 452, 424)
decor('books', 446, 304)
prop('drawers', 300, 420)
decor('mug', 300, 406)

# --- Bathroom (x 544-688, y 288-528)
decor('wall sconce', 616, 288)
prop('toilet', 574, 326)
prop('sink', 650, 318)
decor('rug oval', 616, 420)
decor('jar', 660, 300)

# --- Office (x 704-1104, y 288-528): the PLANNING BOARD hangs on the back wall's face
# (a block on the foot of the top wall, 48 art px wide; used from the floor below it, so
# nothing stands in front of it), a desk with a lamp and a candle, the map table, the STASH.
r.rect('o_board25', 752, 272, 848, 288)
decor('wall shelf', 900, 288)
decor('picture', 980, 288)
decor('wall clock', 1060, 288)
prop('bookshelf low', 960, 318)
decor('books', 948, 290)
decor('plant small', 972, 292)
prop('desk', 1050, 360)
decor('table lamp', 1058, 330)                                # on the desk
decor('candle', 1036, 330)
decor('book open', 1050, 350)
decor('rug', 900, 432)
prop('table', 900, 410)                                       # the map table
decor('book open', 886, 390)                                  # the map spread on it
decor('candle', 918, 388)
decor('mug', 926, 402)
prop('chair', 980, 404, flip=True)
# The stash: a safe in the bottom right corner (spr_block rectangle = where it stands),
# above the strip hidden behind the divider's face.
r.rect('o_stash25', 1048, 380, 1096, 408)

# ======================================================================= the front rooms
# --- Workshop (x 272-496, y 544-848): a workbench, the red toolbox, boxes, a tyre
decor('wall shelf', 330, 544)
decor('wall sconce', 366, 544)                                # on the divider x 272-384 (not over the doorway)
prop('desk', 330, 620)                                        # the workbench
decor('toolbox', 322, 572)                                    # on the bench
decor('table lamp', 346, 566)
decor('bottle', 306, 568)
prop('cabinet', 470, 580)
decor('crate', 300, 700)
decor('box', 326, 706)
prop('tyre', 450, 720)                                       # a prop, as in the yard: the tyre blocks (catalog foot 5)
decor('rug long', 400, 740)
decor('jar', 300, 714)

# --- Living room (x 512-1104, y 544-848): fireplace on the back wall, sofa and coffee table
# on a rug, the TV, a kitchen corner with the fridge, a floor lamp, pictures and a clock.
decor('picture small', 560, 544)
decor('wall sconce', 770, 544)                                # on the divider x 640-784 (not over the doorway)
prop('fireplace', 680, 574)
decor('picture', 740, 544)
decor('wall clock', 900, 544)
prop('counter', 960, 584)                                     # kitchen corner
decor('plate', 926, 560)
decor('teapot', 976, 560)
decor('bottle', 1010, 556)
prop('fridge', 1072, 584)
decor('wall sconce', 856, 544)
prop('plant', 536, 590)
decor('rug', 700, 724)
prop('sofa pillows', 700, 690)
prop('coffee table', 700, 742)
decor('mug', 690, 726)
decor('candle', 712, 724)
prop('armchair side', 600, 720)
prop('floor lamp', 560, 680)
prop('tv desk', 880, 690)
prop('armchair', 1060, 720, flip=True)
decor('books', 1020, 730)                                    # on the floor beside the armchair (at y 760 the front wall hid it)
prop('drawers', 1080, 640)
decor('flowers', 1080, 616)

# ======================================================================= the yard
# Porch light: a sconce on the outside wall beside the front door (warm, never white/cool).
decor('wall sconce', 648, 864)
decor('wall sconce', 792, 864)
# Fences with string lights: along the top behind the house, down both sides, and along the
# bottom (a gap at x 576-864 for the path out to START).
fence(64, 1344, 160, lights=True)
fence_down(48, 160, 992)
fence_down(1360, 160, 992)
fence(64, 576, 1040, lights=True)
fence(864, 1344, 1040, lights=True)
# Pines in the corners and behind the house
prop('pine', 120, 250)
prop('pine', 196, 230)
prop('pine', 1280, 250)
prop('pine', 1212, 236)
prop('pine', 140, 1000)
prop('pine', 1290, 990)
# Left of the path: a barrel fire, tyres, a picnic table
prop('barrel fire', 420, 960)
prop('tyre', 500, 936)
prop('tyre', 330, 990)
prop('table', 220, 940)
# Right of the path: the mailbox and the Christmas tree by the entrance, the street lamp by
# the drive, a tyre
prop('mailbox', 640, 950)
prop('xmas tree', 900, 970)
prop('street lamp', 1180, 930)
prop('tyre', 1260, 940)
prop('tyre', 1000, 1000)

# --- The planning panel's controller (no sprite, draws only on the HUD)
r.add('o_hideout', 0, 0)

# --- Out the front door: START (a fresh run, then the route map)
r.rect('o_exit', 672, 960, 768, 1008)

# --- The burglar starts inside, in the office just below the planning board (0.5 map track: not
#     right above the front door, or the first step down walked straight out to START)
r.add('o_player', 800, 336)


# ======================================================================= v0.5 art: G10 lights and rugs
# (art track, review fix) ART_DIRECTION G10: at least 2 light sources in every room over 4000 art px2
# and a rug in every room over 3000 art px2. Only walk-over o_decor25, against walls or on furniture,
# away from loot and patrol paths. Mostly candles (light radius 14 art px, fire, they stay lit after
# a power cut), so the stealth light (style25_light_at) only changes in a small spot round each one.
# Bathroom (it had only the sconce): a candle on the sink, left of the jar
decor('candle', 640, 304)

r.save()
