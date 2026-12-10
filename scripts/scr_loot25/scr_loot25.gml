/// scr_loot25 - loot (o_item) in the 2.5D look: small pixel-art things instead of round icons.
///
/// How it works:
///   - An item's name picks its art (loot25_art_name): "Gold watch" -> "watch", "Rare book" -> "book".
///     Add your own words to loot25_table. Anything not in the table is a loot bag.
///   - Some art comes from the TopDownHouse_SmallItems sheet (painting, book, candle, vase,
///     clock, bottle, plate, teapot, paper, see loot25_look). The rest is painted from rows
///     of letters (loot25_rows), once, into global.s25_loot by style25_assets (scr_style25).
///     Each painted thing gets a LOOT25_CELL x LOOT25_CELL cell on that sprite.
///   - o_item draws the art in its Draw event (darkened by the night like everything else),
///     standing on its spot, and a soft gold glint in Draw End, after the lighting, so the loot
///     can still be found in the dark (loot25_draw and loot25_draw_glint).
///   - Flat rooms keep the old round icons (spr_loot, see loot_icon in scr_art).

#macro LOOT25_CELL 16   // size of one painted thing's cell on global.s25_loot (art pixels)


/// Words in an item's name -> the art to show. The first word that is found wins, so longer or
/// more exact words come first ("gold watch" is a watch, "gold coins" are coins).
/// A word starting with a space only matches at the start of a word (" ring" is not "string").
function loot25_table() {
    static _table = [
        ["watch", "watch"], ["clock", "clock"],
        ["candle", "candle"],
        ["coin", "coins"],
        ["gold", "gold"],
        ["cash", "cash"], ["money", "cash"], ["dollar", "cash"], ["bill", "cash"], ["wallet", "cash"],
        ["diamond", "diamond"], ["gem", "diamond"],
        ["jewelry", "necklace"], ["jewel", "diamond"],
        ["necklace", "necklace"], ["earring", "necklace"], [" ring", "necklace"],
        ["laptop", "laptop"], ["notebook", "laptop"], ["computer", "laptop"],
        ["tv", "tv"], ["television", "tv"], ["monitor", "tv"],
        ["tablet", "tablet"], ["ipad", "tablet"], ["phone", "tablet"],
        ["camera", "camera"],
        ["headphone", "headphones"],
        ["drill", "drill"], [" tool", "drill"],
        ["painting", "painting"], ["picture", "painting"],
        ["book", "book"],
        ["wine", "bottle"], ["bottle", "bottle"], ["whisk", "bottle"],
        ["silver", "plate"], ["cutlery", "plate"], ["plate", "plate"],
        ["vase", "vase"],
        ["teapot", "teapot"],
        ["document", "paper"], ["passport", "paper"],
    ];
    return _table;
}

/// Which art an item's name gets: a name from loot25_table, or "bag".
function loot25_art_name(_item_name) {
    var _s = " " + string_lower(_item_name);
    var _table = loot25_table();
    for (var _i = 0; _i < array_length(_table); _i++) {
        if (string_pos(_table[_i][0], _s) > 0) return _table[_i][1];
    }
    return "bag";
}

/// The painted things, in the order of their cells on global.s25_loot.
function loot25_painted_names() {
    static _names = ["cash", "gold", "coins", "diamond", "necklace", "watch", "laptop", "tv",
                     "tablet", "camera", "headphones", "drill", "bag"];
    return _names;
}

/// One piece of loot art: where it is on its sheet (art pixels). spr -1 = painted at runtime
/// (global.s25_loot, made by style25_assets: it does not exist yet when an item is created).
function loot25_part(_sx, _sy, _w, _h) {
    return { spr: TopDownHouse_SmallItems, sx: _sx, sy: _sy, w: _w, h: _h };
}

/// The art for an item's name. Run by o_item in its Create event.
function loot25_look(_item_name) {
    var _art = loot25_art_name(_item_name);
    // From the TopDownHouse_SmallItems sheet
    switch (_art) {
        case "painting": return loot25_part(2, 17, 12, 14);
        case "book":     return loot25_part(20, 55, 7, 8);
        case "candle":   return loot25_part(38, 49, 7, 14);
        case "vase":     return loot25_part(84, 48, 10, 15);
        case "clock":    return loot25_part(80, 16, 15, 15);
        case "bottle":   return loot25_part(101, 1, 6, 14);
        case "plate":    return loot25_part(1, 71, 14, 8);
        case "teapot":   return loot25_part(112, 116, 16, 11);
        case "paper":    return loot25_part(36, 22, 9, 9);
    }
    // Painted from rows of letters (loot25_rows)
    var _names = loot25_painted_names();
    var _cell = 0;
    for (var _i = 0; _i < array_length(_names); _i++) {
        if (_names[_i] == _art) _cell = _i;
    }
    var _rows = loot25_rows(_art);
    return { spr: -1, sx: _cell * LOOT25_CELL, sy: 0, w: string_length(_rows[0]), h: array_length(_rows) };
}

/// The colours of the letters in loot25_rows.
function loot25_colour(_c) {
    switch (_c) {
        case "o": return make_color_rgb(28, 18, 21);     // outline (INK, like the graded art sheets')
        case "y": return make_color_rgb(240, 190, 60);   // gold
        case "Y": return make_color_rgb(184, 128, 40);   // gold, dark
        case "w": return make_color_rgb(255, 238, 150);  // gold, shine
        case "g": return make_color_rgb(112, 172, 92);   // bank notes
        case "G": return make_color_rgb(70, 120, 64);    // bank notes, dark
        case "l": return make_color_rgb(176, 218, 146);  // bank notes, light
        case "c": return make_color_rgb(130, 226, 244);  // diamond
        case "C": return make_color_rgb(64, 150, 206);   // diamond, dark
        case "W": return make_color_rgb(250, 250, 255);  // white
        case "s": return make_color_rgb(200, 204, 216);  // silver
        case "S": return make_color_rgb(132, 138, 154);  // silver, dark
        case "k": return make_color_rgb(44, 46, 58);     // black plastic
        case "K": return make_color_rgb(88, 92, 108);    // grey plastic
        case "b": return make_color_rgb(96, 150, 228);   // screen
        case "B": return make_color_rgb(56, 88, 160);    // screen, dark
        case "r": return make_color_rgb(206, 56, 64);    // red
        case "R": return make_color_rgb(132, 32, 44);    // red, dark
        case "t": return make_color_rgb(166, 128, 82);   // loot bag
        case "T": return make_color_rgb(118, 88, 56);    // loot bag, dark
    }
    return c_fuchsia;
}

/// Paints every painted thing into global.s25_loot (one LOOT25_CELL cell each, in the order of
/// loot25_painted_names). Run once by style25_assets, while drawing.
function loot25_paint() {
    var _names = loot25_painted_names();
    var _count = array_length(_names);
    var _surf = surface_create(_count * LOOT25_CELL, LOOT25_CELL);
    surface_set_target(_surf);
    draw_clear_alpha(c_black, 0);
    for (var _i = 0; _i < _count; _i++) {
        var _rows = loot25_rows(_names[_i]);
        var _ox = _i * LOOT25_CELL;
        for (var _y = 0; _y < array_length(_rows); _y++) {
            var _row = _rows[_y];
            for (var _x = 0; _x < string_length(_row); _x++) {
                var _c = string_char_at(_row, _x + 1);
                if (_c != ".") draw_box(_ox + _x, _y, _ox + _x + 1, _y + 1, loot25_colour(_c), 1);
            }
        }
    }
    surface_reset_target();
    global.s25_loot = sprite_create_from_surface(_surf, 0, 0, _count * LOOT25_CELL, LOOT25_CELL, false, false, 0, 0);
    surface_free(_surf);
}

/// Where an item's art stands: its bottom middle, in whole art pixels (room pixels).
/// The art stands a little below the middle of the item's box, on its spot.
function loot25_foot_x() {
    return round(box_cx() / S25) * S25;
}
function loot25_foot_y() {
    return round((box_cy() + 6) / S25) * S25;
}

/// Is this item the one the burglar would steal right now?
function loot25_in_reach() {
    var _in_reach = false;
    var _me = id;
    with (o_player) {
        if (target == _me) _in_reach = true;
    }
    return _in_reach;
}

/// Run by o_item in its Draw event in a 2.5D room: a small shadow and the art, standing on
/// its spot. In reach it is lifted by one art pixel. Uses: look25.
function loot25_draw() {
    var _fx = loot25_foot_x();
    var _fy = loot25_foot_y();
    var _w = look25.w * S25;
    var _h = look25.h * S25;
    var _lift = loot25_in_reach() ? S25 : 0;

    draw_sprite_ext(spr_shadow, 0, _fx, _fy - 1, (_w + 6) / 64, 8 / 64, 0, c_white, 0.4);

    var _spr = style25_sheet(look25.spr);     // the night copy of TopDownHouse_SmallItems (scr_night25)
    if (look25.spr == -1) _spr = global.s25_loot;   // painted at runtime (loot25_paint)
    var _x1 = _fx - floor(look25.w / 2) * S25;
    style25_part(_spr, look25.sx, look25.sy, look25.w, look25.h, _x1, _fy - _h - _lift, false, 1);
}

/// Run by o_item in Draw End in a 2.5D room, after the night lighting: a faint gold glow
/// that slowly pulses, and now and then a small white sparkle on a corner of the art.
/// Brighter while it is in reach. The item a Fence Order asks for (house_order_name in scr_map)
/// glows twice as strong and sends out a gold ring every ORDER_GLINT_EVERY frames.
/// Uses: look25, bob (a random start, so items do not pulse together), item_name.
function loot25_draw_glint() {
    var _fx = loot25_foot_x();
    var _fy = loot25_foot_y();
    var _w = look25.w * S25;
    var _h = look25.h * S25;
    var _cy = _fy - _h * 0.5;
    var _in_reach = loot25_in_reach();
    var _pulse = 0.5 + 0.5 * sin(current_time / 300 + bob);
    var _ordered = (house_order_name() != "" && item_name == house_order_name());
    var _boost = _ordered ? 2 : 1;

    gpu_set_blendmode(bm_add);
    var _glow = (max(_w, _h) + 20) / 96;   // spr_glow is 96 pixels across
    if (_in_reach) {
        draw_sprite_ext(spr_glow, 0, _fx, _cy, _glow * 1.4, _glow * 1.4, 0, c_white, 0.3 * _boost);
    } else {
        draw_sprite_ext(spr_glow, 0, _fx, _cy, _glow, _glow, 0, HUD_GOLD, (0.1 + 0.08 * _pulse) * _boost);
    }
    if (_ordered) house_order_ring(_fx, _cy, max(_w, _h) * 0.5 + 4);   // the order's gold ring (scr_map)

    // The sparkle: a little "+" that flashes for a moment every 2.4 seconds
    var _t = (current_time / 2400 + bob / 360) mod 1;
    if (_t < 0.2) {
        var _s = sin(_t / 0.2 * pi);   // 0 -> 1 -> 0
        var _sx = _fx + floor(look25.w / 2) * S25 - S25;
        var _sy = _fy - _h + S25;
        var _len = round(1 + 2 * _s) * S25;
        draw_box(_sx - _len, _sy, _sx + _len + S25, _sy + S25, c_white, 0.8 * _s);
        draw_box(_sx, _sy - _len, _sx + S25, _sy + _len + S25, c_white, 0.8 * _s);
    }
    gpu_set_blendmode(bm_normal);
}

/// The painted things as rows of letters (colours: loot25_colour). "." is see-through.
/// Each row is 14 letters wide, at most LOOT25_CELL rows.
function loot25_rows(_art) {
    switch (_art) {
        case "cash":
            return [
                "..............",
                "...oooooooooo.",
                "..ogglllllggo.",
                ".oooooooooooo.",
                ".oglllyyylllgo",
                "ooooooyyyooooo",
                "oglllgyyyglllo",
                "oggGGgyyygGGgo",
                "oggggGyyyGgggo",
                "oooooooooooooo",
            ];
        case "gold":
            return [
                "...oooooo.....",
                "..owwwwwyo....",
                ".oyyyyyyYo....",
                ".oooooooooooo.",
                "..owwwwyoowwyo",
                ".oyyyyyYoyyyYo",
                ".oYYYYYYoYYYYo",
                ".oooooooooooo.",
            ];
        case "coins":
            return [
                "....oooo......",
                "...owwwyo.....",
                "...oYYYYo.....",
                "...owwwyooooo.",
                "..ooYYYYowwyo.",
                ".owwwyoowYYYo.",
                ".oYYYYooowwyo.",
                ".owwwyowYYYYo.",
                ".oYYYYooooooo.",
                "..oooo........",
            ];
        case "diamond":
            return [
                "...oooooooo...",
                "..owWcWccCCo..",
                ".oWWccccCCCCo.",
                "oooooooooooooo",
                ".oWcccccCCCCo.",
                "..oWcccCCCCo..",
                "...oWccCCCo...",
                "....oWcCCo....",
                ".....oWCo.....",
                "......oo......",
            ];
        case "necklace":
            return [
                ".oo.......oo..",
                "oyo.......oyo.",
                ".oyo.....oyo..",
                "..oyo...oyo...",
                "...oyoooyo....",
                "....ooroo.....",
                "....orrRo.....",
                ".....oRo......",
                "......o.......",
            ];
        case "watch":
            return [
                "....oooo......",
                "....oSSo......",
                "...oooooo.....",
                "..oyyyyyyo....",
                "..oyWWWWyo....",
                "..oyWkWWyoo...",
                "..oyWWkWyo....",
                "..oyWWWWyo....",
                "..oyyyyyyo....",
                "...oooooo.....",
                "....oSSo......",
                "....oooo......",
            ];
        case "laptop":
            return [
                "..oooooooooo..",
                "..oKKKKKKKKo..",
                "..oKbbbbbbKo..",
                "..oKbBbbbbKo..",
                "..oKbbbbbBKo..",
                "..oKKKKKKKKo..",
                ".oooooooooooo.",
                "osssssssssssso",
                "oSSSSSSSSSSSSo",
                "oooooooooooooo",
            ];
        case "tv":
            return [
                "oooooooooooooo",
                "okkkkkkkkkkkko",
                "okbbbbbbbbbbko",
                "okbBbbbbbbbbko",
                "okbbbbbbbbbbko",
                "okbbbbbbbbBbko",
                "okkkkkkkkkkkko",
                "oooooooooooooo",
                "....okkkko....",
                "...oooooooo...",
            ];
        case "tablet":
            return [
                "..oooooooo....",
                "..okkkkkko....",
                "..okbbbbko....",
                "..okbBbbko....",
                "..okbbbbko....",
                "..okbbbBko....",
                "..okbbbbko....",
                "..okkKkkko....",
                "..oooooooo....",
            ];
        case "camera":
            return [
                "..oooo........",
                ".okKKko.......",
                "ooooooooooooo.",
                "okkkkkkkkkkro.",
                "okKoooooKKkko.",
                "okKocCCoKkkko.",
                "okKoCWCoKkkko.",
                "okKoCCCoKkkko.",
                "okkoooookkkko.",
                "ooooooooooooo.",
            ];
        case "headphones":
            return [
                "....oooooo....",
                "...oKKKKKKo...",
                "..oKoooooKKo..",
                "..oKo....oKo..",
                ".oooo....oooo.",
                ".orRo....orRo.",
                ".orRo....orRo.",
                ".oooo....oooo.",
            ];
        case "drill":
            return [
                "..ooooooooo...",
                ".oyyyyyyyyoooo",
                ".oyYYYYYYyoSSS",
                ".oyyyyyyyyoooo",
                "..oooyyyoo....",
                "....okkko.....",
                "....okkko.....",
                "....oyyyo.....",
                "....ooooo.....",
            ];
    }
    return [   // "bag": the loot bag, for anything else
        ".....oooo.....",
        "....otTTto....",
        "...oootTooo...",
        "..otttttttTo..",
        ".otttttttttTo.",
        ".ottyyyytttTo.",
        ".ottyttyyttTo.",
        ".otttyyytttTo.",
        ".otttttttttTo.",
        "..oTTTTTTTTo..",
        "...oooooooo...",
    ];
}
