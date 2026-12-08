ready = false;   // skips the frame in which E opened the lock
pin = 0;
needle = 0;      // 0 = left end of the bar, 1 = right end
dir = 1;
spd = 0.012;
zone_w = 0.18 + 0.03 * global.save.up_zone;
zone_x = random_range(0.05, 0.95 - zone_w);
flash = 0;       // red flash after a miss