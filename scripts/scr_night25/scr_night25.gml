/// scr_night25 - the v0.5 night look (see ART_DIRECTION.md, sections 1-3 and TODO list A).
///
/// What is in here (scr_style25 calls it; o_world25 runs the passes):
///   - Two light-map ambients: a dark warm brown inside the house, a cold near-black outside.
///   - The TopDownHouse art sheets "graded" once at load (darker, less saturated, near-black
///     outlines, night glass in the windows): style25_sheet() gives the graded copy.
///   - The light map: ambients, pools of light on the floor, window light on the snow,
///     moonlight under inner windows and the street lamps' light wedges.
///   - The "emissive" pass after the light map: things that give light are drawn again at
///     full brightness (bulb halos, lit windows, lamp shades, flames, the TV, fairy lights).
///   - Painted decor (global.s25_decor): sconces, shelves, string lights, fences, pines,
///     street lamps, a barrel fire, a mailbox, a Christmas tree, tyres, candles, a toolbox.
///   - Snowfall that only shows outside (masked off the rooms).
///
/// Colour names in the comments (INK, LAMP, FIRE ...) are the master palette of ART_DIRECTION.md 3.0.


// ============================================================== ambients and helpers

/// How bright the night is compared to darkness 0.75: 1 at 0.75, 0 at darkness 1 (pitch black).
function style25_ambient_k(_darkness) {
    return (1 - clamp(_darkness, 0, 1)) / 0.25;
}

/// Run by o_world25 (in Create, and by fusebox_cut once the house gets darker):
/// the light map's colour inside the house (amb_in) and outside (amb_out).
/// Uses: night, darkness. Daylight rooms do not use the light map: both are white.
function style25_ambients() {
    if (!night) {
        amb_in = c_white;
        amb_out = c_white;
        return;
    }
    var _k = style25_ambient_k(darkness);
    amb_in = make_color_rgb(min(255, 80 * _k), min(255, 66 * _k), min(255, 84 * _k));    // AMB_IN at 0.75
    amb_out = make_color_rgb(min(255, 46 * _k), min(255, 42 * _k), min(255, 58 * _k));   // AMB_OUT at 0.75
}

/// Is a wall style the outside of the house (wooden siding)? Same rule as style25_face:
/// every style that is not an inner wall paper is siding.
function style25_is_siding(_style) {
    var _s = string_lower(_style);
    if (string_pos("olive", _s) > 0 || string_pos("green", _s) > 0) return false;
    if (string_pos("panel", _s) > 0 || string_pos("orange", _s) > 0) return false;
    if (string_pos("stripe", _s) > 0) return false;
    if (string_pos("brick", _s) > 0 || string_pos("tile", _s) > 0) return false;
    return true;
}

/// Is the point (room px) inside the house, on a floor that is not snow?
function style25_is_indoors(_x, _y) {
    var _inside = false;
    with (o_floor25) {
        if (!outdoor && _x >= bbox_left && _x < box_x2() && _y >= bbox_top && _y < box_y2()) _inside = true;
    }
    return _inside;
}

/// Is the power on? (No fuse box in the room has been cut.)
function style25_power_on() {
    var _on = true;
    with (o_fusebox25) {
        if (cut) _on = false;
    }
    return _on;
}

/// The soft falloff of every pool of light (the light sprite and style25_light_at):
/// _t is the distance divided by the radius (0 in the middle, 1 at the edge).
/// A bright core (about a third of the radius) and a long soft tail.
function style25_falloff(_t) {
    return 0.6 * sqr(max(0, 1 - _t)) + 0.4 * sqr(max(0, 1 - _t / 0.35));
}

/// How much a light colour brightens things, from 0 to 1 (its luminance).
function style25_colour_lum(_col) {
    return (0.299 * colour_get_red(_col) + 0.587 * colour_get_green(_col) + 0.114 * colour_get_blue(_col)) / 255;
}

/// Run by o_wall25: the x of the middle of each window in its front face (room px),
/// spread evenly along the wall. Uses: windows.
function style25_window_xs() {
    var _xs = [];
    var _n = round(windows);
    var _x1 = bbox_left;
    var _x2 = box_x2();
    for (var _i = 0; _i < _n; _i++) {
        array_push(_xs, round((_x1 + (_x2 - _x1) * (_i + 0.5) / _n) / S25) * S25);
    }
    return _xs;
}

/// Is the burglar or a person drawn in front of this rectangle (room px)?
/// Glowing things are drawn after the lighting, on top of everything, so they are left
/// out while someone stands in front of them. _depth: the depth of the glowing thing.
function style25_someone_in_front(_x1, _y1, _x2, _y2, _depth) {
    var _hit = false;
    with (o_player) {
        if (depth < _depth && box_cx() + 16 > _x1 && box_cx() - 16 < _x2 && box_y2() > _y1 && box_y2() - 46 < _y2) _hit = true;
    }
    with (o_npc25) {
        if (depth < _depth && box_cx() + 24 > _x1 && box_cx() - 24 < _x2 && box_y2() > _y1 && box_y2() - 46 < _y2) _hit = true;
    }
    return _hit;
}

/// Like style25_part, with a colour: draws part of a sheet at 2x, tinted (and mirrored with _flip).
function style25_part_col(_spr, _sx, _sy, _w, _h, _x, _y, _flip, _col, _alpha) {
    if (_flip) {
        draw_sprite_part_ext(_spr, 0, _sx, _sy, _w, _h, _x + _w * S25, _y, -S25, S25, _col, _alpha);
    } else {
        draw_sprite_part_ext(_spr, 0, _sx, _sy, _w, _h, _x, _y, S25, S25, _col, _alpha);
    }
}


// ============================================================== graded art sheets

/// Run once by style25_assets (while drawing): makes the night copies of the art sheets in
/// global.s25_sheet ("furniture1", "floors", "doors", "small"). FurnitureState2 is not used
/// by any 2.5D kind, so it is not graded (style25_sheet gives it back as it is).
function style25_grade_sheets() {
    global.s25_sheet = {};

    // Surfaces are read into a buffer 4 bytes per pixel; check once whether red comes first.
    var _test = surface_create(2, 2);
    surface_set_target(_test);
    draw_clear_alpha(c_red, 1);
    surface_reset_target();
    var _test_buf = buffer_create(16, buffer_fixed, 1);
    buffer_get_surface(_test_buf, _test, 0);
    var _red_first = (buffer_peek(_test_buf, 0, buffer_u8) == 255);
    buffer_delete(_test_buf);
    surface_free(_test);
    show_debug_message("scr_night25: surface buffers are " + (_red_first ? "RGBA" : "BGRA"));

    global.s25_sheet[$ "furniture1"] = style25_grade_sheet(TopDownHouse_FurnitureState1, _red_first);
    global.s25_sheet[$ "floors"] = style25_grade_sheet(TopDownHouse_FloorsAndWalls, _red_first);
    global.s25_sheet[$ "doors"] = style25_grade_sheet(TopDownHouse_DoorsAndWindows, _red_first);
    global.s25_sheet[$ "small"] = style25_grade_sheet(TopDownHouse_SmallItems, _red_first);
}

/// The graded copy of an art sheet (made by style25_grade_sheets), or the sheet itself when
/// there is none (yet). Painted sprites (the snow, the siding ...) are given back unchanged.
function style25_sheet(_spr) {
    if (!variable_global_exists("s25_sheet")) return _spr;
    var _key = "";
    if (_spr == TopDownHouse_FurnitureState1) _key = "furniture1";
    if (_spr == TopDownHouse_FloorsAndWalls) _key = "floors";
    if (_spr == TopDownHouse_DoorsAndWindows) _key = "doors";
    if (_spr == TopDownHouse_SmallItems) _key = "small";
    if (_key != "" && variable_struct_exists(global.s25_sheet, _key)) return global.s25_sheet[$ _key];
    return _spr;
}

/// Makes a graded copy of one sheet: copies it onto a surface, changes every pixel's colour
/// (style25_grade_colour, remembered per colour: the sheets have few colours) and makes a
/// sprite from it. _red_first: the byte order of the surface buffer (see style25_grade_sheets).
function style25_grade_sheet(_spr, _red_first) {
    var _w = sprite_get_width(_spr);
    var _h = sprite_get_height(_spr);
    var _surf = surface_create(_w, _h);
    surface_set_target(_surf);
    draw_clear_alpha(c_black, 0);
    gpu_set_blendenable(false);   // copy the pixels exactly, alpha included
    draw_sprite(_spr, 0, sprite_get_xoffset(_spr), sprite_get_yoffset(_spr));
    gpu_set_blendenable(true);
    surface_reset_target();

    var _size = _w * _h * 4;
    var _buf = buffer_create(_size, buffer_fixed, 1);
    buffer_get_surface(_buf, _surf, 0);
    var _done = ds_map_create();   // pixel value -> graded pixel value
    for (var _i = 0; _i < _size; _i += 4) {
        var _alpha = buffer_peek(_buf, _i + 3, buffer_u8);
        if (_alpha == 0) continue;
        var _pixel = buffer_peek(_buf, _i, buffer_u32);
        var _new = _done[? _pixel];
        if (is_undefined(_new)) {
            var _byte0 = _pixel & 255;
            var _byte1 = (_pixel >> 8) & 255;
            var _byte2 = (_pixel >> 16) & 255;
            var _rgb = _red_first ? style25_grade_colour(_byte0, _byte1, _byte2) : style25_grade_colour(_byte2, _byte1, _byte0);
            if (_red_first) {
                _new = _rgb[0] | (_rgb[1] << 8) | (_rgb[2] << 16) | (_alpha << 24);
            } else {
                _new = _rgb[2] | (_rgb[1] << 8) | (_rgb[0] << 16) | (_alpha << 24);
            }
            ds_map_set(_done, _pixel, _new);
        }
        buffer_poke(_buf, _i, buffer_u32, _new);
    }
    ds_map_destroy(_done);
    buffer_set_surface(_buf, _surf, 0);
    buffer_delete(_buf);

    var _graded = sprite_create_from_surface(_surf, 0, 0, _w, _h, false, false, 0, 0);
    surface_free(_surf);
    return _graded;
}

/// The night colour of one sheet colour (ART_DIRECTION.md G3), as [r, g, b]:
///   - the sheets' brown outlines become INK (28,18,21),
///   - the lavender window glass becomes night glass (58,66,96), keeping its highlight stripe,
///   - everything else loses 45 % of its colour and gets 12 % darker (v0.5 tuning: the doc's first
///     guess, 30 % / 8 %, left the floors and sofas too orange next to the reference).
function style25_grade_colour(_r, _g, _b) {
    var _key = (_r << 16) | (_g << 8) | _b;
    switch (_key) {
        case 0x3e0e0e:
        case 0x4e2d17:
        case 0x633919:
        case 0x4b2a10:
        case 0x3e181b:
        case 0x4f1c16:
        case 0x47190f:
        case 0x564602:
            return [28, 18, 21];
    }
    var _lum = 0.299 * _r + 0.587 * _g + 0.114 * _b;
    if (_b > _r + 10 && _b > _g + 10 && _lum > 110) {
        var _shine = (_lum - 150) * 0.35;
        return [clamp(round(58 + _shine), 0, 255), clamp(round(66 + _shine), 0, 255), clamp(round(96 + _shine), 0, 255)];
    }
    var _r2 = (_r + (_lum - _r) * 0.45) * 0.88;
    var _g2 = (_g + (_lum - _g) * 0.45) * 0.88;
    var _b2 = (_b + (_lum - _b) * 0.45) * 0.88;
    return [clamp(round(_r2), 0, 255), clamp(round(_g2), 0, 255), clamp(round(_b2), 0, 255)];
}


// ============================================================== painted art (decor, flames, lit window)

/// The colours of the letters in style25_decor_rows and style25_flame_rows (pre-light).
function style25_decor_colour(_c) {
    switch (_c) {
        case "o": return make_color_rgb(28, 18, 21);     // INK outline
        case "b": return make_color_rgb(150, 110, 60);   // brass
        case "L": return make_color_rgb(240, 200, 140);  // lamp shade, lit (glows)
        case "W": return make_color_rgb(110, 70, 46);    // shelf wood
        case "r": return make_color_rgb(150, 52, 46);    // red book
        case "g": return make_color_rgb(70, 100, 70);    // green book / bottle
        case "u": return make_color_rgb(60, 80, 130);    // blue book
        case "y": return make_color_rgb(190, 160, 80);   // yellow book
        case "x": return make_color_rgb(230, 220, 200);  // candle wax, paper
        case "F": return make_color_rgb(255, 196, 84);   // FIRE_CORE (glows)
        case "f": return make_color_rgb(255, 150, 64);   // FIRE (glows)
        case "p": return make_color_rgb(52, 40, 44);     // fence planks
        case "P": return make_color_rgb(86, 64, 66);     // fence top edge
        case "d": return make_color_rgb(38, 28, 32);     // fence rail shadow
        case "n": return make_color_rgb(196, 200, 214);  // SNOW
        case "t": return make_color_rgb(24, 48, 37);     // PINE
        case "T": return make_color_rgb(16, 32, 25);     // PINE_LO
        case "N": return make_color_rgb(138, 131, 150);  // PINE_SNOW
        case "k": return make_color_rgb(42, 28, 22);     // tree trunk, posts
        case "s": return make_color_rgb(34, 28, 32);     // street lamp post
        case "h": return make_color_rgb(54, 46, 50);     // street lamp head and base
        case "B": return make_color_rgb(255, 225, 167);  // street lamp bulb (glows)
        case "m": return make_color_rgb(60, 52, 56);     // barrel
        case "M": return make_color_rgb(44, 38, 42);     // barrel, dark
        case "e": return make_color_rgb(50, 36, 38);     // mailbox
        case "R": return make_color_rgb(235, 64, 52);    // RED: mailbox flag, toolbox
        case "D": return make_color_rgb(160, 40, 36);    // toolbox, dark red
        case "G": return make_color_rgb(255, 214, 74);   // GOLD star (glows)
        case "q": return make_color_rgb(170, 50, 50);    // present, red
        case "Q": return make_color_rgb(60, 80, 150);    // present, blue
        case "v": return make_color_rgb(60, 120, 70);    // present, green
        case "c": return make_color_rgb(230, 220, 190);  // ribbon
        case "z": return make_color_rgb(26, 22, 26);     // tyre
        case "Z": return make_color_rgb(60, 56, 62);     // tyre hub
        case "4": return make_color_rgb(255, 242, 202);  // FAIRY bulbs (glow), in this order
        case "5": return make_color_rgb(225, 255, 214);
        case "6": return make_color_rgb(255, 201, 162);
        case "7": return make_color_rgb(212, 248, 222);
        case "8": return make_color_rgb(255, 120, 110);
    }
    return c_fuchsia;
}

/// Is this letter a light source (drawn again after the lighting, with a small halo)?
function style25_decor_glows(_c) {
    return string_pos(_c, "LFfBG45678") > 0;
}

/// The pixel rows of each painted decor kind (catalog entries with sprite -2, painted into
/// global.s25_decor at the entry's sx, sy by style25_paint_decor). One letter per art pixel,
/// "." is see-through; colours in style25_decor_colour.
function style25_decor_rows(_kind) {
    switch (_kind) {
        case "wall_sconce":
            return [
                "..oo..",
                ".oLLo.",
                "oLLLLo",
                "oLLLLo",
                ".oooo.",
                "..bb..",
                ".obbo.",
                "..oo..",
            ];
        case "wall_shelf":
            return [
                "..oooooo..........oooo..",
                "..rrgguu....oo....yyrr..",
                "..rrgguu...ogg....yyrr.o",
                "..rrgguu..oggo....yyrrxo",
                "oWWWWWWWWWWWWWWWWWWWWWWo",
                "oooooooooooooooooooooooo",
            ];
        case "string_lights":
        case "string_lights_wall":
            return [
                "oooooooooooooooooooooooooooooooo",
                "..o.....o.....o.....o.....o.....",
                "..4.....5.....6.....7.....8.....",
            ];
        case "candle":
            return [
                ".F.",
                ".f.",
                "oxo",
                "oxo",
                "oxo",
                "ooo",
            ];
        case "toolbox":
            return [
                "....oooooo....",
                "....o....o....",
                "oooooooooooooo",
                "oRRRRRRRRRRRRo",
                "oRRRRobboRRRRo",
                "oooooooooooooo",
                "oDDDDDDDDDDDDo",
                "oDDDDDDDDDDDDo",
                "oooooooooooooo",
            ];
        case "tyre":
            return [
                "..oooooooo..",
                ".ozzzzzzzzo.",
                "ozzzoooozzzo",
                "ozzoZZZZozzo",
                "ozzzoooozzzo",
                ".ozzzzzzzzo.",
                "..oooooooo..",
            ];
        case "mailbox":
            return [
                "..nnnn..",
                ".oeeeeo.",
                "oeeeeeeo",
                "oeeeeeeR",
                "oeeeeeRR",
                "oeoooeeo",
                "oeeeeeeo",
                ".oooooo.",
                "...oko..",
                "...oko..",
                "...oko..",
                "...oko..",
                "...oko..",
                "...oko..",
                "..okkko.",
                "..ooooo.",
            ];
        case "barrel_fire":
            return [
                "............",
                "............",
                "............",
                "............",
                "............",
                "............",
                ".oooooooooo.",
                "offFFFFFFffo",
                "ommmmmmmmmmo",
                "oMmmmmmmmmMo",
                "oooooooooooo",
                "oMmmmmmmmmMo",
                "oMmmmmmmmmMo",
                "oooooooooooo",
                "oMmmmmmmmmMo",
                ".oooooooooo.",
            ];
        case "street_lamp":
            return [
                "...oooo...",
                "..ohhhho..",
                ".ohhhhhho.",
                "..oBBBBo..",
                "..oBBBBo..",
                "..ohhhho..",
                "...oooo...",
                "....oo....",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "...osso...",
                "..ohhhho..",
                ".ohhhhhho.",
                ".ohhhhhho.",
                ".oooooooo.",
            ];
        case "pine":
            return [
                "..........oo..........",
                ".........otto.........",
                ".........otto.........",
                "........oNttto........",
                ".......oNTTTTTo.......",
                "........oNttto........",
                ".......otttttto.......",
                "......otttttttto......",
                "......otttttttto......",
                ".....oNttttttttto.....",
                "....oNTTTTTTTTTTTo....",
                "......oNttttttto......",
                ".....otttttttttto.....",
                "....otttttttttttto....",
                "....otttttttttttto....",
                "...otttttttttttttto...",
                "..oNttttttttttttttto..",
                ".oNTTTTTTTTTTTTTTTTTo.",
                "....oNttttttttttto....",
                "...otttttttttttttto...",
                "..otttttttttttttttto..",
                "..otttttttttttttttto..",
                ".otttttttttttttttttto.",
                ".oNttttttttttttttttto.",
                "oNTTTTTTTTTTTTTTTTTTTo",
                ".........okko.........",
                ".........okko.........",
                ".........okko.........",
                ".........okko.........",
                ".........okko.........",
                ".........okko.........",
                "........oooooo........",
            ];
        case "xmas_tree":
            return [
                ".............G............",
                "............GGG...........",
                ".............G............",
                "............oo............",
                "...........otto...........",
                "..........oNttto..........",
                "..........oNTTTo..........",
                "..........oNt4to..........",
                ".........otttttto.........",
                "........otttttttto........",
                ".......oNt5tttt6tto.......",
                ".......oNTTTTTTTTTo.......",
                "........oNttttttto........",
                ".......ot7tttt8ttto.......",
                "......otttttttttttto......",
                ".....otttttttttttttto.....",
                "....oNt4tttt5tttt6ttto....",
                "....oNTTTTTTTTTTTTTTTo....",
                "......oNttttttttttto......",
                ".....ot7tttt8tttt4tto.....",
                "....otttttttttttttttto....",
                "...otttttttttttttttttto...",
                "..ot5tttt6tttt7tttt8ttto..",
                ".oNttttttttttttttttttttto.",
                "oNTTTTTTTTTTTTTTTTTTTTTTTo",
                "...........okko...........",
                "...oooooo..okko..oooooo...",
                "...oqqcqo..okko..oQQcQo...",
                "...occcco..okko..occcco...",
                "...oqqcqooooooo..oQQcQo...",
                "...ooooooovvcvo..oooooo...",
                ".........occcco...........",
                ".........ovvcvo...........",
                ".........oooooo...........",
            ];
        case "fence":
            return [
                "nnnnnnn.nnnnnnnnnn.nnnnnnnnnn.nn",
                "PPPoPPPoPPPoPPPoPPPoPPPoPPPoPPPo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "dddodddodddodddodddodddodddodddo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "dddodddodddodddodddodddodddodddo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "pppopppopppopppopppopppopppopppo",
                "oooooooooooooooooooooooooooooooo",
            ];
        case "fence_side":
            return [
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "onPPpo",
                "onPPpo",
                "onPPpo",
                "oooooo",
                "oPPPPo",
                "oppppo",
                "oppppo",
                "oddddo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oddddo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oppppo",
                "oooooo",
            ];
    }
    return ["o"];
}

/// The three frames of a flame, 10 x 6 art px (fireplace and barrel fire; see style25_prop_emit).
function style25_flame_rows(_frame) {
    switch (_frame) {
        case 0:
            return [
                "....F.....",
                "...fFf..f.",
                "..fFFf.fF.",
                ".fFFFFffFf",
                "fFFFFFFFFf",
                ".ffffffff.",
            ];
        case 1:
            return [
                ".....F....",
                ".f..fFf...",
                ".Ff.fFFf..",
                "fFffFFFFf.",
                "fFFFFFFFFf",
                ".ffffffff.",
            ];
        case 2:
            return [
                "...F......",
                "..fFf..F..",
                ".fFFf.fFf.",
                ".fFFFfFFf.",
                "fFFFFFFFFf",
                ".ffffffff.",
            ];
    }
    return ["F"];
}

/// Paints rows of decor letters at (_ox, _oy) on the current surface.
/// _mode: 0 = every pixel, 1 = only the glowing pixels, 2 = a 3 x 3 halo around each glowing
/// pixel (alpha 0.35, drawn additively later).
function style25_paint_decor_rows(_rows, _ox, _oy, _mode) {
    for (var _y = 0; _y < array_length(_rows); _y++) {
        var _row = _rows[_y];
        for (var _x = 0; _x < string_length(_row); _x++) {
            var _c = string_char_at(_row, _x + 1);
            if (_c == ".") continue;
            var _glows = style25_decor_glows(_c);
            var _px = _ox + _x;
            var _py = _oy + _y;
            if (_mode == 0 || (_mode == 1 && _glows)) {
                draw_box(_px, _py, _px + 1, _py + 1, style25_decor_colour(_c), 1);
            } else if (_mode == 2 && _glows) {
                draw_box(_px - 1, _py - 1, _px + 2, _py + 2, style25_decor_colour(_c), 0.35);
            }
        }
    }
}

/// Run once by style25_assets (while drawing): paints the decor kinds of the catalog whose
/// sprite is -2 into three sheets of the same layout:
///   global.s25_decor       the art (pre-light, darkened by the night like everything else),
///   global.s25_decor_emit  only the glowing pixels (drawn again after the lighting),
///   global.s25_decor_glow  a soft 3 x 3 halo around each glowing pixel (drawn additively).
/// Also the flame (global.s25_flame, 3 frames) and the lit window (global.s25_window_lit).
function style25_paint_decor() {
    var _cat = style25_catalog();
    var _names = variable_struct_get_names(_cat);
    var _w = 1;
    var _h = 1;
    for (var _i = 0; _i < array_length(_names); _i++) {
        var _e = _cat[$ _names[_i]];
        if (_e.spr == -2) {
            _w = max(_w, _e.sx + _e.w + 1);
            _h = max(_h, _e.sy + _e.h + 1);
        }
    }
    var _surf = surface_create(_w, _h);
    for (var _mode = 0; _mode < 3; _mode++) {
        surface_set_target(_surf);
        draw_clear_alpha(c_black, 0);
        if (_mode == 2) gpu_set_blendenable(false);   // overlapping halos keep alpha 0.35
        for (var _i = 0; _i < array_length(_names); _i++) {
            var _e = _cat[$ _names[_i]];
            if (_e.spr == -2) style25_paint_decor_rows(style25_decor_rows(_names[_i]), _e.sx, _e.sy, _mode);
        }
        gpu_set_blendenable(true);
        surface_reset_target();
        var _spr = sprite_create_from_surface(_surf, 0, 0, _w, _h, false, false, 0, 0);
        if (_mode == 0) global.s25_decor = _spr;
        if (_mode == 1) global.s25_decor_emit = _spr;
        if (_mode == 2) global.s25_decor_glow = _spr;
    }
    surface_free(_surf);

    // The flame: 3 frames of 10 x 6, origin top-left.
    _surf = surface_create(10, 6);
    global.s25_flame = -1;
    for (var _f = 0; _f < 3; _f++) {
        surface_set_target(_surf);
        draw_clear_alpha(c_black, 0);
        style25_paint_decor_rows(style25_flame_rows(_f), 0, 0, 0);
        surface_reset_target();
        if (global.s25_flame == -1) {
            global.s25_flame = sprite_create_from_surface(_surf, 0, 0, 10, 6, false, false, 0, 0);
        } else {
            sprite_add_from_surface(global.s25_flame, _surf, 0, 0, 10, 6, false, false);
        }
    }
    surface_free(_surf);

    // The lit window of the outside walls: 26 x 29 art px, the shape of the sheet's window
    // (TopDownHouse_DoorsAndWindows at 131, 51): INK outline, wooden frame and mullions, four
    // warm panes (GLASS_LIT) with a highlight in their top-left corner (GLASS_LIT_HI).
    _surf = surface_create(26, 29);
    surface_set_target(_surf);
    draw_clear_alpha(c_black, 0);
    var _ink = make_color_rgb(28, 18, 21);
    var _frame = make_color_rgb(92, 58, 40);
    var _mullion = make_color_rgb(60, 38, 28);
    var _pane = make_color_rgb(255, 196, 120);
    var _pane_hi = make_color_rgb(255, 226, 170);
    draw_box(0, 0, 26, 29, _ink, 1);
    draw_box(1, 1, 25, 28, _frame, 1);
    draw_box(3, 3, 23, 25, _mullion, 1);
    var _panes = [[3, 3, 12, 13], [14, 3, 23, 13], [3, 16, 12, 25], [14, 16, 23, 25]];
    for (var _p = 0; _p < 4; _p++) {
        var _q = _panes[_p];
        draw_box(_q[0], _q[1], _q[2], _q[3], _pane, 1);
        draw_box(_q[0], _q[1], _q[2], _q[1] + 1, _pane_hi, 1);
        draw_box(_q[0], _q[1], _q[0] + 1, _q[3], _pane_hi, 1);
    }
    draw_box(0, 25, 26, 26, _ink, 1);   // the sill
    draw_box(0, 28, 26, 29, _ink, 1);
    surface_reset_target();
    global.s25_window_lit = sprite_create_from_surface(_surf, 0, 0, 26, 29, false, false, 0, 0);
    surface_free(_surf);
}


// ============================================================== the night passes (o_world25 Draw)

/// Run by o_world25 in its Draw event (night only) while the light surface is the target:
/// paints the light map, in view coordinates. _vx, _vy: the view's top-left corner (room px).
///   1. amb_out everywhere, amb_in over every indoor floor, inner wall and inner door
///      (from the top of the wall down to its foot), amb_out over the outside walls;
///   2. every o_light25 adds its pool of light (style25_falloff, made into global.s25_light);
///   3. lit outside windows throw warm light on the snow below them, inner windows a little
///      moonlight on the floor, street lamps a wedge of light, laser beams a red line.
/// Uses (o_world25): amb_in, amb_out.
function style25_light_map(_vx, _vy) {
    var _in = amb_in;
    var _out = amb_out;
    var _h = S25_WALL_H * S25;
    gpu_set_blendmode(bm_normal);
    draw_clear(_out);
    with (o_floor25) {
        if (!outdoor) draw_box(bbox_left - _vx, bbox_top - _vy, box_x2() - _vx, box_y2() - _vy, _in, 1);
    }
    with (o_wall25) {
        draw_box(bbox_left - _vx, bbox_top - _h - _vy, box_x2() - _vx, box_y2() - _vy, outdoor ? _out : _in, 1);
    }
    with (o_door25) {
        if (!vertical) {
            draw_box(door_x1 - _vx, door_y1 - _h - _vy, door_x2 - _vx, door_y2 - _vy, style25_is_siding(style) ? _out : _in, 1);
        }
    }

    gpu_set_blendmode(bm_add);
    with (o_light25) {
        var _size = radius * S25 * 2 / 128;   // the light sprite is 128 pixels across
        draw_sprite_ext(global.s25_light, 0, x - _vx, y - _vy, _size, _size, 0, col, power_now);
    }
    var _power = style25_power_on();
    with (o_wall25) {
        if (windows > 0) style25_window_light(_vx, _vy, _power);
    }
    with (o_prop25) style25_prop_wedge(_vx, _vy);
    with (o_decor25) style25_prop_wedge(_vx, _vy);
    with (o_laser25) style25_laser_light(_vx, _vy);
    gpu_set_blendmode(bm_normal);
}

/// Run by o_laser25 (from style25_light_map, additive blending): while the beam is on, the
/// floor under it glows red - a line 16 room px wide, (255,40,40) at alpha 0.25
/// (ART_DIRECTION.md 3.6). Mirrored in style25_light_at. Uses: beam_on, beam_x1 .. beam_y2.
function style25_laser_light(_vx, _vy) {
    if (!beam_on) return;
    draw_set_colour(make_color_rgb(255, 40, 40));
    draw_set_alpha(0.25);
    draw_line_width(beam_x1 - _vx, beam_y1 - _vy, beam_x2 - _vx, beam_y2 - _vy, 16);
    draw_set_alpha(1);
    draw_set_colour(c_white);
}

/// Run by o_wall25 (from style25_light_map, additive blending): the light its windows throw.
/// Outside walls while the power is on: a warm patch on the snow under each window (44 x 20 art px).
/// Inner walls: a faint cold moonlight on the floor at the foot of the wall (radius 36 art px).
function style25_window_light(_vx, _vy, _power) {
    var _xs = style25_window_xs();
    var _foot = box_y2();
    for (var _i = 0; _i < array_length(_xs); _i++) {
        if (outdoor) {
            if (_power) {
                draw_sprite_ext(global.s25_light, 0, _xs[_i] - _vx, _foot + 10 * S25 - _vy,
                    44 * S25 / 128, 20 * S25 / 128, 0, make_color_rgb(255, 170, 90), 0.45);
            }
        } else {
            var _size = 36 * S25 * 2 / 128;
            draw_sprite_ext(global.s25_light, 0, _xs[_i] - _vx, _foot - _vy, _size, _size, 0, make_color_rgb(120, 150, 230), 0.18);
        }
    }
}

/// Run by o_prop25 / o_decor25 (from style25_light_map, additive blending): a street lamp's
/// faint wedge of light from the bulb down to the ground, look.wedge art px wide at the bottom.
/// Uses: look, my_light, art_y2.
function style25_prop_wedge(_vx, _vy) {
    if (look.wedge <= 0 || my_light == noone || !instance_exists(my_light)) return;
    var _k = 0.30 * my_light.power_now;
    if (_k <= 0) return;
    var _top = merge_colour(c_black, my_light.col, _k);
    var _bottom = merge_colour(c_black, my_light.col, _k * 0.5);
    var _bx = my_light.x - _vx;
    var _by = my_light.bulb_y - _vy;
    var _fy = art_y2 + 6 * S25 - _vy;
    var _half = look.wedge * S25 / 2;
    draw_triangle_colour(_bx, _by, _bx - _half, _fy, _bx + _half, _fy, _top, _bottom, _bottom, false);
}

/// Run by o_world25 in its Draw event (night only), right after the light map has been
/// multiplied over the room: things that give light are drawn again, bright ("emissive"):
/// a small halo on every bulb, the lit outside windows, lamp shades, flames, the TV screen
/// and the glowing pixels of painted decor (fairy lights, the street lamp's bulb ...).
function style25_emissive_pass() {
    gpu_set_texfilter(true);
    gpu_set_blendmode(bm_add);
    with (o_light25) {
        var _r = min(0.3 * radius, 28) * S25;   // halo radius (room px)
        var _size = _r * 2 / 128;
        draw_sprite_ext(global.s25_light, 0, x, bulb_y, _size, _size, 0, col, 0.30 * power_now);
    }
    gpu_set_blendmode(bm_normal);

    var _power = style25_power_on();
    with (o_wall25) {
        if (outdoor && windows > 0 && _power) style25_window_lit_draw();
    }
    with (o_prop25) style25_prop_emit(_power);
    with (o_decor25) style25_prop_emit(_power);
    gpu_set_blendmode(bm_normal);
    gpu_set_texfilter(false);
}

/// Run by o_wall25 (emissive pass): its windows lit from inside, with a warm glow.
/// Uses: fade, depth.
function style25_window_lit_draw() {
    var _xs = style25_window_xs();
    var _top = box_y2() - S25_WALL_H * S25 + 8 * S25;   // same place as the sheet window (style25_wall_draw)
    for (var _i = 0; _i < array_length(_xs); _i++) {
        var _wx = _xs[_i];
        if (style25_someone_in_front(_wx - 13 * S25, _top, _wx + 13 * S25, _top + 29 * S25, depth)) continue;
        gpu_set_texfilter(false);
        draw_sprite_ext(global.s25_window_lit, 0, _wx - 13 * S25, _top, S25, S25, 0, c_white, 0.9 * fade);
        gpu_set_texfilter(true);
        gpu_set_blendmode(bm_add);
        draw_sprite_ext(spr_glow, 0, _wx, _top + 13 * S25, 40 * S25 / 96, 40 * S25 / 96, 0, make_color_rgb(255, 170, 90), 0.25);
        gpu_set_blendmode(bm_normal);
    }
}

/// Run by o_prop25 / o_decor25 (emissive pass): the glowing parts of a piece of furniture,
/// listed in its catalog entry's emit (art px from the art's top-left corner, as on the sheet):
///   ["shade", x, y, w, h]   the lamp shade, drawn again additively in LAMP colour (alpha 0.5)
///   ["flame", x, y]         a flickering 10 x 6 flame (global.s25_flame) with a soft glow
///   ["screen", x, y, w, h]  a TV screen, cold blue (110,150,255) at alpha 0.6
///   ["painted"]             the glowing pixels of painted decor (global.s25_decor_emit + glow)
/// As bright as its light (off when the power is cut). Skipped while someone stands in front.
/// Uses: look, flip, fade, depth, art_x1, art_y1, art_x2, art_y2, my_light, my_light_full.
function style25_prop_emit(_power) {
    if (look.spr == -3) { style25_creak_emit(); return; }   // a creaky board (scr_style25)
    var _parts = look.emit;
    if (!is_array(_parts)) return;
    var _a = _power ? 1 : 0;   // decor without a light of its own (fairy lights) is electric
    if (my_light != noone && instance_exists(my_light)) _a = clamp(my_light.power_now / max(0.01, my_light_full), 0, 1);
    _a *= fade;
    if (_a <= 0.01) return;
    if (style25_someone_in_front(art_x1, art_y1, art_x2, art_y2, depth)) return;

    for (var _i = 0; _i < array_length(_parts); _i++) {
        var _p = _parts[_i];
        var _kind = _p[0];
        if (_kind == "painted") {
            gpu_set_texfilter(false);
            gpu_set_blendmode(bm_add);
            style25_part_col(global.s25_decor_glow, look.sx, look.sy, look.w, look.h, art_x1, art_y1, flip, c_white, _a);
            gpu_set_blendmode(bm_normal);
            style25_part_col(global.s25_decor_emit, look.sx, look.sy, look.w, look.h, art_x1, art_y1, flip, c_white, _a);
            continue;
        }
        var _pw = (_kind == "flame") ? 10 : _p[3];
        var _px = flip ? (look.w - _p[1] - _pw) : _p[1];   // mirrored with the furniture
        var _x = art_x1 + _px * S25;
        var _y = art_y1 + _p[2] * S25;
        if (_kind == "shade") {
            gpu_set_texfilter(false);
            gpu_set_blendmode(bm_add);
            style25_part_col(style25_sheet(look.spr), look.sx + _p[1], look.sy + _p[2], _p[3], _p[4], _x, _y, flip,
                make_color_rgb(255, 176, 96), 0.5 * _a);
            gpu_set_blendmode(bm_normal);
        } else if (_kind == "flame") {
            var _frame = (current_time div 120 + round(x / 10)) mod 3;
            gpu_set_texfilter(false);
            draw_sprite_ext(global.s25_flame, _frame, _x, _y, S25, S25, 0, c_white, _a);
            gpu_set_texfilter(true);
            gpu_set_blendmode(bm_add);
            draw_sprite_ext(spr_glow, 0, _x + 5 * S25, _y + 3 * S25, 28 * S25 / 96, 20 * S25 / 96, 0, make_color_rgb(255, 150, 64), 0.35 * _a);
            gpu_set_blendmode(bm_normal);
        } else if (_kind == "screen") {
            draw_box(_x, _y, _x + _p[3] * S25, _y + _p[4] * S25, make_color_rgb(110, 150, 255), 0.6 * _a);
        }
    }
}

/// Run by o_world25 at the end of its Draw event: the falling snow, only where it is outside.
/// The flakes are drawn into a view-sized surface, every indoor floor, wall and door is wiped
/// out of it, and what is left is drawn over the view. o_world25 is at depth -14000, so the
/// "!"/"?" marks (-14050) and the "+$650" popups (-14200) are still drawn over the snow.
/// Leaves texture filtering ON and the blend mode normal (the HUD is drawn after this).
/// Uses (o_world25): snow_sys, snow_surf.
function style25_snow_draw() {
    if (snow_sys == -1) return;
    var _cam = view_camera[0];
    var _vx = camera_get_view_x(_cam);
    var _vy = camera_get_view_y(_cam);
    var _h = S25_WALL_H * S25;
    if (!surface_exists(snow_surf)) snow_surf = surface_create(S25_VIEW_W, S25_VIEW_H);

    surface_set_target(snow_surf);
    draw_clear_alpha(c_black, 0);
    gpu_set_texfilter(false);
    // Colour is blended as usual, but the surface's alpha just adds up (a + old * (1 - a)).
    // The normal blend mode would also square the alpha, so the flakes came out much fainter.
    // The surface then holds "premultiplied" colour: colour * alpha.
    gpu_set_blendmode_ext_sepalpha(bm_src_alpha, bm_inv_src_alpha, bm_one, bm_inv_src_alpha);
    matrix_set(matrix_world, matrix_build(-_vx, -_vy, 0, 0, 0, 0, 1, 1, 1));   // room -> surface
    part_system_drawit(snow_sys);
    matrix_set(matrix_world, matrix_build_identity());
    gpu_set_blendmode(bm_normal);

    // Wipe the house out: this blend mode multiplies both the new and the old pixel by zero,
    // so whatever is drawn leaves see-through black.
    gpu_set_blendmode_ext(bm_zero, bm_zero);
    with (o_floor25) {
        if (!outdoor) draw_box(bbox_left - _vx, bbox_top - _vy, box_x2() - _vx, box_y2() - _vy, c_black, 1);
    }
    with (o_wall25) {
        draw_box(bbox_left - _vx, bbox_top - _h - _vy, box_x2() - _vx, box_y2() - _vy, c_black, 1);
    }
    with (o_door25) {
        draw_box(door_x1 - _vx, door_y1 - _h - _vy, door_x2 - _vx, door_y2 - _vy, c_black, 1);
    }
    gpu_set_blendmode(bm_normal);
    surface_reset_target();

    // The surface is premultiplied (see above), so it is drawn with "one, 1 - alpha":
    // each flake is drawn exactly once at its own alpha.
    gpu_set_blendmode_ext(bm_one, bm_inv_src_alpha);
    draw_surface(snow_surf, _vx, _vy);
    gpu_set_blendmode(bm_normal);
    gpu_set_texfilter(true);   // the HUD (Draw GUI) is drawn smooth
}
