"""Builds the four screen rooms between houses: map, shop, den and event.

They are UI-only rooms: each holds ONE controller object that draws a full-screen panel in
Draw GUI and creates the game controller o_game itself (run_screen_setup in scr_run), so the
timer, R (give up) and Esc (quit) work there. No burglar, walls, loot or exit.

    map   -> o_map    the route map: click a gold circle to go there
    shop  -> o_shop   1-3 buy, F or ENTER back to the map
    den   -> o_dice   H / L bet high or low, ENTER back to the map
    event -> o_event  1-2 pick an option, then back to the map

The size and views are the ones the rooms had before (1366 x 768, view 1366 x 768 on a
1920 x 1080 port); the room itself is never seen, only the GUI.

    python3 tools/rooms/screens.py            (builds all four)
    python3 tools/rooms/screens.py shop       (just one)
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
SCREENS = {'map': 'o_map', 'shop': 'o_shop', 'den': 'o_dice', 'event': 'o_event'}


def build(name):
    r = Room(P, name, 1366, 768, view=(1366, 768), port=(1920, 1080))
    r.add(SCREENS[name], 0, 0)
    r.save()   # already in the room order: it keeps its place


if __name__ == '__main__':
    for name in (sys.argv[1:] or list(SCREENS)):
        build(name)
        print('built', name)
