/// The lockpick game on `lock` (an o_safe or an o_door25, see scr_doors).
/// E or Space sets a pin while the needle is in the green zone. A miss breaks a pick and,
/// in 2.5D rooms, makes a small noise. People can still see you while you pick.
/// Once the run is over (busted or escaped) the lock picking stops at once.
if (global.busted || global.escaped) { instance_destroy(); exit; }
if (!lock_is_shut(lock)) { instance_destroy(); exit; }   // gone, or someone opened the door
if (!ready) { ready = true; exit; }

needle += spd * dir;
if (needle > 1) { needle = 1; dir = -1; }
if (needle < 0) { needle = 0; dir = 1; }
flash = max(0, flash - 0.05);

if (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space)) {
    if (needle >= zone_x && needle <= zone_x + zone_w) {
        pin += 1;
        spd *= 1.2;
        sfx(snd_pin_click);   // scr_audio
        zone_x = random_range(0.05, 0.95 - zone_w);
        if (pin >= lock.pins) {
            // Open: a door swings open; a safe's loot appears where it was, ready to steal with E.
            lock_open(lock);
            instance_destroy();
            exit;
        }
    } else {
        global.run.picks -= 1;   // the pick breaks
        flash = 1;
        sfx(snd_pin_fail);
        if (!perk_steady_use()) lock_noise(lock, LOCK_MISS_RADIUS, LOCK_MISS_LOUD);   // snap! (2.5D rooms only; Steady Hands hushes the first miss per house, scr_run)
        if (global.run.picks <= 0) { instance_destroy(); exit; }
    }
}

if (keyboard_check_pressed(ord("Q"))) instance_destroy();   // give up (Esc would quit the game)
