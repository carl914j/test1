/// The house's fuse box (2.5D rooms only, see scr_security).
/// Place a small block on the FOOT of a horizontal wall, like a camera: the panel is drawn on
/// the wall's face, and the burglar uses it from the floor in front of (below) that wall.
/// Hold E next to it for FUSE_HOLD_TIME seconds to cut the power: every camera and laser
/// stops for good and the lamps go out. Letting go of E starts it again from zero.
/// Uses: cut, progress, holding, fade, my_wall, wall_looked.
cut = false;        // true once the power is off
progress = 0;       // frames E has been held so far
holding = false;    // set by the burglar (player_use_step) in every step E is held next to it
fade = 1;              // 1 = solid; see-through (0.45) with its wall while the burglar is behind it
my_wall = noone;       // the o_wall25 it hangs on (found on the first draw)
wall_looked = false;   // true once my_wall has been looked up
depth = -box_y2() - 1;   // just in front of the wall it hangs on
