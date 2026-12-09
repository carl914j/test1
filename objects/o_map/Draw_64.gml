/// The route map: the roads, the nodes (coloured by where you can go), cash and lockpicks.
/// Uses: hover.
draw_box(0, 0, 1920, 1080, make_color_rgb(24, 26, 34), 1);

// Routes
draw_set_colour(make_color_rgb(90, 94, 110));
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _a = global.map[_i];
    for (var _k = 0; _k < array_length(_a.next); _k++) {
        var _b = global.map[_a.next[_k]];
        draw_line_width(_a.x, _a.y, _b.x, _b.y, 6);
    }
}

// Nodes: grey = not reachable, dark = visited, gold = you can go there, green = you are here
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _node = global.map[_i];
    var _col = make_color_rgb(150, 150, 160);
    if (_node.done) _col = make_color_rgb(70, 70, 80);
    if (map_can_go(_i)) _col = HUD_GOLD;
    if (_i == global.run.node) _col = HUD_GREEN;
    draw_set_colour(_col);
    draw_circle(_node.x, _node.y, (_i == hover) ? 50 : 42, false);
    ui_text(_node.x, _node.y, map_label(_node.kind), 20, HUD_DARK, 1);
    // Houses show their name under the circle ("The Cottage", see house_title in scr_score)
    if (_node.room != noone) ui_text(_node.x, _node.y + 70, house_title(_node.room), 22, c_white, 0.75);
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(40, 30, "Cash " + money_string(global.run.cash) + "     Lockpicks " + string(global.run.picks), 40, c_white, 1);
ui_text(40, 1010, "Click a gold circle to go there", 24, c_white, 0.6);
draw_set_colour(c_white);