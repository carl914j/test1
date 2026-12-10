/// Hearing, the routine (sleep / chat / patrol), searching, spotting the burglar, and grabbing them.
/// Uses: kind, state, heard, heard_x, heard_y, alert_t, look_x, look_y, view_dir, view_target,
/// seeing, see_rate, see_close, was_seeing, seen_pop, search, q_pop, alert_sfx_t (see scr_stealth),
/// ghost_x, ghost_y, ghost_a, ghost_frame, ghost_flip, search_kind (the ghost, drawing only: scr_juice),
/// step_ring_t (footfall rings, scr_juice), jumpy, calm_t, bark_gap (nerves: jumpy_step in scr_stealth).
if (stealth_paused()) exit;
if (juice_frozen()) exit;   // a hitstop: everyone stands still for a few frames (scr_juice)
var _fps = game_get_speed(gamespeed_fps);
q_pop = max(0, q_pop - 0.05);
alert_sfx_t = max(0, alert_sfx_t - 1);
jumpy_step();   // nerves: calming down, a jumpy patrol's speed, barks counting down (scr_stealth)

// --- Frozen by the HEY! slip window (slip_holds in scr_score): the watcher who filled the eye
//     meter stands still and stares at the burglar for up to 0.6 s - no routine, no search, no
//     walking. What they hear waits. Their eyes still work (below): the slip needs to know
//     whether they still see the burglar.
if (slip_holds(id)) {
    walking = false;
    var _fx = box_cx();
    var _fy = box_cy();
    var _bx = _fx;
    var _by = _fy;
    with (o_player) {
        _bx = box_cx();
        _by = box_cy();
    }
    view_target = point_direction(_fx, _fy, _bx, _by);
} else {
    // --- Heard enough (the "?" is full): go and look. A sleeper lying down first has to get up
    //     (stealth_sleeper_step starts the search once they stand).
    if (heard >= 1 && stealth_npc_awake()) {
        heard = 0;
        stealth_search_start(heard_x, heard_y);
    }

    // --- The routine, or the search
    if (kind == "sleeper") stealth_sleeper_step();
    if (search != "") {
        stealth_search_step();
    } else {
        stealth_npc_routine();
    }
}

// --- Footfall rings: a hint for the player only, nobody hears them (scr_juice)
npc_footfall_step();

// --- Turn smoothly towards where they want to look
view_dir += angle_difference(view_target, view_dir) * 0.15;

// --- Eyes open: can they see the burglar?
seeing = false;
see_rate = 0;
see_close = 0;
if (stealth_npc_eyes_open()) {
    var _close = stealth_sees_player(box_cx(), box_cy(), view_dir, stealth_npc_view_half());
    if (_close >= 0) {
        seeing = true;
        see_rate = stealth_see_rate(_close);
        see_close = _close;   // o_stealth25 remembers it for the BUSTED debrief
        // Keep watching the burglar while they can see them.
        with (o_player) {
            other.look_x = box_cx();
            other.look_y = box_cy();
        }
        if (kind == "sleeper") {
            quiet_t = 0;
        } else if (search == "") {
            alert_t = max(alert_t, round(1.5 * _fps));
        }
    }
}

// --- The "!" pops in the moment they spot the burglar (see stealth_npc_draw_marks), with a sting
if (seeing && !was_seeing) {
    seen_pop = 1;
    // The first "!" of the house: a little shake and a short hitstop (scr_juice)
    var _first = false;
    with (o_world25) {
        if (!spotted_once) {
            spotted_once = true;
            _first = true;
        }
    }
    if (_first) juice_hit(0.3, box_cx(), box_cy(), 5);
    if (alert_sfx_t <= 0) {
        sfx(snd_alert, box_cx(), box_cy());
        alert_sfx_t = 2 * _fps;
    }
}
// --- Lost sight of the burglar: go and look where they were last seen. The ghost (drawing
//     only, npc_ghost_draw in scr_juice) shows that spot and how the burglar stood there.
if (was_seeing && !seeing && stealth_npc_awake()) {
    stealth_search_start(look_x, look_y, "sight");
    ghost_x = look_x;
    ghost_y = look_y;
    ghost_a = 1;
    var _g_frame = 0;
    var _g_flip = 1;
    with (o_player) {
        // The standing frame the way style25_draw_player picks it
        var _gdx = lengthdir_x(1, facing);
        var _gdy = lengthdir_y(1, facing);
        if (abs(_gdx) > abs(_gdy) + 0.01) {
            _g_frame = 6;
            if (_gdx < 0) _g_flip = -1;
        } else if (_gdy < 0) {
            _g_frame = 3;
        }
    }
    ghost_frame = _g_frame;
    ghost_flip = _g_flip;
}
was_seeing = seeing;

// --- The ghost stays while they search where they saw the burglar, and fades out after
//     (over GHOST_FADE frames). Gone at once when they see the burglar again.
var _ghost_keep = (search_kind == "sight" && (search == "turn" || search == "go" || search == "look" || search == "check" || search == "listen"));
if (seeing) {
    ghost_a = 0;
} else if (!_ghost_keep) {
    ghost_a = max(0, ghost_a - 1 / GHOST_FADE);
}
seen_pop = max(0, seen_pop - 0.1);

// --- Walking into someone: grabbed if they are awake, woken up if they are asleep.
//     A burglar hiding in a wardrobe is not there to bump into.
if (place_meeting(x, y, o_player) && !stealth_player_hidden()) {
    if (stealth_npc_awake()) {
        stealth_bust("You walked right into someone", "touch");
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
