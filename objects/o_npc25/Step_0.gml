/// Hearing, the routine (sleep / chat / patrol), spotting the burglar, and grabbing them.
/// Uses: kind, state, heard, alert_t, look_x, look_y, view_dir, view_target, seeing, see_rate,
/// was_seeing, seen_pop.
if (stealth_paused()) exit;
var _fps = game_get_speed(gamespeed_fps);

// --- The routine
if (kind == "sleeper") {
    stealth_sleeper_step();
} else {
    // Heard enough: stop and look where the sound came from for 2 seconds.
    if (heard >= 1) {
        heard = 0;
        alert_t = 2 * _fps;
        look_x = heard_x;
        look_y = heard_y;
    }
    if (alert_t > 0) {
        // Something caught their attention: the routine waits until they look away.
        alert_t -= 1;
        walking = false;
        view_target = point_direction(box_cx(), box_cy(), look_x, look_y);
    } else if (kind == "patrol") {
        stealth_patrol_step();
    } else {
        stealth_talker_step();
    }
}

// --- Turn smoothly towards where they want to look
view_dir += angle_difference(view_target, view_dir) * 0.15;

// --- Eyes open: can they see the burglar?
seeing = false;
see_rate = 0;
if (stealth_npc_eyes_open()) {
    var _close = stealth_sees_player(box_cx(), box_cy(), view_dir);
    if (_close >= 0) {
        seeing = true;
        see_rate = stealth_see_rate(_close);
        // Keep watching the burglar while they can see them.
        with (o_player) {
            other.look_x = box_cx();
            other.look_y = box_cy();
        }
        if (kind == "sleeper") {
            quiet_t = 0;
        } else {
            alert_t = max(alert_t, round(1.5 * _fps));
        }
    }
}

// --- The "!" pops in the moment they spot the burglar (see stealth_npc_draw_marks)
if (seeing && !was_seeing) seen_pop = 1;
was_seeing = seeing;
seen_pop = max(0, seen_pop - 0.1);

// --- Walking into someone: grabbed if they are awake, woken up if they are asleep
if (place_meeting(x, y, o_player)) {
    if (stealth_npc_awake()) {
        stealth_bust("You walked right into someone");
    } else if (state == "sleep") {
        heard = 1;
        with (o_player) {
            other.heard_x = box_cx();
            other.heard_y = box_cy();
        }
    }
}

// --- The "?" slowly drains while nothing is heard
if (heard < 1) heard = max(0, heard - 0.002);
