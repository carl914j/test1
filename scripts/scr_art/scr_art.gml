/// scr_art - everything about how the game LOOKS.
///
/// Levels are still built from stretched blocks in the room editor. These functions
/// turn those blocks into art when the game runs:
///   o_wall       -> wooden walls that join up automatically
///   o_floor      -> tiled textures picked by its "style"
///   o_furniture  -> a sprite picked from its "label" (SOFA, TABLE, FRIDGE ...)
///   o_decor      -> the same, but the player can walk over it
///   o_item       -> an icon picked from its "item_name"
///
/// Art: Kenney (kenney.nl), CC0. Font: Lilita One, SIL Open Font License. See CREDITS.md.

// The art is drawn at 75% size: one 64-pixel tile covers 48 room pixels.
#macro ART_SCALE 0.75

// Wall colours, from the outside edge inwards.
#macro WALL_EDGE  make_color_rgb(149, 101, 54)
#macro WALL_MID   make_color_rgb(196, 134, 71)
#macro WALL_LIGHT make_color_rgb(208, 142, 74)
#macro WALL_CORE  make_color_rgb(74, 74, 74)

// HUD colours.
#macro HUD_DARK  make_color_rgb(20, 22, 28)
#macro HUD_GOLD  make_color_rgb(255, 214, 74)
#macro HUD_GREEN make_color_rgb(46, 204, 113)

// 0.5 UI colours (ART_DIRECTION.md 3.0, 3.2, 3.7): dark square-ish panels with a thin border.
// The old flat rooms (the friend's tutorial and levels) keep the old look, see ui_old_style.
#macro UI_FILL     make_color_rgb(7, 9, 10)       // panel inside (alpha 0.88)
#macro UI_BORDER   make_color_rgb(41, 43, 47)     // panel border (2 GUI px)
#macro UI_TEXT     make_color_rgb(232, 232, 234)  // body text and values
#macro UI_TEXT_DIM make_color_rgb(168, 168, 176)  // labels and hints
#macro UI_TEXT_OFF make_color_rgb(94, 94, 104)    // disabled
#macro UI_GREEN    make_color_rgb(110, 200, 110)  // success, "you are here" (new UI; HUD_GREEN stays for old)


// ============================================================== setup

/// Called by o_game when a room starts.
function art_init() {
    gpu_set_texfilter(true);   // smooth scaling instead of blocky pixels

    // Fonts only need loading once per game.
    if (!variable_global_exists("fnt_ui")) {
        global.fnt_ui = -1;
        global.fnt_big = -1;
        if (file_exists("LilitaOne-Regular.ttf")) {
            global.fnt_ui = font_add("LilitaOne-Regular.ttf", 22, false, false, 32, 127);
            global.fnt_big = font_add("LilitaOne-Regular.ttf", 56, false, false, 32, 127);
        }
        // Measure each font once, so ui_text() can draw text at an exact pixel height.
        global.fnt_ui_px = ui_font_height(global.fnt_ui);
        global.fnt_big_px = ui_font_height(global.fnt_big);
    }
}

function ui_font_height(_font) {
    if (font_exists(_font)) draw_set_font(_font); else draw_set_font(-1);
    var _height = string_height("Ag");
    draw_set_font(-1);
    return max(1, _height);
}


// ============================================================== text

/// Selects the best font for text _px pixels tall and returns the scale to draw it at.
function ui_font_for(_px) {
    if (!variable_global_exists("fnt_ui")) art_init();   // a room with no o_player / o_game
    var _font = global.fnt_ui;
    var _font_px = global.fnt_ui_px;
    if (_px > global.fnt_ui_px * 1.2) {
        _font = global.fnt_big;
        _font_px = global.fnt_big_px;
    }
    if (font_exists(_font)) draw_set_font(_font); else draw_set_font(-1);
    return _px / _font_px;
}

/// Draws text _px pixels tall. Alignment comes from draw_set_halign / draw_set_valign.
/// Plain white text is drawn in the 0.5 text colour UI_TEXT (a soft white), except in the
/// friend's flat rooms, which keep their old look (ui_old_style).
function ui_text(_x, _y, _text, _px, _col, _alpha) {
    if (_col == c_white && !ui_old_style()) _col = UI_TEXT;
    var _scale = ui_font_for(_px);
    draw_set_color(_col);
    draw_set_alpha(_alpha);
    draw_text_transformed(_x, _y, _text, _scale, _scale, 0);
    draw_set_alpha(1);
    draw_set_color(c_white);
}

/// The same, with a soft drop shadow so it reads on any background.
function ui_text_shadow(_x, _y, _text, _px, _col, _alpha) {
    var _off = max(1, _px * 0.07);
    ui_text(_x + _off, _y + _off, _text, _px, c_black, _alpha * 0.5);
    ui_text(_x, _y, _text, _px, _col, _alpha);
}

function ui_text_width(_text, _px) {
    var _scale = ui_font_for(_px);
    return string_width(_text) * _scale;
}

/// 1270 -> "$1,270"
function money_string(_value) {
    var _digits = string(round(_value));
    var _count = string_length(_digits);
    var _out = "";
    for (var _i = 1; _i <= _count; _i++) {
        _out += string_char_at(_digits, _i);
        var _left = _count - _i;
        if (_left > 0 && (_left mod 3) == 0) _out += ",";
    }
    return "$" + _out;
}


// ============================================================== drawing basics

/// The far edges and the middle of a block instance. Everything in a level is the
/// 32x32 block sprite stretched from its top-left corner, so its size is simply
/// sprite_width x sprite_height. (bbox_right / bbox_bottom are not used for this:
/// whether they include the last pixel depends on a project setting.)
function box_x2() { return bbox_left + abs(sprite_width); }
function box_y2() { return bbox_top + abs(sprite_height); }
function box_cx() { return bbox_left + abs(sprite_width) * 0.5; }
function box_cy() { return bbox_top + abs(sprite_height) * 0.5; }

/// A solid rectangle with exact edges (x2 / y2 are NOT included, unlike draw_rectangle).
function draw_box(_x1, _y1, _x2, _y2, _col, _alpha) {
    if (_x2 > _x1 && _y2 > _y1) {
        draw_sprite_part_ext(spr_block, 0, 8, 8, 16, 16, _x1, _y1, (_x2 - _x1) / 16, (_y2 - _y1) / 16, _col, _alpha);
    }
}

/// Stretches a sprite over a rectangle but keeps its border (_margin source pixels)
/// crisp, like a picture frame. _scale is how big the border is drawn.
function draw_nine(_spr, _frame, _x1, _y1, _x2, _y2, _margin, _scale, _col, _alpha) {
    var _sw = sprite_get_width(_spr);
    var _sh = sprite_get_height(_spr);
    var _corner = min(_margin * _scale, (_x2 - _x1) * 0.5, (_y2 - _y1) * 0.5);
    var _dx = [_x1, _x1 + _corner, _x2 - _corner, _x2];
    var _dy = [_y1, _y1 + _corner, _y2 - _corner, _y2];
    var _sx = [0, _margin, _sw - _margin, _sw];
    var _sy = [0, _margin, _sh - _margin, _sh];
    for (var _i = 0; _i < 3; _i++) {
        for (var _j = 0; _j < 3; _j++) {
            var _dw = _dx[_i + 1] - _dx[_i];
            var _dh = _dy[_j + 1] - _dy[_j];
            var _pw = _sx[_i + 1] - _sx[_i];
            var _ph = _sy[_j + 1] - _sy[_j];
            if (_dw > 0 && _dh > 0 && _pw > 0 && _ph > 0) {
                draw_sprite_part_ext(_spr, _frame, _sx[_i], _sy[_j], _pw, _ph, _dx[_i], _dy[_j], _dw / _pw, _dh / _ph, _col, _alpha);
            }
        }
    }
}

/// A rounded panel for the HUD and prompts.
/// The dark HUD panels (_col HUD_DARK) are drawn in the 0.5 style (draw_panel_ui) everywhere
/// except in the friend's flat rooms, so every screen picks the new look up by itself.
/// _alpha 0.82 (what most HUD panels ask for) or more = a full 0.5 panel; less fades it.
function draw_panel(_x1, _y1, _x2, _y2, _radius, _col, _alpha) {
    if (_col == HUD_DARK && !ui_old_style()) {
        draw_panel_ui(_x1, _y1, _x2, _y2, min(1, _alpha / 0.82), UI_BORDER);
        return;
    }
    draw_nine(spr_panel, 0, _x1, _y1, _x2, _y2, 24, _radius / 20, _col, _alpha);
}

/// The 0.5 panel (ART_DIRECTION.md 3.2): a dark fill (UI_FILL, alpha 0.88) inside a thin border
/// (_border, usually UI_BORDER; the route map uses gold under the mouse), corners rounded 6 px.
/// On the HUD (Draw GUI) the border is 2 GUI px; over the game world (prompts in the room,
/// drawn at 2x) it is 1 room px, which is 2 screen px as well. _alpha (0-1) fades the panel.
function draw_panel_ui(_x1, _y1, _x2, _y2, _alpha, _border) {
    var _gui = (event_type == ev_draw) && (event_number == ev_gui || event_number == ev_gui_begin || event_number == ev_gui_end);
    var _b = _gui ? 2 : 1;      // border width
    var _r = _gui ? 6 : 3;      // corner radius
    draw_nine(spr_panel, 0, _x1, _y1, _x2, _y2, 24, _r / 20, _border, 0.95 * _alpha);
    draw_nine(spr_panel, 0, _x1 + _b, _y1 + _b, _x2 - _b, _y2 - _b, 24, (_r - _b * 0.5) / 20, UI_FILL, 0.88 * _alpha);
}

/// Do HUD panels and text keep their old look here? Only in the friend's flat houses
/// (tutorial, level1-3: houses without the 2.5D style). Every other room uses the 0.5 look.
function ui_old_style() {
    return house_is_room(room) && !style25_active();
}

/// Stretches a centred sprite over a rectangle, turned by _angle (a multiple of 90).
function draw_fit(_spr, _frame, _x1, _y1, _x2, _y2, _angle, _col, _alpha) {
    var _w = _x2 - _x1;
    var _h = _y2 - _y1;
    var _sideways = ((abs(round(_angle / 90)) mod 2) == 1);
    var _xs = (_sideways ? _h : _w) / sprite_get_width(_spr);
    var _ys = (_sideways ? _w : _h) / sprite_get_height(_spr);
    draw_sprite_ext(_spr, _frame, (_x1 + _x2) * 0.5, (_y1 + _y2) * 0.5, _xs, _ys, _angle, _col, _alpha);
}

/// A repeatable "random" number from 0 to 1 for a pair of numbers.
function tile_hash(_a, _b) {
    return frac(abs(sin(_a * 12.9898 + _b * 78.233) * 43758.5453));
}

/// Fills a rectangle with a tileable sprite. Each tile uses a random frame of the
/// sprite, and tiles line up across the whole room so neighbouring floors match.
function draw_tiled_area(_spr, _x1, _y1, _x2, _y2) {
    var _cell = sprite_get_width(_spr) * ART_SCALE;
    var _frames = sprite_get_number(_spr);
    for (var _cx = floor(_x1 / _cell); _cx * _cell < _x2; _cx++) {
        for (var _cy = floor(_y1 / _cell); _cy * _cell < _y2; _cy++) {
            var _tx1 = max(_x1, _cx * _cell);
            var _ty1 = max(_y1, _cy * _cell);
            var _tx2 = min(_x2, (_cx + 1) * _cell);
            var _ty2 = min(_y2, (_cy + 1) * _cell);
            var _frame = min(_frames - 1, floor(tile_hash(_cx, _cy) * _frames));
            draw_sprite_part_ext(_spr, _frame,
                (_tx1 - _cx * _cell) / ART_SCALE, (_ty1 - _cy * _cell) / ART_SCALE,
                (_tx2 - _tx1) / ART_SCALE, (_ty2 - _ty1) / ART_SCALE,
                _tx1, _ty1, ART_SCALE, ART_SCALE, c_white, 1);
        }
    }
}


// ============================================================== walls

/// Removes the stretch _s.._t from a list of [from, to] intervals.
function interval_cut(_list, _s, _t) {
    var _out = [];
    for (var _i = 0; _i < array_length(_list); _i++) {
        var _iv = _list[_i];
        if (_t <= _iv[0] || _s >= _iv[1]) {
            array_push(_out, _iv);
        } else {
            if (_s > _iv[0]) array_push(_out, [_iv[0], _s]);
            if (_t < _iv[1]) array_push(_out, [_t, _iv[1]]);
        }
    }
    return _out;
}

/// Run by an o_wall: works out which stretches of its four edges are open (not
/// touching another wall). Only those get the wooden trim, so walls placed next
/// to each other join into one shape.
function wall_setup() {
    wall_ready = true;
    wall_runs = [];   // each entry: [side, from, to, extend_start, extend_end]
    var _me = id;
    var _x1 = bbox_left;
    var _y1 = bbox_top;
    var _x2 = box_x2();
    var _y2 = box_y2();

    for (var _side = 0; _side < 4; _side++) {   // 0 top, 1 bottom, 2 left, 3 right
        var _from = (_side < 2) ? _x1 : _y1;
        var _to = (_side < 2) ? _x2 : _y2;
        var _open = [[_from, _to]];

        with (o_wall) {
            if (id != _me && object_index == o_wall) {
                var _ox1 = bbox_left;
                var _oy1 = bbox_top;
                var _ox2 = box_x2();
                var _oy2 = box_y2();
                // Does this other wall cover the strip just outside the edge?
                if (_side == 0 && _oy1 < _y1 && _oy2 >= _y1) _open = interval_cut(_open, _ox1, _ox2);
                if (_side == 1 && _oy2 > _y2 && _oy1 <= _y2) _open = interval_cut(_open, _ox1, _ox2);
                if (_side == 2 && _ox1 < _x1 && _ox2 >= _x1) _open = interval_cut(_open, _oy1, _oy2);
                if (_side == 3 && _ox2 > _x2 && _ox1 <= _x2) _open = interval_cut(_open, _oy1, _oy2);
            }
        }

        for (var _i = 0; _i < array_length(_open); _i++) {
            var _s = _open[_i][0];
            var _t = _open[_i][1];
            // Where trim stops at another wall it is extended a little, to fill inside corners.
            array_push(wall_runs, [_side, _s, _t, _s > _from, _t < _to]);
        }
    }
}

/// Run by an o_wall in its Draw event.
function wall_draw() {
    if (!wall_ready) wall_setup();
    var _x1 = bbox_left;
    var _y1 = bbox_top;
    var _x2 = box_x2();
    var _y2 = box_y2();

    draw_box(_x1, _y1, _x2, _y2, WALL_CORE, 1);

    // Three bands, widest first, so the narrower ones end up on the outside.
    var _widths = [12, 8, 2];
    var _colours = [WALL_LIGHT, WALL_MID, WALL_EDGE];
    for (var _b = 0; _b < 3; _b++) {
        var _d = _widths[_b];
        for (var _i = 0; _i < array_length(wall_runs); _i++) {
            var _run = wall_runs[_i];
            var _s = _run[1];
            var _t = _run[2];
            if (_run[3]) _s -= _d;
            if (_run[4]) _t += _d;
            var _bx1 = _x1;
            var _by1 = _y1;
            var _bx2 = _x2;
            var _by2 = _y2;
            switch (_run[0]) {
                case 0: _bx1 = _s; _bx2 = _t; _by2 = _y1 + _d; break;
                case 1: _bx1 = _s; _bx2 = _t; _by1 = _y2 - _d; break;
                case 2: _by1 = _s; _by2 = _t; _bx2 = _x1 + _d; break;
                case 3: _by1 = _s; _by2 = _t; _bx1 = _x2 - _d; break;
            }
            draw_box(max(_bx1, _x1), max(_by1, _y1), min(_bx2, _x2), min(_by2, _y2), _colours[_b], 1);
        }
    }
}

/// Is any plain wall (not furniture) inside this rectangle?
function wall_touches(_x1, _y1, _x2, _y2) {
    var _hit = false;
    with (o_wall) {
        if (object_index == o_wall && bbox_left < _x2 && box_x2() > _x1 && bbox_top < _y2 && box_y2() > _y1) {
            _hit = true;
        }
    }
    return _hit;
}


// ============================================================== furniture & decor looks

/// Does _text contain any of the words in the array?
function has_word(_text, _words) {
    for (var _i = 0; _i < array_length(_words); _i++) {
        if (string_pos(_words[_i], _text) > 0) return true;
    }
    return false;
}

/// Picks a look from a label typed in the room editor. Add your own words here.
function look_pick(_label) {
    var _s = string_lower(_label);
    if (_s == "") return "generic";
    // The first match wins, so the order matters: a "BEDSIDE LAMP" must be found
    // as a lamp before the word "bed" is looked for, a "KITCHEN TABLE" as a table.
    if (has_word(_s, ["keyboard", "dishwasher", "washing"])) return "generic";
    if (has_word(_s, ["armchair"])) return "armchair";
    if (has_word(_s, ["sofa", "couch"])) return "sofa";
    if (has_word(_s, ["chair", "stool"])) return "chair";
    if (has_word(_s, ["runner"])) return "rug_long";
    if (has_word(_s, ["rug", "carpet"])) return "rug";
    if (has_word(_s, ["plant", "flower"])) return "plant";
    if (has_word(_s, ["lamp"])) return "lamp";
    if (has_word(_s, ["tv", "television"])) return "tvstand";
    if (has_word(_s, ["shelf", "book"])) return "shelf";
    if (has_word(_s, ["counter"])) return "counter";
    if (has_word(_s, ["stove", "oven", "cooker"])) return "stove";
    if (has_word(_s, ["sink"])) return "sink";
    if (has_word(_s, ["fridge", "freezer", "refrigerator"])) return "fridge";
    if (has_word(_s, ["table"]) && has_word(_s, ["round"])) return "table_round";
    if (has_word(_s, ["table"]) && has_word(_s, ["coffee", "small"])) return "table_small";
    if (has_word(_s, ["table", "desk", "cabinet", "dresser", "wardrobe", "drawer", "cupboard", "sideboard"])) return "table";
    if (has_word(_s, ["bed", "mattress"])) return "bed";
    if (has_word(_s, ["bush", "hedge", "shrub"])) return "bush";
    if (string_pos(" tree", " " + _s) > 0) return "bush";   // "tree" as a word, not inside "street"
    if (has_word(_s, ["crate", "box"])) return "crate";
    if (has_word(_s, ["light"])) return "lamp";
    if (has_word(_s, ["rock", "stone"])) return "rock";
    if (has_word(_s, ["window"])) return "window";
    if (has_word(_s, ["plate", "dish"])) return "plate";
    if (has_word(_s, ["board"])) return "board";
    if (has_word(_s, ["toaster"])) return "toaster";
    if (has_word(_s, ["cup", "mug"])) return "cup";
    if (has_word(_s, ["mat"])) return "mat";
    if (has_word(_s, ["kitchen"])) return "counter";
    return "generic";
}

/// Colour words in a label pick a colour variant: "ORANGE SOFA", "GREY ARMCHAIR" ...
/// 0 default, 1 orange/red, 2 grey/dark, 3 blue, 4 green.
function look_variant(_label) {
    var _s = string_lower(_label);
    if (has_word(_s, ["orange", "red", "autumn"])) return 1;
    if (has_word(_s, ["grey", "gray", "dark", "black"])) return 2;
    if (has_word(_s, ["blue"])) return 3;
    if (has_word(_s, ["green"])) return 4;
    return 0;
}

/// Which way should a piece of furniture face? 0 right, 90 up, 180 left, 270 down.
/// "auto" turns its back to the wall it stands against. Most furniture has its front
/// on a long side (a sofa); _lengthwise is for things that face along their length (a bed).
function look_front(_face, _x1, _y1, _x2, _y2, _lengthwise) {
    switch (string_lower(_face)) {
        case "right": return 0;
        case "up":    return 90;
        case "left":  return 180;
        case "down":  return 270;
    }
    var _w = _x2 - _x1;
    var _h = _y2 - _y1;
    var _up = wall_touches(_x1 + 2, _y1 - 6, _x2 - 2, _y1);
    var _down = wall_touches(_x1 + 2, _y2, _x2 - 2, _y2 + 6);
    var _left = wall_touches(_x1 - 6, _y1 + 2, _x1, _y2 - 2);
    var _right = wall_touches(_x2, _y1 + 2, _x2 + 6, _y2 - 2);

    var _wide = (_w >= _h * 1.3);
    var _tall = (_h >= _w * 1.3);
    if (_lengthwise) {               // a bed standing upright on screen faces up or down
        var _swap = _wide;
        _wide = _tall;
        _tall = _swap;
    }

    if (_wide) {                     // faces up or down
        if (_up && !_down) return 270;
        if (_down && !_up) return 90;
        return ((_y1 + _y2) * 0.5 < room_height * 0.5) ? 270 : 90;
    }
    if (_tall) {                     // faces left or right
        if (_left && !_right) return 0;
        if (_right && !_left) return 180;
        return ((_x1 + _x2) * 0.5 < room_width * 0.5) ? 0 : 180;
    }
    if (_up) return 270;
    if (_down) return 90;
    if (_left) return 0;
    if (_right) return 180;
    return 270;
}

/// Run in the Create event of o_furniture and o_decor.
function look_create() {
    look = look_pick(label);
    variant = look_variant(label);
    front = -1;        // decided on the first draw, once every wall exists
    tv_item = noone;   // for a TV stand: the TV loot standing on it, if there is one
}

/// Run by o_furniture / o_decor to draw themselves, optionally shifted (for shadows).
function look_draw_self(_ox, _oy, _col, _alpha, _flat) {
    var _x1 = bbox_left;
    var _y1 = bbox_top;
    var _x2 = box_x2();
    var _y2 = box_y2();
    if (front < 0) {
        front = look_front(face, _x1, _y1, _x2, _y2, look == "bed");
        if (look == "tvstand") {
            // Remember the TV item placed on this stand, so the drawn TV can
            // disappear with it when it is stolen.
            var _found = noone;
            with (o_item) {
                if (icon == 4 && bbox_left < _x2 && box_x2() > _x1 && bbox_top < _y2 && box_y2() > _y1) _found = id;
            }
            tv_item = _found;
        }
    }
    var _bare = _flat;
    if (tv_item != noone && !instance_exists(tv_item)) _bare = true;   // the TV was stolen
    look_draw(look, variant, label, _x1 + _ox, _y1 + _oy, _x2 + _ox, _y2 + _oy, front, _col, _alpha, _bare);
}

/// Draws one look inside a rectangle. _flat leaves out the small details (used for shadows).
function look_draw(_look, _variant, _label, _x1, _y1, _x2, _y2, _front, _col, _alpha, _flat) {
    var _w = _x2 - _x1;
    var _h = _y2 - _y1;
    var _cx = (_x1 + _x2) * 0.5;
    var _cy = (_y1 + _y2) * 0.5;
    var _up = _front - 90;     // turn for sprites drawn facing up
    var _down = _front - 270;  // turn for sprites drawn facing down
    var _along = (_h > _w) ? 90 : 0;   // turn for things with no front, to follow the long side

    switch (_look) {
        case "sofa":
            draw_fit(spr_sofa, (_variant == 1) ? 1 : ((_variant == 2) ? 2 : 0), _x1, _y1, _x2, _y2, _up, _col, _alpha);
            break;
        case "armchair":
            draw_fit(spr_armchair, (_variant >= 1 && _variant <= 3) ? _variant : 0, _x1, _y1, _x2, _y2, _up, _col, _alpha);
            break;
        case "chair":
            draw_fit(spr_chair, 0, _x1, _y1, _x2, _y2, _up, _col, _alpha);
            break;
        case "fridge":
            draw_fit(spr_fridge, 0, _x1, _y1, _x2, _y2, _down, _col, _alpha);
            break;
        case "shelf":
            draw_fit(spr_shelf, 0, _x1, _y1, _x2, _y2, _down, _col, _alpha);
            break;
        case "stove":
            draw_fit(spr_counter, 2, _x1, _y1, _x2, _y2, _down, _col, _alpha);
            break;
        case "sink":
            draw_fit(spr_counter, 1, _x1, _y1, _x2, _y2, _down, _col, _alpha);
            break;
        case "bed":
            // wider beds become double beds (a single is about a third as wide as it is long)
            if (min(_w, _h) / max(_w, _h) > 0.52) {
                draw_fit(spr_bed_double, (_variant == 1) ? 1 : 0, _x1, _y1, _x2, _y2, _up, _col, _alpha);
            } else {
                draw_fit(spr_bed, (_variant == 1) ? 1 : 0, _x1, _y1, _x2, _y2, _up, _col, _alpha);
            }
            break;
        case "table_round":
            draw_fit(spr_table_round, 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "table_small":
            draw_fit(spr_table_small, 0, _x1, _y1, _x2, _y2, _along, _col, _alpha);
            break;
        case "table":
            draw_nine(spr_table, 0, _x1, _y1, _x2, _y2, 6, ART_SCALE, _col, _alpha);
            break;
        case "rug":
            draw_nine(spr_rug, (_variant == 4) ? 1 : 0, _x1, _y1, _x2, _y2, 26, ART_SCALE, _col, _alpha);
            break;
        case "rug_long":
            draw_nine(spr_rug_long, (_variant == 4) ? 1 : 0, _x1, _y1, _x2, _y2, 20, ART_SCALE, _col, _alpha);
            break;
        case "mat":
            draw_fit(spr_mat, (_variant == 4) ? 1 : 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "plant":
            draw_fit(spr_plant, 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "bush":
            if (max(_w, _h) >= 72) {
                draw_fit(spr_bush, (_variant == 1) ? 1 : 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            } else {
                draw_fit(spr_bush_small, (_variant == 1) ? 1 : 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            }
            break;
        case "crate":
            draw_fit(spr_crate, 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "lamp":
            draw_fit(spr_lamp, 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "rock":
            draw_fit(spr_rock, _variant mod 3, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "window":
            draw_fit(spr_window, 0, _x1, _y1, _x2, _y2, _along, _col, _alpha);
            break;
        case "plate":
            draw_fit(spr_props, has_word(string_lower(_label), ["plates", "dishes"]) ? 1 : 0, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "board":
            draw_fit(spr_props, 3, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "toaster":
            draw_fit(spr_props, 4, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;
        case "cup":
            draw_fit(spr_props, 5, _x1, _y1, _x2, _y2, 0, _col, _alpha);
            break;

        case "counter":
            // A row of counter tiles along the long side, with a stove and a sink built in.
            var _sideways = (_front == 0 || _front == 180);
            var _long = _sideways ? _h : _w;
            var _short = _sideways ? _w : _h;
            var _n = max(1, round(_long / _short));
            var _seg = _long / _n;
            var _sink_at = (_n >= 6) ? (_n - 3) : (_n - 2);
            for (var _i = 0; _i < _n; _i++) {
                var _frame = 0;
                if (_n >= 4) {
                    if (_i == 1) _frame = 2;
                    if (_i == _sink_at) _frame = 1;
                } else if (_n >= 2) {
                    if (_i == 0) _frame = 2;
                    if (_i == _n - 1) _frame = 1;
                }
                var _sx = _sideways ? _cx : (_x1 + (_i + 0.5) * _seg);
                var _sy = _sideways ? (_y1 + (_i + 0.5) * _seg) : _cy;
                draw_sprite_ext(spr_counter, _frame, _sx, _sy, _seg / sprite_get_width(spr_counter), _short / sprite_get_height(spr_counter), _down, _col, _alpha);
            }
            if (!_flat) {
                var _cap = make_color_rgb(155, 168, 162);
                if (_sideways) {
                    draw_box(_x1, _y1, _x2, _y1 + 2, _cap, _alpha);
                    draw_box(_x1, _y2 - 2, _x2, _y2, _cap, _alpha);
                } else {
                    draw_box(_x1, _y1, _x1 + 2, _y2, _cap, _alpha);
                    draw_box(_x2 - 2, _y1, _x2, _y2, _cap, _alpha);
                }
            }
            break;

        case "tvstand":
            // A wooden unit with a flat-screen TV standing on it.
            draw_nine(spr_table, 0, _x1, _y1, _x2, _y2, 6, ART_SCALE, _col, _alpha);
            if (!_flat) {
                var _tv_long = min(max(_w, _h) * 0.62, min(_w, _h) * 3.4);
                var _tv_deep = _tv_long * 0.26;
                draw_sprite_ext(spr_shadow, 0, _cx, _cy, _tv_long * 1.05 / 64, _tv_deep * 1.8 / 64, _up, c_white, 0.35 * _alpha);
                draw_sprite_ext(spr_tv, 0, _cx, _cy, _tv_long / sprite_get_width(spr_tv), _tv_deep / sprite_get_height(spr_tv), _up, _col, _alpha);
            }
            break;

        default:
            // Unknown label: a plain wooden block with the label written on it.
            draw_nine(spr_table, 0, _x1, _y1, _x2, _y2, 6, ART_SCALE, _col, _alpha);
            if (!_flat && _label != "") {
                draw_set_halign(fa_center);
                draw_set_valign(fa_middle);
                ui_text(_cx, _cy, _label, 12, c_white, 0.85 * _alpha);
                draw_set_halign(fa_left);
                draw_set_valign(fa_top);
            }
            break;
    }
}


// ============================================================== loot icons

/// Picks a frame of spr_loot from an item's name. Add your own words here.
function loot_icon(_name) {
    static _table = [
        ["wallet", 1], ["purse", 18], ["handbag", 18],
        ["cash", 2], ["money", 2], ["dollar", 2], ["bill", 2],
        ["laptop", 3], ["notebook", 3],
        ["tv", 4], ["television", 4], ["monitor", 4], ["screen", 4],
        ["jewel", 5], ["diamond", 5], ["gem", 5], ["necklace", 5], ["earring", 5], [" ring", 5],
        ["silver", 6], ["cutlery", 6], ["fork", 6], ["spoon", 6],
        ["watch", 7], ["clock", 7],
        ["headphone", 12], ["microphone", 24], ["phone", 8], ["mobile", 8],
        ["tablet", 9], ["ipad", 9],
        ["camera", 10],
        ["console", 11], ["gamepad", 11], ["controller", 11], ["game", 11],
        ["bottle", 15], ["wine", 15], ["whisk", 15],
        ["keyboard", 17], ["computer", 17],
        [" key", 13],
        ["coin", 14], ["gold", 14],
        ["book", 16],
        ["passport", 19], ["document", 19],
        ["painting", 20], ["picture", 20],
        ["drill", 21], [" tool", 21],
        ["toaster", 22],
        ["coffee", 23],
        ["radio", 24],
        ["medkit", 25], ["medicine", 25], ["first aid", 25]
    ];
    // A space in front of the name lets a word in the table start with a space
    // to mean "only at the start of a word": " key" finds "Car keys", not "Monkey".
    var _s = " " + string_lower(_name);
    for (var _i = 0; _i < array_length(_table); _i++) {
        if (string_pos(_table[_i][0], _s) > 0) return _table[_i][1];
    }
    return 0;   // a briefcase, for anything else
}
