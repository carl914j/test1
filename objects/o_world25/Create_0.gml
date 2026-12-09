/// Turns on the 2.5D night look for this room. Place exactly one anywhere in the room.
/// Variables (double-click the instance in the room editor):
///   night    - dark blue night with pools of light, or plain daylight
///   darkness - 0 = no darkening at all, 1 = pitch black away from lights
///   snow     - falling snow
/// See scr_style25 for how the look works.
depth = -14000;   // drawn after everything in the room, so the lighting covers it all

ambient = merge_color(c_white, S25_NIGHT, night ? clamp(darkness, 0, 1) : 0);
light_surf = -1;
sorted = false;

cam_ready = false;
cam_x = 0;
cam_y = 0;

snow_sys = -1;
snow_type = -1;

shake = 0;   // screen shake, in room pixels (a door kicked in sets it, see scr_doors)

// Doors kicked in, in this house (for the house's rating). Counted from 0 in every house.
global.run_kicks = 0;

// The alarm (see scr_security): quiet when a house starts.
global.alarm = false;        // true while it rings
global.alarm_timer = 0;      // seconds left before the police arrive
global.run_alarm = false;    // did the alarm go off in this house? (for the house's rating)

// The burglar may already exist (it depends on the order instances are created in).
with (o_player) style25_player_setup();

// Sneaking, noise, the people in the house and the eye meter (see scr_stealth).
if (!instance_exists(o_stealth25)) instance_create_depth(0, 0, -14050, o_stealth25);
