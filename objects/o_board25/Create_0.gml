/// The planning board in the hideout (2.5D rooms only, see scr_hideout): a cork board with
/// the plan pinned on it. Place a block on the FOOT of a horizontal wall, like the fuse box:
/// the board is drawn on the wall's face, and the burglar uses it from the floor in front of
/// (below) that wall. E opens the planning panel (upgrades and starting a run, o_hideout).
/// Uses: fade, my_wall, wall_looked (see security_follow_wall_fade in scr_security).
fade = 1;              // 1 = solid; see-through (0.45) with its wall while the burglar is behind it
my_wall = noone;       // the o_wall25 it hangs on (found on the first draw)
wall_looked = false;   // true once my_wall has been looked up
depth = -box_y2() - 1;   // just in front of the wall it hangs on
