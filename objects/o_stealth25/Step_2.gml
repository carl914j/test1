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

if (stealth_paused()) exit;
if (juice_frozen()) exit;   // a hitstop: the eye meter and the alarm countdown hold (scr_juice)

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

// The alarm: when it runs out, the police arrive (BUSTED).
security_alarm_step();

// Close calls: a person brushing past unseeing, or the eye meter shaken off (nerve_step in scr_score)
nerve_step();
