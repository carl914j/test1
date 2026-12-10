/// The lockpick game on `lock` (an o_safe or an o_door25, see scr_doors).
/// E or Space sets a pin while the needle is in the green zone. A miss breaks a pick and,
/// in 2.5D rooms, makes a small noise. People can still see you while you pick.
/// The middle LOCK_PERFECT_SHARE of the zone is PERFECT: the needle speeds up only
/// LOCK_SPEEDUP_PERFECT (else LOCK_SPEEDUP), a higher click with a bell, "PERFECT" over the bar.
/// Each click is a step up a pitch ladder (1.0 + 0.1 per pin). All pins perfect: "FLAWLESS".
/// Uses: lock, ready, pin, needle, dir, spd, zone_w, zone_x, flash, perfect_count, pin_kind,
/// pin_pop, shake, shake_side, perfect_t, picks_red (Create). Macros LOCK_* in scr_hideout.
/// Once the run is over (busted or escaped) the lock picking stops at once.
if (global.busted || global.escaped) { instance_destroy(); exit; }
if (!lock_is_shut(lock)) { instance_destroy(); exit; }   // gone, or someone opened the door
if (!ready) { ready = true; exit; }

needle += spd * dir;
if (needle > 1) { needle = 1; dir = -1; }
if (needle < 0) { needle = 0; dir = 1; }
flash = max(0, flash - 0.05);

// The feel: the miss shake dies down, set pins spring up, the texts fade
shake *= 0.6;
if (shake < 0.5) shake = 0;
shake_side = -shake_side;
for (var _i = 0; _i < array_length(pin_pop); _i++) {
    if (pin_pop[_i] > 0 && pin_pop[_i] < LOCK_PIN_POP) pin_pop[_i] += 1;
}
perfect_t = max(0, perfect_t - 1);
picks_red = max(0, picks_red - 1);

if (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space)) {
    if (needle >= zone_x && needle <= zone_x + zone_w) {
        // In the middle LOCK_PERFECT_SHARE of the zone: PERFECT
        var _mid = zone_x + zone_w * 0.5;
        var _perfect = abs(needle - _mid) <= zone_w * LOCK_PERFECT_SHARE * 0.5;
        var _set = pin;   // the pin set just now (0 = the first)
        if (_set < array_length(pin_kind)) {
            pin_kind[_set] = _perfect ? "perfect" : "good";
            pin_pop[_set] = 1;
        }
        pin += 1;
        if (_perfect) {
            spd *= LOCK_SPEEDUP_PERFECT;
            perfect_count += 1;
            perfect_t = 20;
            sfx(snd_pin_click, undefined, undefined, 1, 1.05 + 0.1 * _set);   // the pitch ladder, a step brighter
            sfx(snd_pin_click, undefined, undefined, 0.35, 2.0);              // a quiet bell on top
        } else {
            spd *= LOCK_SPEEDUP;
            sfx(snd_pin_click, undefined, undefined, 1, 1.0 + 0.1 * _set);    // the pitch ladder (scr_audio)
        }
        zone_x = random_range(0.05, 0.95 - zone_w);
        if (pin >= lock.pins) {
            // Every pin perfect: "FLAWLESS" over the lock (worked out before lock_open, which
            // destroys a safe). lock_open plays its own opening sound, so no extra one here.
            if (perfect_count >= lock.pins) {
                var _lx = 0;
                var _ly = 0;
                with (lock) {
                    if (object_index == o_door25) {
                        _lx = (door_x1 + door_x2) / 2;
                        _ly = (door_y1 + door_y2) / 2;
                    } else {
                        _lx = box_cx();
                        _ly = box_cy();
                    }
                }
                var _pop = instance_create_depth(_lx, _ly - 24, -14200, o_popup);   // in front of the lighting
                _pop.text = "FLAWLESS";
                _pop.col = HUD_GOLD;
            }
            // Open at once: a door swings open; a safe's loot appears where it was, ready to steal with E.
            lock_open(lock);
            instance_destroy();
            exit;
        }
    } else {
        global.run.picks -= 1;   // the pick breaks
        flash = 1;
        shake = LOCK_SHAKE;
        picks_red = 20;
        sfx(snd_pin_fail);
        if (!perk_steady_use()) lock_noise(lock, LOCK_MISS_RADIUS, LOCK_MISS_LOUD);   // snap! (2.5D rooms only; Steady Hands hushes the first miss per house, scr_run)
        if (global.run.picks <= 0) { instance_destroy(); exit; }
    }
}

if (keyboard_check_pressed(ord("Q"))) instance_destroy();   // give up (Esc would quit the game)
