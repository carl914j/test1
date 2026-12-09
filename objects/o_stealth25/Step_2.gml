/// The eye meter: fills while anyone sees the burglar, drains slowly when nobody does.
/// Full = BUSTED. Also ages the sound rings. Runs after everyone has moved and looked.
/// Uses: global.detect, rings, ring_life, and see_rate of every o_npc25.

// Sound rings: keep the ones that are still showing
var _keep = [];
for (var _i = 0; _i < array_length(rings); _i++) {
    var _ring = rings[_i];
    _ring.t += 1;
    if (_ring.t < ring_life) array_push(_keep, _ring);
}
rings = _keep;

if (stealth_paused()) exit;

// The quickest watcher decides how fast the meter fills.
var _gain = 0;
with (o_npc25) _gain = max(_gain, see_rate);

if (_gain > 0) {
    global.detect = min(1, global.detect + _gain);
} else {
    global.detect = max(0, global.detect - STEALTH_DRAIN);
}
if (global.detect >= 1) stealth_bust("Spotted!");
