/// Once the run is over (busted or escaped) the lock picking stops at once.
if (global.busted || global.escaped) { instance_destroy(); exit; }
if (!instance_exists(lock)) { instance_destroy(); exit; }
if (!ready) { ready = true; exit; }

needle += spd * dir;
if (needle > 1) { needle = 1; dir = -1; }
if (needle < 0) { needle = 0; dir = 1; }
flash = max(0, flash - 0.05);

if (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space)) {
    if (needle >= zone_x && needle <= zone_x + zone_w) {
        pin += 1;
        spd *= 1.2;
        zone_x = random_range(0.05, 0.95 - zone_w);
        if (pin >= lock.pins) {
            // Open: the loot appears where the box was, ready to steal with E.
            with (lock) {
                instance_create_depth(box_cx() - 16, box_cy() - 16, -10, o_item, { item_name: item_name, item_value: item_value });
                instance_destroy();
            }
            instance_destroy();
            exit;
        }
    } else {
        global.run.picks -= 1;   // the pick breaks
        flash = 1;
        if (global.run.picks <= 0) { instance_destroy(); exit; }
    }
}

if (keyboard_check_pressed(ord("Q"))) instance_destroy();   // give up (Esc would quit the game)