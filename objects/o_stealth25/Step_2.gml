/// The eye meter: fills while anyone sees the burglar, drains slowly when nobody does.
/// Full = BUSTED. Also ages the sound rings. Runs after everyone has moved and looked.
/// Also counts the alarm down (see scr_security).
/// Uses: global.detect, rings, ring_life, coins, step_near (footfall rings, scr_juice), and see_rate of every o_npc25 and o_camera25.
/// Being seen is also noted for the house's rating (house_note_seen in scr_score).
/// global.bust_watch: the quickest watcher this step { who, close, light, sneak, rate, searching },
/// or undefined when nobody sees the burglar - the BUSTED screen explains a bust with it.
/// Also shows the First Night tips about being seen and about the loot (tip_try in scr_game),
/// and last of all looks for close calls (nerve_step in scr_score).
/// A full meter goes through slip_step (scr_score): the HEY! slip window, then BUSTED.
/// 1.1: global.in_cover (COVER under the shadow gem, stealth_cover_at in scr_stealth), and the
/// First Sight callouts (sight_try in scr_game): the first camera, laser, fuse box, safe and the
/// Diamonds on screen within SIGHT_NEAR of the burglar, never during the alarm.

// Sound rings: keep the ones that are still showing
var _keep = [];
for (var _i = 0; _i < array_length(rings); _i++) {
    var _ring = rings[_i];
    _ring.t += 1;
    if (_ring.t < ring_life) array_push(_keep, _ring);
}
rings = _keep;

// The walking people nearest the burglar: they show footfall rings (o_npc25 Step, scr_juice)
step_near = npc_step_near_list();

// Thrown coins fly, land (a noise where they land) and fade (scr_stealth)
coins_step();

if (stealth_paused()) {
    global.in_cover = false;   // no COVER readout while the game is paused
    exit;
}
if (juice_frozen()) exit;   // a hitstop: the eye meter, the alarm countdown and COVER hold (scr_juice)

// The quickest watcher (a person or a security camera) decides how fast the meter fills.
var _gain = 0;
var _watcher = noone;
with (o_npc25) {
    if (see_rate > _gain) {
        _gain = see_rate;
        _watcher = id;
    }
}
with (o_camera25) {
    if (see_rate > _gain) {
        _gain = see_rate;
        _watcher = id;
    }
}

// Remember who is watching and how, for the debrief if this ends in BUSTED (bust_debrief_lines).
// Nobody watching: forget it, so an old watcher never explains a later bust.
global.bust_watch = undefined;
if (_gain > 0) {
    var _light = 0;
    var _sneak = false;
    with (o_player) {
        _light = style25_light_at(box_cx(), box_cy());
        _sneak = sneaking;
    }
    var _who = "camera";
    var _searching = false;
    if (_watcher.object_index == o_npc25) {
        _who = "talker";
        if (_watcher.kind == "sleeper" || _watcher.kind == "patrol") _who = _watcher.kind;
        _searching = (_watcher.search != "");
    }
    global.bust_watch = {
        who: _who,
        close: _watcher.see_close,
        light: _light,
        sneak: _sneak,
        rate: _gain,
        searching: _searching,
    };
}

if (_gain > 0) {
    house_note_seen(_gain);   // the burglar was seen: counts against the GHOST badge (scr_score)
    global.detect = min(1, global.detect + _gain);
} else {
    global.detect = max(0, global.detect - STEALTH_DRAIN);
}
// Full meter: BUSTED - unless the house's HEY! slip window opens, or is open and the burglar
// breaks line of sight in time (slip_step in scr_score).
slip_step();

// First Night tips (only in the first runs, each once: tip_try in scr_game)
if (_gain > 0 && global.detect > 0.25) tip_try("seen", "You're being seen. Hold SHIFT to sneak and stay out of lamp light.");
if (house_active() && global.loot_value > global.house.loot_start) tip_try("loot", "Take at least 1/4 of the loot for a rank, then walk to the green EXIT.");

// COVER: a watcher could see this spot, but only furniture hides you (scr_stealth)
var _cpx = 0;
var _cpy = 0;
with (o_player) {
    _cpx = box_cx();
    _cpy = box_cy();
}
global.in_cover = false;
if (!stealth_player_hidden()) global.in_cover = stealth_cover_at(_cpx, _cpy);

// First Sight callouts (scr_game): the first of each kind on screen and near, once ever.
// Never during the alarm (no time to read then).
if (!global.alarm_on) {
    if (!sight_known("see_camera")) {
        var _cam_seen = noone;
        with (o_camera25) {
            if (_cam_seen == noone && !disabled) {
                var _at = sight_anchor(id);
                if (sight_in_view(_at[0], _at[1], _cpx, _cpy)) _cam_seen = id;
            }
        }
        if (_cam_seen != noone) sight_try("see_camera", _cam_seen, "CAMERA - sneaking won't fool it. Time the sweep, or cut the fuse box.");
    }
    if (!sight_known("see_laser")) {
        var _laser_seen = noone;
        with (o_laser25) {
            if (_laser_seen == noone && !disabled) {
                var _at = sight_anchor(id);
                if (sight_in_view(_at[0], _at[1], _cpx, _cpy)) _laser_seen = id;
            }
        }
        if (_laser_seen != noone) sight_try("see_laser", _laser_seen, "LASER - touch = alarm. Blinking ones have gaps.");
    }
    if (!sight_known("see_fuse")) {
        var _fuse_seen = noone;
        with (o_fusebox25) {
            if (_fuse_seen == noone && !cut) {
                var _at = sight_anchor(id);
                if (sight_in_view(_at[0], _at[1], _cpx, _cpy)) _fuse_seen = id;
            }
        }
        if (_fuse_seen != noone) sight_try("see_fuse", _fuse_seen, "FUSE BOX - hold E 2 s: cameras, lasers, lamps off.");
    }
    if (!sight_known("see_safe") || !sight_known("see_vault")) {
        var _safe_seen = noone;
        var _vault_seen = noone;
        with (o_safe) {
            var _at = sight_anchor(id);
            if (sight_in_view(_at[0], _at[1], _cpx, _cpy)) {
                if (item_name == "Diamonds") {
                    if (_vault_seen == noone) _vault_seen = id;
                } else if (_safe_seen == noone) {
                    _safe_seen = id;
                }
            }
        }
        with (o_item) {
            if (_vault_seen == noone && item_name == "Diamonds") {
                var _at = sight_anchor(id);
                if (sight_in_view(_at[0], _at[1], _cpx, _cpy)) _vault_seen = id;
            }
        }
        if (_vault_seen != noone) sight_try("see_vault", _vault_seen, "THE DIAMONDS - take them or the run doesn't count.");
        if (_safe_seen != noone) sight_try("see_safe", _safe_seen, "SAFE - E to pick the lock. A snapped pick is heard nearby.");
    }
}

// The alarm: when it runs out, the police arrive (BUSTED).
security_alarm_step();

// Close calls: a person brushing past unseeing, or the eye meter shaken off (nerve_step in scr_score)
nerve_step();
