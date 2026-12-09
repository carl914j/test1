/// In 2.5D rooms the "steal" prompt is drawn here, in Draw End, so the night lighting
/// does not darken it. Other rooms draw it in the Draw event, as before.
if (style25_active()) player_draw_prompt();
