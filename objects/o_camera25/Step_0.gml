/// Sweep back and forth, and check whether it can see the burglar.
/// Uses: clock, view_dir, seeing, see_rate, see_close, disabled (see camera_sweep_angle in scr_security).
seeing = false;
see_rate = 0;
see_close = 0;
if (disabled) exit;            // no power: it stays where it is, blind
if (stealth_paused()) exit;    // the run is over

clock += 1;
view_dir = camera_sweep_angle();

var _close = camera_sees_player();
if (_close >= 0) {
    seeing = true;
    see_rate = camera_see_rate(_close);   // o_stealth25 adds this to the eye meter
    see_close = _close;                   // o_stealth25 remembers it for the BUSTED debrief
}
