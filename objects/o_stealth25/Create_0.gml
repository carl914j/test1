/// The stealth controller of a 2.5D room. o_world25 creates it, so it never has to be placed.
/// It fills the eye meter, draws the vision cones and the sound rings on the floor (after
/// the night lighting, so they stay visible), and the eye meter, "SNEAKING", the shadow gem and
/// the live badge chips on the HUD.
/// See scr_stealth for how sneaking, noise and the people in the house work.
depth = -14050;   // the lighting is drawn at -14000, the snow at -14100
rings = [];       // sound rings on the floor: { x, y, radius, t }
ring_life = 24;   // frames a sound ring is shown
step_near = [];   // the nearest walking people: only they show footfall rings (npc_step_near_list, scr_juice)
coins = [];       // thrown coins: { x1, y1, x2, y2, t, life } (see player_coin_step in scr_stealth)
// A new house never starts close to BUSTED: the eye meter starts at most half full.
// The globals may not exist yet if this house is the first room (o_game is made later by o_player).
if (variable_global_exists("detect")) {
    global.detect = min(global.detect, 0.5);
} else {
    global.detect = 0;
}

// --- The shadow gem on the HUD (Draw GUI): how lit the burglar is (stealth_light_band)
gem_light = 0.3;   // the light shown, eased towards the real light under the burglar
gem_band = 1;      // its band: 0 DARK, 1 DIM, 2 LIT, 3 BRIGHT
gem_pop = 0;       // 1 when the band just changed, fades to 0 (the gem pops a little bigger)
gem_cover = false; // last frame's COVER (global.in_cover): the gem pops when you get into cover
// COVER (1.1): true while a watcher could see this spot but only furniture hides you
// (stealth_cover_at in scr_stealth, set every End Step). Shown under the gem.
global.in_cover = false;

// --- The live badge chips on the HUD (Draw GUI, see house_badges_now in scr_score)
toasts = [];                 // "GHOST lost: someone saw you" messages: { text, t } (shown one at a time)
badge_prev = undefined;      // last frame's "lost" flags of the 4 chips (undefined = not read yet)
badge_house = -1;            // global.house.start_time of the house badge_prev belongs to
chip_pop = [0, 0, 0, 0];     // frames left of each chip's "just lost" pop and shake
