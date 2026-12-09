/// Blink, and set the alarm off if the burglar's feet touch the beam while it is on.
/// Uses: clock, beam_on, disabled (see laser_is_on in scr_security).
if (stealth_paused()) exit;   // the run is over
clock += 1;
beam_on = laser_is_on();
// The laser's own rectangle is the beam; the burglar's collision box is their feet.
if (beam_on && !stealth_player_hidden() && place_meeting(x, y, o_player)) security_alarm_start();
