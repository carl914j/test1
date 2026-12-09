/// The stealth controller of a 2.5D room. o_world25 creates it, so it never has to be placed.
/// It fills the eye meter, draws the vision cones and the sound rings on the floor (after
/// the night lighting, so they stay visible), and the eye meter and "SNEAKING" on the HUD.
/// See scr_stealth for how sneaking, noise and the people in the house work.
depth = -14050;   // the lighting is drawn at -14000, the snow at -14100
rings = [];       // sound rings on the floor: { x, y, radius, t }
ring_life = 24;   // frames a sound ring is shown
coins = [];       // thrown coins: { x1, y1, x2, y2, t, life } (see player_coin_step in scr_stealth)
// A new house never starts close to BUSTED: the eye meter starts at most half full.
// The globals may not exist yet if this house is the first room (o_game is made later by o_player).
if (variable_global_exists("detect")) {
    global.detect = min(global.detect, 0.5);
} else {
    global.detect = 0;
}
