/// A light for the 2.5D night look. o_world25 draws it; the instance itself is invisible.
/// radius    - how far the light reaches, in art pixels (1 art pixel = 2 room pixels)
/// colour    - "warm", "fire", "cool", "tv" or "white"
/// intensity - 1 is normal, lower is dimmer
/// flicker   - flickers like a fire
/// mains     - runs on electricity: cutting the fuse box puts it out (a fireplace's fire is not)
/// Its x, y is the middle of the pool of light on the floor. bulb_y is where the bulb is
/// (a small bright halo is drawn there): lamps and fires pass it when they make their light,
/// a light placed in the room editor has its bulb at its own y.
visible = false;
col = style25_light_colour(colour);
power_now = intensity;
flicker_t = random(1000);
if (!variable_instance_exists(id, "bulb_y")) bulb_y = y;

// Lamp switches (see "lamp switches" in scr_security). Only lamps that lamp_switchable allows
// are ever switched; for every other light these stay as they are.
lamp_off = false;       // true while the burglar (E) has switched this lamp off
dark_t = 0;             // frames since it was switched off
noticed = false;        // true once someone saw it dark and set off to switch it back on
switch_t = 0;           // frames until it can be switched again (stops toggle spam)
lamp_full = intensity;  // the intensity it is switched back on to
lamp_prop = noone;      // the lamp (o_prop25 / o_decor25) it belongs to, set when it is switched off
