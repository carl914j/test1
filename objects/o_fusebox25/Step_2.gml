/// End Step (after the burglar's Step): count up while E is held, start again when it is not.
/// Uses: cut, progress, holding. The Quick Fuse perk (scr_run) makes it count PERK_FUSE_SPEED per step.
if (juice_frozen()) exit;   // a hitstop: the burglar's Step is skipped, so keep the cut progress (scr_juice)
if (!cut) {
    if (holding && !stealth_paused()) {
        progress += perk_has("FUS") ? PERK_FUSE_SPEED : 1;   // Quick Fuse (Crew Kit perk, scr_run) counts twice as fast
        if (progress >= FUSE_HOLD_TIME * game_get_speed(gamespeed_fps)) fusebox_cut();
    } else {
        progress = 0;
    }
}
holding = false;   // the burglar sets it again next step if E is still held
