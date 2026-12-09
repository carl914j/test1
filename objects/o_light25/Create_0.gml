/// A light for the 2.5D night look. o_world25 draws it; the instance itself is invisible.
/// radius    - how far the light reaches, in art pixels (1 art pixel = 2 room pixels)
/// colour    - "warm", "fire", "cool", "tv" or "white"
/// intensity - 1 is normal, lower is dimmer
/// flicker   - flickers like a fire
/// mains     - runs on electricity: cutting the fuse box puts it out (a fireplace's fire is not)
visible = false;
col = style25_light_colour(colour);
power_now = intensity;
flicker_t = random(1000);
