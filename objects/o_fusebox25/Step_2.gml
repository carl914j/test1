/// End Step (after the burglar's Step): count up while E is held, start again when it is not.
/// Uses: cut, progress, holding.
if (!cut) {
    if (holding && !stealth_paused()) {
        progress += 1;
        if (progress >= FUSE_HOLD_TIME * game_get_speed(gamespeed_fps)) fusebox_cut();
    } else {
        progress = 0;
    }
}
holding = false;   // the burglar sets it again next step if E is still held
