// No lockpicking while the HEY! slip window is open (scr_score: slip_open): slip_start closed the
// panel so the burglar can move, and a (buffered) E on the lock must not root them again. No pick
// is used (picks are only lost on a miss in Step). This covers every place that makes a lockpick.
if (slip_open()) {
    instance_destroy();
    exit;
}

/// The lockpick game on `lock` (an o_safe or an o_door25, given by whoever makes this, see scr_doors).
/// A needle sweeps a bar; E sets a pin while it is in the green zone. The middle
/// LOCK_PERFECT_SHARE of the zone is a PERFECT hit: the needle speeds up less, a brighter click
/// and a bell. Every set pin springs up in the tumbler row above the bar (gold: perfect).
ready = false;   // skips the frame in which E opened the lock
pin = 0;
needle = 0;      // 0 = left end of the bar, 1 = right end
dir = 1;
spd = 0.012;
zone_w = min(0.18 + 0.03 * global.save.up_zone + perk_zone_extra(), LOCK_ZONE_MAX + perk_zone_extra());   // never wider than LOCK_ZONE_MAX (scr_hideout caps the upgrade); Wide Pick adds to both (scr_run)
zone_x = random_range(0.05, 0.95 - zone_w);
flash = 0;       // red flash after a miss

// --- The tumblers (0.9): the feel of each pin
// `lock` is set by whoever makes the lockpick (instance_create_depth(..., { lock: ... })), before
// this Create runs; read through variable_instance_get so a missing one cannot crash here.
var _lock = variable_instance_get(id, "lock");
var _pins = 1;
if (!is_undefined(_lock) && instance_exists(_lock)) _pins = max(1, _lock.pins);
perfect_count = 0;                        // pins set with a PERFECT hit
pin_kind = array_create(_pins, "");       // per pin: "" not set yet, "good" or "perfect"
pin_pop = array_create(_pins, 0);         // per pin: frames since it was set (0 = not set), up to LOCK_PIN_POP
shake = 0;                                // GUI px the panel is pushed sideways after a miss (x 0.6 per frame)
shake_side = 1;                           // which way the shake pushes this frame (flips every frame)
open_hold = 0;                            // reserved (LOCK_OPEN_HOLD): the lock opens at once, so unused
perfect_t = 0;                            // frames left of the "PERFECT" text over the bar (20)
picks_red = 0;                            // frames left of the red "Lockpicks: N" after a miss (20)
