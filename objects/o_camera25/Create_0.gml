/// A security camera hanging on a wall (2.5D rooms only, see scr_security).
/// Place a small block on the FOOT of a horizontal wall (the strip you cannot walk on), where
/// the camera should hang: it is drawn up on the wall's face, and it watches the floor in
/// front of (below) that wall. Keep tall furniture away from that bit of wall, or it hides the camera.
/// Variables (double-click the instance in the room editor):
///   angle_a, angle_b - the two ends of its sweep, in degrees (0 = right, 270 = down the screen).
///                      It turns straight from angle_a to angle_b, e.g. 200 -> 340 sweeps through 270.
///   sweep_time       - seconds for one turn from one end to the other
///   wait             - seconds it stays still at each end
///   range            - how far it sees, in room pixels
///   offset           - seconds its rhythm starts ahead (0 or more), so two cameras can sweep
///                      one after the other and leave a gap between them
/// Uses: clock, view_dir, eye_x, eye_y, cam_top, seeing, see_rate, see_close, disabled, fade, my_wall, wall_looked.

clock = round(max(0, offset) * game_get_speed(gamespeed_fps));   // drives the sweep rhythm (frames, plus the offset)
view_dir = angle_a;      // where it looks now
disabled = false;        // true once the power is cut (o_fusebox25): stops for good
seeing = false;          // true while it can see the burglar
see_rate = 0;            // how much it fills the eye meter this step
see_close = 0;           // how close the burglar was in its view this step (0..1), for the BUSTED debrief

// The camera looks out from just in front of the wall it hangs on (the bottom of its block),
// so the wall itself never blocks its view.
eye_x = box_cx();
eye_y = box_y2() + 2;

// Top of the camera body, high up on the wall's face (in whole art pixels).
cam_top = round((box_y2() - 40 * S25) / S25) * S25;

fade = 1;              // 1 = solid; see-through (0.45) with its wall while the burglar is behind it
my_wall = noone;       // the o_wall25 it hangs on (found on the first draw)
wall_looked = false;   // true once my_wall has been looked up
depth = -box_y2() - 1;   // just in front of the wall it hangs on
