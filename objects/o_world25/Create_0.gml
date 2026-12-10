/// Turns on the 2.5D night look for this room. Place exactly one anywhere in the room.
/// Variables (double-click the instance in the room editor):
///   night    - dark blue night with pools of light, or plain daylight
///   darkness - 0 = no darkening at all, 1 = pitch black away from lights
///   snow     - falling snow
/// See scr_style25 for how the look works.
depth = -14000;   // drawn after everything in the room, so the lighting covers it all

// The light map's colours: a dark warm brown inside the house, a cold near-black outside
// (scr_night25). Set again by fusebox_cut when the house gets darker.
amb_in = c_white;
amb_out = c_white;
style25_ambients();
light_surf = -1;
snow_surf = -1;   // the falling snow is drawn into this, then wiped off the house (Draw, style25_snow_draw)

// Outside every floor: VOID (40,38,50), the colour of the night beyond the yard.
var _bg_layer = layer_get_id("Background");
if (_bg_layer != -1) {
    var _background = layer_background_get_id(_bg_layer);
    if (_background != -1) layer_background_blend(_background, S25_VOID);
}
sorted = false;

cam_ready = false;
cam_x = 0;
cam_y = 0;

snow_sys = -1;
snow_type = -1;

shake = 0;   // old-style screen shake in room pixels: anything written here becomes trauma (juice_step, scr_juice)
spotted_once = false;   // has anyone spotted the burglar in this house yet? (the first "!" gets a hitstop)
juice_reset();   // no shake, hitstop or flash left over from the last house (scr_juice)

// Doors kicked in, in this house (for the house's rating). Counted from 0 in every house.
global.run_kicks = 0;

// The alarm (see scr_security): quiet when a house starts.
global.alarm_on = false;        // true while it rings
global.alarm_timer = 0;      // seconds left before the police arrive
global.run_alarm = false;    // did the alarm go off in this house? (for the house's rating)

// The burglar may already exist (it depends on the order instances are created in).
with (o_player) style25_player_setup();

// Sneaking, noise, the people in the house and the eye meter (see scr_stealth).
if (!instance_exists(o_stealth25)) instance_create_depth(0, 0, -14050, o_stealth25);
