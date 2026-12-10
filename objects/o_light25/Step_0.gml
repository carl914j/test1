/// Flickering lights (fires, the TV) wobble every step; then the lamp switch counters (scr_security).
/// Uses: flicker, flicker_t, intensity, power_now, lamp_off, dark_t, switch_t.
if (flicker) {
    flicker_t += 1;
    power_now = intensity * (0.86 + 0.08 * sin(flicker_t * 0.21) + random(0.06));
}
// Lamp switches: dark_t counts while it is off, switch_t counts down (paused with the game).
if (stealth_paused() || juice_frozen()) exit;
lamp_step();
