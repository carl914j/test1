/// scr_style25 - the 2.5D night look: 3/4-view pixel art, depth sorting and lighting.
///
/// A room switches to this look when it contains one o_world25. Rooms without it
/// look and play exactly as before.
///
/// How the look works:
///   - Pixel art from the TopDownHouse sheets, drawn 2x: one art pixel = 2 room pixels.
///     The camera shows 960x540 room pixels on the 1920x1080 screen, so every art
///     pixel ends up as a crisp 4x4 block of screen pixels.
///   - 3/4 view: walls and furniture show their front face. Whatever is lower on the
///     screen is drawn on top (depth = -bottom edge), so you can walk behind a sofa.
///   - The rectangle you place in the room editor is where a thing STANDS on the floor.
///     Walls and furniture are drawn taller than that, upwards.
///   - Night: the room is tinted dark blue and every o_light25 adds a pool of light.
///
/// Objects:
///   o_world25   - place one per room: turns the look on (camera, lighting, snow)
///   o_floor25   - stretchable floor (style: wood, wood light, carpet, tiles, snow)
///   o_wall25    - wall; its rectangle is the wall's foot (style + windows)
///   o_prop25    - solid furniture (kind: sofa, fridge, bookshelf ...)
///   o_decor25   - walk-over decoration (kind: rug, rug long, rug oval, table lamp ...)
///   o_light25   - a light (lamps and the fireplace make their own)
///   o_npc25     - a person living in the house (see scr_stealth)

#macro S25 2              // room pixels per art pixel
#macro S25_WALL_H 48      // height of a wall's front face, in art pixels (96 room pixels)
#macro S25_VIEW_W 960     // camera size in room pixels (shown at 2x on a 1920x1080 screen)
#macro S25_VIEW_H 540

#macro S25_CAP      make_color_rgb(99, 57, 25)    // top of a wall
#macro S25_CAP_EDGE make_color_rgb(58, 32, 14)    // outline around the top of a wall
#macro S25_NIGHT    make_color_rgb(40, 48, 92)    // colour of the darkness


// ============================================================== basics

/// Is the current room using the 2.5D look?
function style25_active() {
    return instance_exists(o_world25);
}

/// Draws part of an art sheet at 2x. _x, _y is the top-left corner in room pixels.
/// _flip mirrors it left-to-right (it still covers the same rectangle).
function style25_part(_spr, _sx, _sy, _w, _h, _x, _y, _flip, _alpha) {
    if (_flip) {
        draw_sprite_part_ext(_spr, 0, _sx, _sy, _w, _h, _x + _w * S25, _y, -S25, S25, c_white, _alpha);
    } else {
        draw_sprite_part_ext(_spr, 0, _sx, _sy, _w, _h, _x, _y, S25, S25, c_white, _alpha);
    }
}

/// Fills a rectangle (room pixels) by repeating a block of an art sheet (art pixels).
/// The blocks line up across the whole room, so floors placed next to each other match.
function style25_tile(_spr, _sx, _sy, _sw, _sh, _x1, _y1, _x2, _y2, _alpha) {
    var _cw = _sw * S25;
    var _ch = _sh * S25;
    for (var _cx = floor(_x1 / _cw); _cx * _cw < _x2; _cx++) {
        for (var _cy = floor(_y1 / _ch); _cy * _ch < _y2; _cy++) {
            var _tx1 = max(_x1, _cx * _cw);
            var _ty1 = max(_y1, _cy * _ch);
            var _tx2 = min(_x2, (_cx + 1) * _cw);
            var _ty2 = min(_y2, (_cy + 1) * _ch);
            if (_tx2 > _tx1 && _ty2 > _ty1) {
                draw_sprite_part_ext(_spr, 0,
                    _sx + (_tx1 - _cx * _cw) / S25, _sy + (_ty1 - _cy * _ch) / S25,
                    (_tx2 - _tx1) / S25, (_ty2 - _ty1) / S25,
                    _tx1, _ty1, S25, S25, c_white, _alpha);
            }
        }
    }
}

/// Is the player standing behind this rectangle (so it should turn see-through)?
/// _base is the y where the thing stands; the player is behind it when their feet are above that.
function style25_hides_player(_x1, _y1, _x2, _y2, _base) {
    var _hidden = false;
    with (o_player) {
        var _px = box_cx();
        var _py = box_y2();
        if (_py < _base && _px + 14 > _x1 && _px - 14 < _x2 && _py > _y1 && _py - 44 < _y2) _hidden = true;
    }
    return _hidden;
}


// ============================================================== art made at runtime

/// The burglar, as rows of pixels. Each letter is a colour (see style25_pixel_colour).
/// 16 x 23 pixels per frame: head rows + body rows + leg rows.
function style25_burglar_rows(_dir, _step) {
    var _head, _body, _legs;
    if (_dir == 0) {   // facing the camera
        _head = [
            "................",
            ".....oooooo.....",
            "....orrrrrro....",
            "...orrrrrrrro...",
            "...orrrrrrrro...",
            "..oRRRRRRRRRRo..",
            "..oRrRrRrRrRRo..",
            "...osssssssso...",
            "...osesssseso...",
            "...osesssseso...",
            "....oSssssSo....",
        ];
        _body = [
            "...ooggggggoo...",
            "..ogggGggGgggo..",
            "..oggGggggGggo..",
            ".osgGggggggGgso.",
            ".osoGggggggGoso.",
            "..ooGGGGGGGGoo..",
        ];
    } else if (_dir == 1) {   // facing away (the loot bag on the back)
        _head = [
            "................",
            ".....oooooo.....",
            "....orrrrrro....",
            "...orrrrrrrro...",
            "...orrrrrrrro...",
            "..oRRRRRRRRRRo..",
            "..oRrRrRrRrRRo..",
            "...oRRRRRRRRo...",
            "...oRRRRRRRRo...",
            "...oSSSSSSSSo...",
            "....oSSSSSSo....",
        ];
        _body = [
            "...ooggggggoo...",
            "..oggoyyyyoggo..",
            "..ogoyyyyyyogo..",
            ".osgoyYyyYyogso.",
            ".osooYYYYYYoGso.",
            "..ooGoooooooo...",
        ];
    } else {   // side view, facing right (mirrored for left)
        _head = [
            "................",
            ".....ooooo......",
            "....orrrrro.....",
            "...orrrrrrro....",
            "...orrrrrrro....",
            "..oRRRRRRRRRo...",
            "..oRrRrRRRRRo...",
            "...oRRssssso....",
            "...oRRssseso....",
            "...oRRsssssoo...",
            "....oSSsssso....",
        ];
        _body = [
            "....oggggggo....",
            "...oyogggggo....",
            "...oyygGgggo....",
            "...oyygGggsso...",
            "...oYYgGggsoo...",
            "....ooGGGGo.....",
        ];
    }

    if (_dir == 2) {
        switch (_step) {
            case 1:  _legs = ["....oppppppo....", "...oppppoppo....", "...oppo..oppo...", "...obbo..obbbo..", "...oooo..ooooo..", "................"]; break;
            case 2:  _legs = ["....oppppppo....", "....oppPpppo....", ".....oppPpo.....", ".....obbbbbo....", ".....ooooooo....", "................"]; break;
            default: _legs = ["....oppppppo....", "....opppPppo....", "....opppPppo....", "....obbbbbbbo...", "....ooooooooo...", "................"]; break;
        }
    } else {
        switch (_step) {
            case 1:  _legs = ["...oppppppppo...", "...opppoopppo...", "...obbboopppo...", "...oooooobbbo...", "........ooooo...", "................"]; break;
            case 2:  _legs = ["...oppppppppo...", "...opppoopppo...", "...opppoobbbo...", "...obbboooooo...", "...ooooo........", "................"]; break;
            default: _legs = ["...oppppppppo...", "...opppoopppo...", "...opppoopppo...", "...obbboobbbo...", "...oooooooooo...", "................"]; break;
        }
    }

    return array_concat(_head, _body, _legs);
}

function style25_pixel_colour(_c) {
    switch (_c) {
        case "o": return make_color_rgb(35, 26, 33);     // outline
        case "e": return make_color_rgb(35, 26, 33);     // eyes
        case "r": return make_color_rgb(184, 52, 46);    // beanie
        case "R": return make_color_rgb(132, 36, 40);    // beanie, dark
        case "s": return make_color_rgb(238, 190, 150);  // skin
        case "S": return make_color_rgb(205, 148, 112);  // skin, shade
        case "g": return make_color_rgb(70, 96, 66);     // jacket
        case "G": return make_color_rgb(48, 66, 48);     // jacket, dark
        case "p": return make_color_rgb(58, 58, 78);     // trousers
        case "P": return make_color_rgb(42, 42, 58);     // trousers, dark
        case "b": return make_color_rgb(52, 38, 32);     // boots
        case "y": return make_color_rgb(150, 118, 76);   // loot bag
        case "Y": return make_color_rgb(112, 86, 54);    // loot bag, dark
    }
    return c_fuchsia;
}

/// Paints rows of pixel letters onto the current surface, one pixel per letter.
function style25_paint_rows(_rows) {
    for (var _y = 0; _y < array_length(_rows); _y++) {
        var _row = _rows[_y];
        for (var _x = 0; _x < string_length(_row); _x++) {
            var _c = string_char_at(_row, _x + 1);
            if (_c != ".") draw_box(_x, _y, _x + 1, _y + 1, style25_pixel_colour(_c), 1);
        }
    }
}

/// A person living in the house (o_npc25), as rows of pixels: the burglar's shape, with
/// hair instead of a beanie and no loot bag. The letters h/H (hair), c/C (clothes),
/// q/Q (trousers) and f (shoes) get their colours from an outfit (see style25_outfit).
function style25_npc_rows(_dir, _step) {
    var _rows = style25_burglar_rows(_dir, _step);

    // Body rows 11-16: plain clothes, no loot bag
    var _body;
    if (_dir == 2) {
        _body = [
            "....occcccco....",
            "....occcccco....",
            "....occCccco....",
            "....occCccsso...",
            "....occCccsoo...",
            "....ooCCCCo.....",
        ];
    } else {
        _body = [
            "...ooccccccoo...",
            "..ocacCccCccco..",
            "..occCccccCcco..",
            ".oscCccccccCcso.",
            ".osoCccccccCoso.",
            "..ooCCCCCCCCoo..",
        ];
    }
    if (_dir == 1) _body[1] = "..occcCccCccco..";   // seen from behind: no pocket or badge
    for (var _i = 0; _i < 6; _i++) _rows[11 + _i] = _body[_i];

    // Beanie -> hair, burglar trousers and boots -> the outfit's
    for (var _y = 0; _y < array_length(_rows); _y++) {
        var _row = _rows[_y];
        _row = string_replace_all(_row, "r", "h");
        _row = string_replace_all(_row, "R", "H");
        _row = string_replace_all(_row, "p", "q");
        _row = string_replace_all(_row, "P", "Q");
        _row = string_replace_all(_row, "b", "f");
        _rows[_y] = _row;
    }
    return _rows;
}

/// The colours of an outfit for style25_npc_rows. Letters not listed use the burglar's colours.
/// "pyjamas" (sleepers), "house" and "dress" (people at home), "guard" (patrols),
/// "butler" and "maid" (the mansion's staff).
function style25_outfit(_name) {
    switch (string_lower(_name)) {
        case "pyjamas":
            return {
                h: make_color_rgb(122, 78, 48),  H: make_color_rgb(88, 54, 34),     // hair
                c: make_color_rgb(150, 182, 222), C: make_color_rgb(108, 134, 186), // pyjama top
                a: make_color_rgb(150, 182, 222),                                   // pocket
                q: make_color_rgb(140, 170, 214), Q: make_color_rgb(100, 124, 176), // pyjama trousers
                f: make_color_rgb(168, 62, 62),                                     // slippers
            };
        case "dress":
            return {
                h: make_color_rgb(222, 182, 98),  H: make_color_rgb(176, 136, 66),
                c: make_color_rgb(132, 82, 152),  C: make_color_rgb(96, 58, 114),
                a: make_color_rgb(222, 182, 98),                                    // necklace
                q: make_color_rgb(74, 72, 84),    Q: make_color_rgb(54, 52, 62),
                f: make_color_rgb(60, 44, 36),
            };
        case "guard":
            return {
                h: make_color_rgb(44, 40, 46),    H: make_color_rgb(28, 26, 32),
                c: make_color_rgb(54, 66, 108),   C: make_color_rgb(38, 46, 80),    // uniform
                a: make_color_rgb(255, 214, 74),                                    // badge
                q: make_color_rgb(44, 48, 64),    Q: make_color_rgb(32, 34, 46),
                f: make_color_rgb(26, 24, 26),
            };
        case "butler":
            return {
                h: make_color_rgb(150, 150, 158), H: make_color_rgb(112, 112, 120), // grey hair
                c: make_color_rgb(40, 38, 48),    C: make_color_rgb(26, 24, 32),    // black tailcoat
                a: make_color_rgb(236, 236, 242),                                   // white shirt
                q: make_color_rgb(36, 34, 42),    Q: make_color_rgb(24, 22, 28),
                f: make_color_rgb(20, 18, 22),
            };
        case "maid":
            return {
                h: make_color_rgb(96, 60, 40),    H: make_color_rgb(70, 42, 28),
                c: make_color_rgb(44, 44, 64),    C: make_color_rgb(30, 30, 46),    // dark dress
                a: make_color_rgb(236, 236, 242),                                   // white collar
                q: make_color_rgb(226, 228, 238), Q: make_color_rgb(190, 194, 210), // white apron
                f: make_color_rgb(26, 24, 26),
            };
    }
    return {   // "house": red jumper and jeans
        h: make_color_rgb(74, 48, 32),    H: make_color_rgb(52, 34, 24),
        c: make_color_rgb(178, 72, 62),   C: make_color_rgb(132, 50, 46),
        a: make_color_rgb(178, 72, 62),
        q: make_color_rgb(72, 92, 142),   Q: make_color_rgb(54, 68, 106),
        f: make_color_rgb(60, 44, 36),
    };
}

/// Paints rows of pixel letters at (_ox, _oy) on the current surface, with an outfit's colours.
function style25_paint_outfit(_rows, _outfit, _ox, _oy) {
    for (var _y = 0; _y < array_length(_rows); _y++) {
        var _row = _rows[_y];
        for (var _x = 0; _x < string_length(_row); _x++) {
            var _c = string_char_at(_row, _x + 1);
            if (_c != ".") {
                var _col = variable_struct_exists(_outfit, _c) ? _outfit[$ _c] : style25_pixel_colour(_c);
                draw_box(_ox + _x, _oy + _y, _ox + _x + 1, _oy + _y + 1, _col, 1);
            }
        }
    }
}

/// Paints a person asleep: lying on their side (head on the left, on a pillow), eyes
/// closed, under a blanket. Fits the 24 x 23 NPC frame, resting on its bottom edge.
function style25_paint_lying(_outfit) {
    var _outline = style25_pixel_colour("o");

    // Pillow
    draw_box(0, 7, 12, 23, _outline, 1);
    draw_box(1, 8, 11, 22, make_color_rgb(226, 228, 238), 1);

    // The standing figure turned a quarter: its top row becomes the left column.
    var _rows = style25_npc_rows(0, 0);
    for (var _y = 0; _y < array_length(_rows); _y++) {
        var _row = string_replace_all(_rows[_y], "e", "S");   // eyes closed
        for (var _x = 0; _x < string_length(_row); _x++) {
            var _c = string_char_at(_row, _x + 1);
            if (_c != ".") {
                var _col = variable_struct_exists(_outfit, _c) ? _outfit[$ _c] : style25_pixel_colour(_c);
                draw_box(_y + 1, 22 - _x, _y + 2, 23 - _x, _col, 1);
            }
        }
    }

    // Blanket over the body and legs, with a folded edge and a stripe
    var _blanket = make_color_rgb(96, 128, 90);
    var _blanket_dark = make_color_rgb(70, 96, 66);
    draw_box(12, 7, 24, 23, _outline, 1);
    draw_box(13, 8, 23, 22, _blanket, 1);
    draw_box(13, 8, 15, 22, make_color_rgb(132, 164, 120), 1);
    draw_box(18, 8, 19, 22, _blanket_dark, 1);
    draw_box(13, 21, 23, 22, _blanket_dark, 1);
}

/// A bed seen from the front, as rows of pixels: the headboard on the left (where the pillow
/// is), the footboard on the right, a green blanket. _double: a deeper bed with two pillows.
/// The letters' colours are in style25_bed_colours. Used by style25_assets (global.s25_made).
function style25_bed_rows(_double) {
    if (_double) {
        return [
            "oooooo..............................",
            "oWWwdo..............................",
            "oWWwdo..............................",
            "oWWwdo..............................",
            "oWWwdo..............................",
            "oWWwdoooooooooooooooooooooooooo.....",
            "oWWwdossssssssskkbbbbbbbBbbbbbo.....",
            "oWWwdossssssssskkbbbbbbbBbbbbbo.....",
            "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboooooo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSPPPPPPSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSPPPPPPSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboWWwdo",
            "oWWwdossssssssskkBBBBBBBBBBBBBoWWwdo",
            "oWWwdossssssssskkbbbbbbbBbbbbboWWwdo",
            "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
            "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
            "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
            "oWWwdoWWWWWWWWWWWWWWWWWWWWWWWWoWWwdo",
            "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
            "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
            "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
            "oWWwdoddddddddddddddddddddddddoWWwdo",
            "oooooooooooooooooooooooooooooooooooo",
            ".oddo..........................oddo.",
            ".oddo..........................oddo.",
            ".oooo..........................oooo.",
        ];
    }
    return [
        "oooooo..............................",
        "oWWwdo..............................",
        "oWWwdo..............................",
        "oWWwdo..............................",
        "oWWwdo..............................",
        "oWWwdoooooooooooooooooooooooooo.....",
        "oWWwdossssssssskkbbbbbbbBbbbbbo.....",
        "oWWwdossssssssskkbbbbbbbBbbbbbo.....",
        "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboooooo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSppppppSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSPPPPPPSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSSSSSSSSskkbbbbbbbBbbbbboWWwdo",
        "oWWwdossssssssskkBBBBBBBBBBBBBoWWwdo",
        "oWWwdossssssssskkbbbbbbbBbbbbboWWwdo",
        "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
        "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
        "oWWwdoSSSSSSSSSBBBBBBBBBBBBBBBoWWwdo",
        "oWWwdoWWWWWWWWWWWWWWWWWWWWWWWWoWWwdo",
        "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
        "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
        "oWWwdowwwwwwwwwwwwwwwwwwwwwwwwoWWwdo",
        "oWWwdoddddddddddddddddddddddddoWWwdo",
        "oooooooooooooooooooooooooooooooooooo",
        ".oddo..........................oddo.",
        ".oddo..........................oddo.",
        ".oooo..........................oooo.",
    ];
}

/// The colours of the letters in style25_bed_rows.
function style25_bed_colours() {
    return {
        o: make_color_rgb(35, 26, 33),     // outline
        w: make_color_rgb(145, 80, 39),    // wood
        W: make_color_rgb(176, 108, 58),   // wood, lit
        d: make_color_rgb(117, 61, 30),    // wood, dark
        s: make_color_rgb(226, 228, 238),  // sheet
        S: make_color_rgb(188, 192, 210),  // sheet, shade
        p: make_color_rgb(244, 244, 250),  // pillow
        P: make_color_rgb(206, 208, 222),  // pillow, shade
        b: make_color_rgb(96, 128, 90),    // blanket (the same green as a sleeper's, see style25_paint_lying)
        B: make_color_rgb(70, 96, 66),     // blanket, dark
        k: make_color_rgb(132, 164, 120),  // blanket, folded edge
    };
}

/// The sprite of an outfit (made in style25_assets). Unknown names get "house".
function style25_npc_sprite(_outfit) {
    var _key = string_lower(_outfit);
    if (variable_struct_exists(global.s25_npc, _key)) return global.s25_npc[$ _key];
    return global.s25_npc[$ "house"];
}

/// A repeatable "random" number from 0 to 1 for a pixel.
function style25_hash(_x, _y) {
    return frac(abs(sin(_x * 12.9898 + _y * 78.233) * 43758.5453));
}

/// Builds the sprites this look makes from code: the burglar, the soft light, snow,
/// the outside wall, a snowflake, the people living in the houses, the beds and some loot. Runs once per game, from o_world25's Draw Begin
/// (sprites can only be painted while drawing).
function style25_assets() {
    if (variable_global_exists("s25_ready") && global.s25_ready) return;
    global.s25_ready = true;

    gpu_set_texfilter(false);
    gpu_set_blendmode(bm_normal);

    // --- The burglar: 9 frames, 16 x 23 pixels, origin at the feet.
    //     0-2 facing the camera, 3-5 facing away, 6-8 side view (facing right).
    //     In each group: standing, step 1, step 2.
    var _surf = surface_create(16, 23);
    global.s25_burglar = -1;
    for (var _dir = 0; _dir < 3; _dir++) {
        for (var _step = 0; _step < 3; _step++) {
            surface_set_target(_surf);
            draw_clear_alpha(c_black, 0);
            style25_paint_rows(style25_burglar_rows(_dir, _step));
            surface_reset_target();
            if (global.s25_burglar == -1) {
                global.s25_burglar = sprite_create_from_surface(_surf, 0, 0, 16, 23, false, false, 8, 22);
            } else {
                sprite_add_from_surface(global.s25_burglar, _surf, 0, 0, 16, 23, false, false);
            }
        }
    }
    surface_free(_surf);

    // --- Soft round light: white in the middle, black at the edge (128 x 128).
    _surf = surface_create(128, 128);
    surface_set_target(_surf);
    draw_clear(c_black);
    draw_set_circle_precision(64);
    for (var _r = 63; _r >= 1; _r--) {
        var _v = sqr(1 - _r / 64);
        var _col = make_color_rgb(255 * _v, 255 * _v, 255 * _v);
        draw_circle_color(64, 64, _r, _col, _col, false);
    }
    draw_set_circle_precision(24);
    surface_reset_target();
    global.s25_light = sprite_create_from_surface(_surf, 0, 0, 128, 128, false, false, 64, 64);
    surface_free(_surf);

    // --- Snow on the ground (32 x 32 art pixels, tiles seamlessly).
    _surf = surface_create(32, 32);
    surface_set_target(_surf);
    draw_clear(make_color_rgb(206, 214, 232));
    for (var _sx = 0; _sx < 32; _sx++) {
        for (var _sy = 0; _sy < 32; _sy++) {
            var _hash = style25_hash(_sx, _sy);
            if (_hash > 0.93) draw_box(_sx, _sy, _sx + 1, _sy + 1, make_color_rgb(236, 241, 250), 1);
            else if (_hash < 0.06) draw_box(_sx, _sy, _sx + 1, _sy + 1, make_color_rgb(184, 194, 218), 1);
        }
    }
    surface_reset_target();
    global.s25_snow = sprite_create_from_surface(_surf, 0, 0, 32, 32, false, false, 0, 0);
    surface_free(_surf);

    // --- The outside of the house: dark wooden siding on a stone base (32 x 48 art pixels).
    _surf = surface_create(32, S25_WALL_H);
    surface_set_target(_surf);
    var _plank = make_color_rgb(62, 48, 46);
    var _plank_dark = make_color_rgb(44, 33, 33);
    var _plank_light = make_color_rgb(74, 58, 54);
    draw_clear(_plank);
    for (var _py = 0; _py < S25_WALL_H - 10; _py += 6) {
        draw_box(0, _py, 32, _py + 1, _plank_light, 1);      // lit top edge of each plank
        draw_box(0, _py + 5, 32, _py + 6, _plank_dark, 1);   // shadow under each plank
        var _joint = 6 + (((_py div 6) * 11) mod 26);        // staggered plank ends
        draw_box(_joint, _py, _joint + 1, _py + 5, _plank_dark, 1);
    }
    var _stone = make_color_rgb(78, 78, 88);
    var _mortar = make_color_rgb(50, 50, 58);
    draw_box(0, S25_WALL_H - 10, 32, S25_WALL_H, _stone, 1);
    draw_box(0, S25_WALL_H - 10, 32, S25_WALL_H - 9, _mortar, 1);
    draw_box(0, S25_WALL_H - 5, 32, S25_WALL_H - 4, _mortar, 1);
    draw_box(0, S25_WALL_H - 1, 32, S25_WALL_H, _mortar, 1);
    for (var _mx = 0; _mx < 32; _mx += 8) {
        draw_box(_mx, S25_WALL_H - 9, _mx + 1, S25_WALL_H - 5, _mortar, 1);
        draw_box(_mx + 4, S25_WALL_H - 4, _mx + 5, S25_WALL_H - 1, _mortar, 1);
    }
    surface_reset_target();
    global.s25_siding = sprite_create_from_surface(_surf, 0, 0, 32, S25_WALL_H, false, false, 0, 0);
    surface_free(_surf);

    // --- A snowflake: one art pixel.
    _surf = surface_create(2, 2);
    surface_set_target(_surf);
    draw_clear(c_white);
    surface_reset_target();
    global.s25_flake = sprite_create_from_surface(_surf, 0, 0, 2, 2, false, false, 1, 1);
    surface_free(_surf);

    // --- The people living in the houses (o_npc25): one sprite per outfit, 24 x 23 pixels,
    //     origin at the feet. Frames 0-8 are laid out like the burglar's; frame 9 is asleep.
    global.s25_npc = {};
    var _outfits = ["pyjamas", "house", "dress", "guard", "butler", "maid"];
    _surf = surface_create(24, 23);
    for (var _o = 0; _o < array_length(_outfits); _o++) {
        var _outfit = style25_outfit(_outfits[_o]);
        var _spr = -1;
        for (var _f = 0; _f < 10; _f++) {
            surface_set_target(_surf);
            draw_clear_alpha(c_black, 0);
            if (_f < 9) {
                style25_paint_outfit(style25_npc_rows(_f div 3, _f mod 3), _outfit, 4, 0);
            } else {
                style25_paint_lying(_outfit);
            }
            surface_reset_target();
            if (_spr == -1) {
                _spr = sprite_create_from_surface(_surf, 0, 0, 24, 23, false, false, 12, 22);
            } else {
                sprite_add_from_surface(_spr, _surf, 0, 0, 24, 23, false, false);
            }
        }
        global.s25_npc[$ _outfits[_o]] = _spr;
    }
    surface_free(_surf);

    // --- Furniture the art sheets do not have (o_prop25 kinds whose catalog sprite is -1):
    //     the single bed at x 0, the double bed at x 36 (see style25_bed_rows).
    var _bed_colours = style25_bed_colours();
    _surf = surface_create(72, 46);
    surface_set_target(_surf);
    draw_clear_alpha(c_black, 0);
    style25_paint_outfit(style25_bed_rows(false), _bed_colours, 0, 0);
    style25_paint_outfit(style25_bed_rows(true), _bed_colours, 36, 0);
    surface_reset_target();
    global.s25_made = sprite_create_from_surface(_surf, 0, 0, 72, 46, false, false, 0, 0);
    surface_free(_surf);

    // --- Loot that is not on the art sheets (cash, gold, a laptop ...): global.s25_loot (scr_loot25).
    loot25_paint();
}


// ============================================================== floors and walls

/// Draws a floor style over a rectangle (room pixels).
function style25_floor_draw(_style, _x1, _y1, _x2, _y2) {
    var _s = string_lower(_style);
    var _fw = TopDownHouse_FloorsAndWalls;
    if (string_pos("snow", _s) > 0) {
        style25_tile(global.s25_snow, 0, 0, 32, 32, _x1, _y1, _x2, _y2, 1);
    } else if (string_pos("light", _s) > 0) {
        style25_tile(_fw, 145, 81, 62, 32, _x1, _y1, _x2, _y2, 1);
    } else if (string_pos("wood", _s) > 0) {
        style25_tile(_fw, 17, 81, 62, 32, _x1, _y1, _x2, _y2, 1);
    } else if (string_pos("carpet", _s) > 0 || string_pos("pattern", _s) > 0) {
        style25_tile(_fw, 81, 81, 32, 16, _x1, _y1, _x2, _y2, 1);
    } else if (string_pos("tile", _s) > 0) {
        style25_tile(_fw, 209, 111, 62, 16, _x1, _y1, _x2, _y2, 1);
    } else {
        draw_box(_x1, _y1, _x2, _y2, make_color_rgb(90, 70, 60), 1);
    }
}

/// The front face of a wall, by style: [sprite, x, y, width] on its sheet (48 art pixels tall).
function style25_face(_style) {
    var _s = string_lower(_style);
    var _fw = TopDownHouse_FloorsAndWalls;
    if (string_pos("olive", _s) > 0 || string_pos("green", _s) > 0) return [_fw, 32, 32, 32];
    if (string_pos("panel", _s) > 0 || string_pos("orange", _s) > 0) return [_fw, 96, 32, 32];
    if (string_pos("stripe", _s) > 0) return [_fw, 160, 32, 32];
    if (string_pos("brick", _s) > 0 || string_pos("tile", _s) > 0) return [_fw, 224, 32, 32];
    return [global.s25_siding, 0, 0, 32];   // "siding": the outside of the house
}

/// Which stretches of one edge of this wall are not touching another o_wall25.
/// _side: 0 top, 1 bottom, 2 left, 3 right. Returns a list of [from, to].
function style25_wall_open(_side) {
    var _me = id;
    var _x1 = bbox_left;
    var _y1 = bbox_top;
    var _x2 = box_x2();
    var _y2 = box_y2();
    var _open = [[(_side < 2) ? _x1 : _y1, (_side < 2) ? _x2 : _y2]];
    with (o_wall25) {
        if (id != _me) {
            var _ox1 = bbox_left;
            var _oy1 = bbox_top;
            var _ox2 = box_x2();
            var _oy2 = box_y2();
            if (_side == 0 && _oy1 < _y1 && _oy2 >= _y1) _open = interval_cut(_open, _ox1, _ox2);
            if (_side == 1 && _oy2 > _y2 && _oy1 <= _y2) _open = interval_cut(_open, _ox1, _ox2);
            if (_side == 2 && _ox1 < _x1 && _ox2 >= _x1) _open = interval_cut(_open, _oy1, _oy2);
            if (_side == 3 && _ox2 > _x2 && _ox1 <= _x2) _open = interval_cut(_open, _oy1, _oy2);
        }
    }
    return _open;
}

/// Run by o_wall25 in its Draw event.
function style25_wall_draw() {
    if (!wall_ready) {
        wall_ready = true;
        wall_open = [style25_wall_open(0), style25_wall_open(1), style25_wall_open(2), style25_wall_open(3)];
        wall_face = style25_face(style);
    }
    var _x1 = bbox_left;
    var _y1 = bbox_top;
    var _x2 = box_x2();
    var _y2 = box_y2();
    var _h = S25_WALL_H * S25;
    var _e = S25;   // outline thickness: one art pixel

    // See-through while the player is behind it.
    var _target = style25_hides_player(_x1, _y1 - _h, _x2, _y2, _y2) ? 0.45 : 1;
    fade += (_target - fade) * 0.2;

    // Front face, on every stretch of the bottom edge that no other wall covers.
    var _face = wall_face;
    var _runs = wall_open[1];
    for (var _i = 0; _i < array_length(_runs); _i++) {
        var _s = _runs[_i][0];
        var _t = _runs[_i][1];
        // The face repeats left to right only, so its bottom row always sits on the floor line.
        var _cw = _face[3] * S25;
        for (var _c = floor(_s / _cw); _c * _cw < _t; _c++) {
            var _a = max(_s, _c * _cw);
            var _b = min(_t, (_c + 1) * _cw);
            if (_b > _a) {
                draw_sprite_part_ext(_face[0], 0, _face[1] + (_a - _c * _cw) / S25, _face[2], (_b - _a) / S25, S25_WALL_H,
                    _a, _y2 - _h, S25, S25, c_white, fade);
            }
        }
        draw_box(_s, _y2 - _h, _t, _y2 - _h + _e, S25_CAP_EDGE, fade);   // under the top
        draw_box(_s, _y2 - _e, _t, _y2, S25_CAP_EDGE, 0.6 * fade);         // on the floor
        draw_box(_s, _y2 - _h, _s + _e, _y2, S25_CAP_EDGE, fade);           // left end
        draw_box(_t - _e, _y2 - _h, _t, _y2, S25_CAP_EDGE, fade);           // right end
    }

    // Windows, spread evenly along the face.
    var _n = round(windows);
    for (var _i = 0; _i < _n; _i++) {
        var _wx = _x1 + (_x2 - _x1) * (_i + 0.5) / _n;
        _wx = round(_wx / S25) * S25;
        style25_part(TopDownHouse_DoorsAndWindows, 131, 51, 26, 29, _wx - 13 * S25, _y2 - _h + 8 * S25, false, fade);
    }

    // Top of the wall, with an outline where it does not join another wall.
    draw_box(_x1, _y1 - _h, _x2, _y2 - _h, S25_CAP, fade);
    var _top = wall_open[0];
    for (var _i = 0; _i < array_length(_top); _i++) draw_box(_top[_i][0], _y1 - _h, _top[_i][1], _y1 - _h + _e, S25_CAP_EDGE, fade);
    var _left = wall_open[2];
    for (var _i = 0; _i < array_length(_left); _i++) draw_box(_x1, _left[_i][0] - _h, _x1 + _e, _left[_i][1] - _h, S25_CAP_EDGE, fade);
    var _right = wall_open[3];
    for (var _i = 0; _i < array_length(_right); _i++) draw_box(_x2 - _e, _right[_i][0] - _h, _x2, _right[_i][1] - _h, S25_CAP_EDGE, fade);
}


// ============================================================== furniture

/// One entry of the furniture list.
/// _w, _h, _sx, _sy: where it is on its sheet (art pixels).
/// _foot: how deep the part standing on the floor is (art pixels). That part blocks the player.
function style25_entry(_spr, _sx, _sy, _w, _h, _foot) {
    return { spr: _spr, sx: _sx, sy: _sy, w: _w, h: _h, foot: _foot, flat: false, light: undefined, bed: false, hide: false };
}

/// Every piece of furniture o_prop25 and o_decor25 can show, by name.
/// Type the name in the instance's "kind" (spaces or underscores, any case).
function style25_catalog() {
    static _cat = undefined;
    if (is_undefined(_cat)) {
        var _f = TopDownHouse_FurnitureState1;
        var _m = -1;   // painted at runtime (global.s25_made, see style25_assets): the art sheets have no beds
        _cat = {
            // living room
            sofa:           style25_entry(_f,  24, 167, 49, 26, 12),
            sofa_pillows:   style25_entry(_f,  88, 161, 49, 32, 12),
            sofa_side:      style25_entry(_f,   0, 197, 22, 55, 40),
            armchair:       style25_entry(_f, 144, 160, 33, 32, 12),
            armchair_side:  style25_entry(_f, 176, 117, 23, 36, 20),
            coffee_table:   style25_entry(_f,  84,  44, 24, 19, 10),
            bookshelf:      style25_entry(_f,  33,  64, 37, 47, 10),
            bookshelf_dark: style25_entry(_f,  97,  66, 46, 42, 10),
            bookshelf_low:  style25_entry(_f,  49,  35, 30, 28, 10),
            clock:          style25_entry(_f,  70, 111, 21, 47,  8),
            fireplace:      style25_entry(_f, 147, 111, 24, 41, 12),
            floor_lamp:     style25_entry(_f,  97, 112, 15, 46,  4),
            plant:          style25_entry(_f,   3, 168, 10, 23,  6),
            coat_rack:      style25_entry(_f,  49, 116, 14, 44,  4),
            mirror:         style25_entry(_f, 116, 114, 24, 44,  6),
            // bedroom
            wardrobe:       style25_entry(_f, 144,  64, 16, 48, 10),
            dresser:        style25_entry(_f,   4, 117, 25, 35, 10),
            drawers:        style25_entry(_f,  32,   3, 13, 27,  8),
            cabinet:        style25_entry(_f,  32, 114, 16, 41, 10),
            nightstand:     style25_entry(_f,   6,   5, 20, 23, 10),
            tv_desk:        style25_entry(_f, 189, 262, 18, 25, 10),
            ironing_board:  style25_entry(_f,  51, 265, 25, 22,  6),
            bed_single:     style25_entry(_m,   0,   0, 36, 34, 24),   // headboard on the left
            bed_double:     style25_entry(_m,  36,   0, 36, 46, 36),
            // kitchen
            fridge:         style25_entry(_f,  35, 196, 26, 55, 12),
            stove:          style25_entry(_f,  65, 191, 30, 44, 16),
            counter:        style25_entry(_f,  96, 191, 80, 44, 16),
            table:          style25_entry(_f,   1,  32, 46, 30, 16),
            desk:           style25_entry(_f,   1,  64, 30, 46, 34),
            chair:          style25_entry(_f, 128,   4, 16, 27,  8),
            // bathroom
            bath:           style25_entry(_f,  82, 264, 42, 23, 14),
            toilet:         style25_entry(_f, 128, 256, 17, 32, 12),
            sink:           style25_entry(_f,  23, 258, 19, 29,  6),
            // walk-over (use with o_decor25)
            rug:            style25_entry(_f, 160,  30, 48, 34,  0),
            rug_long:       style25_entry(_f, 168,  64, 32, 48,  0),
            rug_oval:       style25_entry(_f, 133,  50, 22, 12,  0),
            table_lamp:     style25_entry(_f,   2, 261, 13, 23,  4),
        };
        _cat.rug.flat = true;
        _cat.rug_long.flat = true;
        _cat.rug_oval.flat = true;
        _cat.bed_single.bed = true;   // a sleeper lying on it is drawn on top (o_npc25 End Step)
        _cat.bed_double.bed = true;
        // Big enough to hide in (E Hide, see "hiding" in scr_stealth)
        _cat.wardrobe.hide = true;
        _cat.cabinet.hide = true;

        // Things that give light: [x offset, height above the floor (art px), radius (art px), colour, flicker]
        _cat.floor_lamp.light = [0, 40, 90, "warm", false];
        _cat.table_lamp.light = [0, 18, 60, "warm", false];
        _cat.fireplace.light  = [0, 10, 110, "fire", true];
        _cat.tv_desk.light    = [2, 18, 34, "tv", true];
    }
    return _cat;
}

/// Finds a piece of furniture by name. Unknown names show a table and print a warning.
function style25_look(_kind) {
    var _key = string_replace_all(string_lower(string_trim(_kind)), " ", "_");
    var _cat = style25_catalog();
    if (variable_struct_exists(_cat, _key)) return _cat[$ _key];
    show_debug_message("scr_style25: unknown furniture kind \"" + string(_kind) + "\", drawing a table instead");
    return _cat.table;
}

/// Run in the Create event of o_prop25 and o_decor25.
/// The rectangle placed in the room editor marks where the furniture stands: the art is
/// centred on it and stands on its bottom edge. The collision box becomes the art's foot.
function style25_prop_create() {
    look = style25_look(kind);
    fade = 1;

    var _ax = round(box_cx() / S25) * S25;
    var _ay = round(box_y2() / S25) * S25;

    art_x1 = _ax - floor(look.w / 2) * S25;
    art_y2 = _ay;
    art_x2 = art_x1 + look.w * S25;
    art_y1 = _ay - look.h * S25;

    // Collision box: the foot of the art (one art pixel in from each side).
    var _fw = max(1, look.w - 2) * S25;
    var _fh = max(1, look.foot) * S25;
    image_xscale = _fw / sprite_get_width(sprite_index);
    image_yscale = _fh / sprite_get_height(sprite_index);
    x += (art_x1 + S25) - bbox_left;
    y += (_ay - _fh) - bbox_top;

    depth = look.flat ? 55 : -_ay;   // rugs lie on the floor; everything else is sorted

    if (is_array(look.light)) {
        var _l = look.light;
        var _lx = (art_x1 + art_x2) / 2 + (flip ? -_l[0] : _l[0]) * S25;
        var _electric = (_l[3] != "fire");   // a fireplace keeps burning when the power is cut
        instance_create_depth(_lx, _ay - _l[1] * S25, 0, o_light25,
            { radius: _l[2], colour: _l[3], flicker: _l[4], intensity: 1, mains: _electric });
    }
}

/// Run in the Draw event of o_prop25 and o_decor25.
function style25_prop_draw() {
    if (!look.flat) {
        // Soft shadow on the floor around the foot.
        var _cx = (art_x1 + art_x2) / 2;
        var _w = (art_x2 - art_x1) * 1.15;
        var _d = max(6, look.foot) * S25 * 1.4;
        draw_sprite_ext(spr_shadow, 0, _cx, art_y2 - _d * 0.35, _w / 64, _d / 64, 0, c_white, 0.35);

        // Tall furniture turns see-through while the player is behind it.
        var _target = (look.h - look.foot > 20 && style25_hides_player(art_x1, art_y1, art_x2, art_y2, art_y2)) ? 0.5 : 1;
        fade += (_target - fade) * 0.2;
    }
    var _spr = look.spr;
    if (_spr == -1) _spr = global.s25_made;   // beds: painted at runtime by style25_assets
    style25_part(_spr, look.sx, look.sy, look.w, look.h, art_x1, art_y1, flip, fade);
}


// ============================================================== the player and lights

/// Run by o_player (from its own Create, or from o_world25's) to fit the 2.5D scale:
/// the collision box becomes the feet, and the burglar walks a bit slower.
function style25_player_setup() {
    if (variable_instance_exists(id, "s25_setup")) return;
    s25_setup = true;
    var _cx = box_cx();
    var _by = box_y2();
    image_xscale = 22 / sprite_get_width(sprite_index);
    image_yscale = 12 / sprite_get_height(sprite_index);
    x += (_cx - 11) - bbox_left;
    y += (_by - 12) - bbox_top;
    move_speed = 3;
    pickup_range = 52;
    facing = 270;
    draw_angle = 270;
}

/// Run by o_player right after it moves (2.5D rooms): the room's edges are walls, so the
/// burglar's feet never leave the room (the camera stops at the edges, so outside the room
/// you would be off screen, e.g. in the night around the penthouse tower).
function style25_keep_in_room() {
    if (bbox_left < 0) x -= bbox_left;
    if (bbox_top < 0) y -= bbox_top;
    if (box_x2() > room_width) x -= box_x2() - room_width;
    if (box_y2() > room_height) y -= box_y2() - room_height;
}

/// Run by o_player in its Draw event in a 2.5D room.
function style25_draw_player() {
    var _cx = round(box_cx() / S25) * S25;
    var _by = round(box_y2() / S25) * S25;

    // Which way: side view for left/right, otherwise towards or away from the camera.
    var _dx = lengthdir_x(1, facing);
    var _dy = lengthdir_y(1, facing);
    var _first = 0;      // facing the camera
    var _flip = 1;
    if (abs(_dx) > abs(_dy) + 0.01) {
        _first = 6;
        if (_dx < 0) _flip = -1;
    } else if (_dy < 0) {
        _first = 3;      // walking up the screen
    }
    var _moving = (x != xprevious || y != yprevious);
    var _frame = _first + (_moving ? 1 + ((walk_t div 8) mod 2) : 0);

    draw_sprite_ext(spr_shadow, 0, _cx, _by - 2, 24 / 64, 9 / 64, 0, c_white, 0.45);
    draw_sprite_ext(global.s25_burglar, _frame, _cx, _by, _flip * S25, S25, 0, c_white, 1);
}

/// Run by o_player (stealth_footsteps) on every footstep while walking (not sneaking):
/// a little puff of dust at the burglar's feet. Uses: dust.
function style25_dust_add() {
    array_push(dust, { x: box_cx() + random_range(-3, 3), y: box_y2() - 2, t: 0 });
}

/// Run by o_player at the start of its Step event (2.5D rooms): the puffs age and the old
/// ones are dropped. Uses: dust.
function style25_dust_step() {
    var _keep = [];
    for (var _i = 0; _i < array_length(dust); _i++) {
        var _puff = dust[_i];
        _puff.t += 1;
        if (_puff.t < 18) array_push(_keep, _puff);
    }
    dust = _keep;
}

/// Run by o_player in its Draw event (2.5D rooms), before the burglar: each puff is three
/// small pale squares that drift apart, rise a little and fade. Uses: dust.
function style25_dust_draw() {
    var _col = make_color_rgb(206, 200, 188);
    for (var _i = 0; _i < array_length(dust); _i++) {
        var _puff = dust[_i];
        var _k = _puff.t / 18;           // 0 -> 1 over its life
        var _a = 0.45 * (1 - _k);
        var _spread = round(1 + 3 * _k) * S25;   // whole art pixels, so the puff stays crisp
        var _rise = round(1.5 * _k) * S25;
        var _px = round(_puff.x / S25) * S25;
        var _py = round(_puff.y / S25) * S25;
        draw_box(_px - _spread - S25, _py - _rise - S25, _px - _spread, _py - _rise, _col, _a);
        draw_box(_px + _spread, _py - _rise - S25, _px + _spread + S25, _py - _rise, _col, _a);
        draw_box(_px - S25, _py - 2 * _rise - S25, _px, _py - 2 * _rise, _col, _a * 0.8);
    }
}

/// Light colours by name.
function style25_light_colour(_name) {
    switch (string_lower(_name)) {
        case "fire":  return make_color_rgb(255, 140, 60);
        case "cool":  return make_color_rgb(140, 170, 255);
        case "tv":    return make_color_rgb(120, 160, 255);
        case "white": return make_color_rgb(255, 245, 230);
    }
    return make_color_rgb(255, 190, 120);   // "warm"
}

/// How bright the floor is at (_x, _y), from 0 (pitch black) to 1 (fully lit).
/// Uses the same numbers as the drawn lighting: the room's darkness, plus every o_light25
/// with the same soft falloff as its pool of light. Daylight rooms are always 1.
function style25_light_at(_x, _y) {
    var _light = 1;
    with (o_world25) {
        if (night) _light = 1 - clamp(darkness, 0, 1);
    }
    if (_light >= 1) return 1;
    with (o_light25) {
        var _reach = radius * S25;   // where the light sprite fades to black
        var _dist = point_distance(x, y, _x, _y);
        if (_dist < _reach) {
            var _bright = (colour_get_red(col) + colour_get_green(col) + colour_get_blue(col)) / 765;
            _light += sqr(1 - _dist / _reach) * power_now * _bright;
        }
    }
    return clamp(_light, 0, 1);
}
