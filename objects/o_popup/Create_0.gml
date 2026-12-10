/// A short text that floats up and fades, like "+$650" when something is stolen.
/// o_player creates it and sets the text. col is its colour: gold unless the maker sets
/// another one (the white "CLOSE CALL" of nerve_close_call in scr_score).
/// size and life_max (0.9) are its text size and how long it lives; loot_pickup_fx (scr_juice)
/// makes bigger, longer ones for valuable loot. sparks are little gold squares it also draws.
text = "";
life = 0;   // frames since it appeared
col = HUD_GOLD;
size = 16;        // text size (room px) once it has settled
life_max = 55;    // frames it lives (it fades out in the last 20)
sparks = [];      // { x, y, vx, vy } room px: little gold squares flying out (loot_pickup_fx)
