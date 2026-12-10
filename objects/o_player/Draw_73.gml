/// In 2.5D rooms the "steal" prompt is drawn here, in Draw End, so the night lighting
/// does not darken it. Other rooms draw it in the Draw event, as before.
/// Also the small "Q Knock" reminder over the burglar in the first runs (scr_stealth).
if (style25_active()) {
    player_draw_prompt();
    player_draw_knock_prompt();
}
