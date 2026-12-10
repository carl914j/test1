/// scr_map - the route map of a run: how it is made (map_build) and how it is painted (o_map).
///
/// THE ROUTE (a small "Slay the Spire" map, new every run):
///   - Columns from left to right: the hideout (START), 5 or 6 columns of stops, the mansion (BOSS).
///   - Every column between has 2 or 3 stops, standing on 4 rows ("lanes").
///   - Column 1 is an easy house: the tutorial or the cottage (one of each when there are 2).
///   - The other columns mix houses (townhouse, penthouse), shops, events (?) and dice dens.
///   - Roads only go one column to the right. Every stop has 1 or 2 roads on, and every stop
///     can be reached from the hideout and leads on to the mansion.
///   - Roads are joined in "stars" (one stop to two, two to one, or one to one), top to bottom,
///     each star in its own band of rows: so roads never cross or run into each other.
///   - Every way through has a shop, 3 or 4 houses before the mansion, and never the same kind of
///     stop twice in a row (no shop after a shop, no townhouse after a townhouse).
///   - About half the 2.5D houses (cottage, townhouse, penthouse) get a TWIST (map_roll_mods, and
///     house_mod_start below). BOONS help you (gold diamond), BANES make it harder (red diamond):
///       boon "power"   Power cut:      the fuse box is already off (townhouse, penthouse)
///       boon "big"     Big score:      everything in the house is worth 1.5x
///       boon "key"     Spare key:      one locked door was left unlocked (houses with a locked door)
///       bane "light"   Light sleepers: sleepers hear you from 1.5x as far
///       bane "trigger" Hair trigger:   the alarm gives 6 s, cameras spot you 25% faster
///                                      (houses with a camera or a laser: townhouse, penthouse)
///       bane "bolts"   Deadbolts:      locked doors have +1 pin and need 2 kicks
///     A bane house pays more: +30% cash and +1 REP at rank B or better (house_rate in scr_score).
///     From column 3 on a house can have a DOUBLE twist: one boon and one bane (never power +
///     trigger, never key + bolts in the cottage: each would leave the bane with nothing to do).
///     You see the twists of the stops you can go to; the shop's Town map shows them all.
///   BIG FISH (1.0, map_roll_big_fish): on BIGFISH_CHANCE of the maps one townhouse or penthouse
///     from column BIGFISH_COL on is the Big Fish: a gold fish on its label, always a double twist,
///     its twists always shown, and always a road to the mansion that skips it (a real fork).
///     Robbed at rank C or better it offers a 3-card Crew Kit draft (perk_offer_count), at rank
///     B or better +BIGFISH_REP REP on top of the bane pay (house_rate in scr_score).
///   TROPHY TRAIL: every rated house is logged in global.run.log ({node, rank}, house_rate), and
///     the map shows the rank letter at the end of that stop's label (map_node_rank).
///   A node: { x, y (GUI px on the 1920x1080 map), kind, room, next (node numbers), done, modifier, col,
///   order, big_fish } (read big_fish only through map_is_big_fish: old nodes have no field).
///   node.modifier is "" (no twist) or an array of twist ids, the boon first: ["big"], ["key", "bolts"].
///   Read it (and global.house_mod_next) only through map_mods_of.
///   tools/render_map.py is a Python copy of this file: it tests thousands of maps and draws them.
///
/// THE PICTURE: a snowy town at night, in the game's pixel scale (ART_DIRECTION.md 3.1).
///   The still parts (ground, roads, trees, lamp posts, the houses) are painted ONCE into a
///   480x270 surface (1 art px each) and drawn 4x as big. Glows, snow, rings, the burglar and
///   the labels are drawn on top every frame by o_map.

#macro MAP_ART_W 480     // the map picture in art pixels (shown 4x: 1920x1080)
#macro MAP_ART_H 270
#macro MAP_MID_Y 508     // the row of the hideout and the mansion (GUI px)

// Colours of the map (names from ART_DIRECTION.md 3.0 / 3.1)
#macro MAP_INK       make_color_rgb(28, 18, 21)
#macro MAP_GROUND    make_color_rgb(44, 40, 51)
#macro MAP_DRIFT     make_color_rgb(58, 53, 66)
#macro MAP_BARE      make_color_rgb(20, 18, 24)
#macro MAP_SPARKLE   make_color_rgb(81, 74, 92)
#macro MAP_ROAD      make_color_rgb(74, 67, 82)
#macro MAP_ROAD_EDGE make_color_rgb(22, 19, 26)
#macro MAP_TRACK     make_color_rgb(59, 53, 66)
#macro MAP_STEP      make_color_rgb(110, 101, 120)
#macro MAP_LAMP      make_color_rgb(255, 176, 96)
#macro MAP_LIT       make_color_rgb(255, 196, 106)
#macro MAP_HOVER     make_color_rgb(255, 233, 168)
#macro MAP_PIPS_W    42      // GUI px the Mansion's 3 intel pips add to its label: a 10 px gap, 3 pips of 8 px 4 px apart

// The house twists (map_roll_mods, house_mod_start)
#macro TWIST_CHANCE        0.55   // share of the 2.5D houses (not the mansion) that get a twist
#macro TWIST_DOUBLE_CHANCE 0.15   // share of them, from column TWIST_DOUBLE_COL on, with a boon AND a bane
#macro TWIST_DOUBLE_COL    3      // the first column that can have a double twist
#macro TWIST_BANE_CASH     0.3    // a bane house pays this much more cash (share of the house's cash) ...
#macro TWIST_BANE_REP      1      // ... and this much more REP ...
#macro TWIST_BANE_RANK     2      // ... with at least this many badges (2 = rank B)
#macro TWIST_TRIGGER_ALARM 6      // Hair trigger: seconds from the alarm to the police (ALARM_TIME is 10)
#macro TWIST_TRIGGER_SEE   1.25   // Hair trigger: cameras fill the eye meter this much faster
#macro TWIST_BANE_COLOUR   make_color_rgb(235, 64, 52)   // red diamond and title of a bane

// The Bungalow (1.1): the bridge house between the cottage and the townhouse (map_roll_stop)
#macro BUNGALOW_SHARE 0.2    // share of the rolled house stops that are the bungalow (gentle column 2: half)

// The Big Fish (1.0): one opt-in elite house per map (map_roll_big_fish, see the top of this file)
#macro BIGFISH_CHANCE 0.6    // share of the maps with a Big Fish
#macro BIGFISH_COL    3      // the first column that can have it
#macro BIGFISH_REP    2      // extra REP it pays at rank B or better (TWIST_BANE_RANK badges)
#macro BIGFISH_CARDS  3      // Crew Kit cards it offers at rank C or better (perk_offer_count)
#macro BIGFISH_GOLD   make_color_rgb(255, 196, 64)   // the fish glyph and the BIG FISH titles

// Fence Orders (0.8): the fence wants one named item from a house (see the end of this file)
#macro ORDER_CHANCE      0.5   // share of the 2.5D route houses (not the mansion) that carry an order
#macro ORDER_MAX         800   // the most an order's bounty pays ($)
#macro ORDER_REP         1     // REP an order pays when it is filled (at any rank)
#macro ORDER_GLINT_EVERY 40    // frames between two gold rings around the ordered item


// ============================================================== making the route

// global.map is read through these three: the GML checker mistakes "global.map" for the room
// called map, and the @type line tells it this is the list of stops.

/// How many stops the route has.
function map_count() {
    /// @type {Array<Struct>}
    var _nodes = global.map;
    return array_length(_nodes);
}

/// Adds a stop at the end of the route.
function map_add(_node) {
    /// @type {Array<Struct>}
    var _nodes = global.map;
    array_push(_nodes, _node);
}

/// Takes _count stops away, from stop number _first on.
function map_remove(_first, _count) {
    /// @type {Array<Struct>}
    var _nodes = global.map;
    array_delete(_nodes, _first, _count);
}

/// The y of a lane (row) on the map, in GUI px. Lanes 0-3, from the top.
function map_lane_y(_lane) {
    return 248 + _lane * 172;
}

/// The x of column _c (0 = the hideout, _last = the mansion), on whole art pixels.
function map_col_x(_c, _last) {
    return round((160 + _c * 1600 / _last) / 4) * 4;
}

/// Makes a new route for the run in global.map. run_start has called randomize().
/// A try can fail (roads that can't be joined, no good mix of stops): then it tries again.
/// After 50 failed tries (never seen in tools/render_map.py's tests) the fixed map is used.
function map_build() {
    global.run.map_seed = irandom(999999);   // trees and snow on the map picture (scr_map)
    for (var _try = 0; _try < 50; _try++) {
        if (map_try_build()) {
            global.map[0].done = true;
            return;
        }
    }
    map_build_fixed();
}

/// Logs the map for tools/render_map.py --json ("MAP JSON: {...}" in the Output window):
/// o_map's Create calls it, so it shows where you are now (node), the roads walked (trail) and
/// the map seed. Rooms are written as their names: json_stringify would write a room as a
/// number or "@ref room(N)", which the tool can't read. A stop's twists are written as the
/// array of ids (["key", "bolts"]), or "" when it has none. A stop's Fence Order is written as
/// the item's name, or "" (map_order_of).
function map_debug_dump() {
    /// @type {Array<Struct>}
    var _nodes = global.map;
    var _out = [];
    for (var _i = 0; _i < array_length(_nodes); _i++) {
        var _n = _nodes[_i];
        var _mods = map_mods_of(_n.modifier);
        var _mod_out = (array_length(_mods) == 0) ? "" : _mods;
        var _row = {
            x: _n.x, y: _n.y, kind: _n.kind, next: _n.next, done: _n.done, col: _n.col,
            modifier: _mod_out, order: map_order_of(_n),
            big_fish: map_is_big_fish(_n), rank: map_node_rank(_i)
        };
        // The JSON key stays "room" for tools/render_map.py; set by name because `room` is a
        // GameMaker built-in global and must not be used as a literal key or dot field.
        _row[$ "room"] = (_n.rm == noone) ? "" : room_get_name(_n.rm);
        array_push(_out, _row);
    }
    show_debug_message("MAP JSON: " + json_stringify({
        node: global.run.node, trail: global.run.trail, seed: global.run.map_seed, map: _out
    }));
}

/// One try at a route. Returns false if it did not work out.
function map_try_build() {
    var _mid = irandom_range(5, 6);   // columns of stops between the hideout and the mansion
    var _last = _mid + 1;
    global.map = [ map_node(map_col_x(0, _last), MAP_MID_Y, "start", noone, []) ];
    var _cols = [ [0] ];              // the node numbers in each column
    for (var _c = 1; _c <= _mid; _c++) {
        var _col = map_add_column(_cols[_c - 1], _c, _last);
        if (array_length(_col) == 0) return false;
        array_push(_cols, _col);
    }
    map_add(map_node(map_col_x(_last, _last), MAP_MID_Y, "boss", h_mansion, []));
    global.map[map_count() - 1].col = _last;
    array_push(_cols, [map_count() - 1]);
    map_link(_cols[_mid], _cols[_last]);   // all of the last column to the mansion: always works

    for (var _k = 0; _k < 100; _k++) {
        map_roll_kinds(_cols);
        if (map_kinds_ok()) {
            map_roll_mods();
            map_roll_big_fish();   // after the twists: the Big Fish gets its own double
            map_roll_orders();   // Fence Orders (the end of this file)
            return true;
        }
    }
    return false;
}

/// Adds column _c: 2 or 3 stops on random lanes, joined to the column before (_prev).
/// Lanes that can't be joined without roads touching are tried again (up to 30 times).
/// Returns the new node numbers, or [] if it never worked.
function map_add_column(_prev, _c, _last) {
    for (var _try = 0; _try < 30; _try++) {
        var _lanes = map_pick_lanes(irandom_range(2, 3));
        var _first = map_count();
        var _col = [];
        for (var _i = 0; _i < array_length(_lanes); _i++) {
            var _node = map_node(map_col_x(_c, _last), map_lane_y(_lanes[_i]), "", noone, []);
            _node.col = _c;
            map_add(_node);
            array_push(_col, _first + _i);
        }
        if (map_link(_prev, _col)) return _col;
        // Take the column away again, and the roads that were already joined to it
        map_remove(_first, array_length(_col));
        for (var _i = 0; _i < array_length(_prev); _i++) global.map[_prev[_i]].next = [];
    }
    return [];
}

/// _count different lanes out of the 4, from the top down.
function map_pick_lanes(_count) {
    var _lanes = [0, 1, 2, 3];
    while (array_length(_lanes) > _count) array_delete(_lanes, irandom(array_length(_lanes) - 1), 1);
    return _lanes;
}

/// Joins column _a to column _b (arrays of node numbers, top to bottom) with roads, in "stars":
/// 1 stop to 1, 1 to 2 or 2 to 1, from the top down. Each star must sit below the one before
/// it (all its stops lower than all the stops of that star), so no roads cross or touch.
/// The hideout and the mansion are one star with every stop of the column next to them.
/// Returns false if the lanes can't be joined like that.
function map_link(_a, _b) {
    var _na = array_length(_a);
    var _nb = array_length(_b);
    if (_na == 1 || _nb == 1) {
        for (var _i = 0; _i < _na; _i++) {
            for (var _j = 0; _j < _nb; _j++) array_push(global.map[_a[_i]].next, _b[_j]);
        }
        return true;
    }
    var _ia = 0;          // the first stop of each column not joined yet
    var _ib = 0;
    var _last_y = -1;     // the lowest stop of the star above
    var _shapes = [[1, 1], [1, 2], [2, 1]];
    while (_ia < _na || _ib < _nb) {
        // Which star shapes fit here?
        var _ok = [];
        for (var _s = 0; _s < 3; _s++) {
            var _ta = _shapes[_s][0];
            var _tb = _shapes[_s][1];
            if (map_star_fits(_a, _b, _ia, _ib, _ta, _tb, _last_y)) array_push(_ok, _s);
        }
        if (array_length(_ok) == 0) return false;
        var _pick = _shapes[_ok[irandom(array_length(_ok) - 1)]];
        var _low = -1;
        for (var _i = _ia; _i < _ia + _pick[0]; _i++) {
            _low = max(_low, global.map[_a[_i]].y);
            for (var _j = _ib; _j < _ib + _pick[1]; _j++) {
                array_push(global.map[_a[_i]].next, _b[_j]);
                _low = max(_low, global.map[_b[_j]].y);
            }
        }
        _ia += _pick[0];
        _ib += _pick[1];
        _last_y = _low;
    }
    return true;
}

/// Can a star of _ta stops of column _a and _tb stops of column _b start at _ia / _ib?
/// It must fit in what is left, leave a rest that can still be joined (1 stop can take at most
/// 2), and all its stops must be lower than _last_y (the star above).
function map_star_fits(_a, _b, _ia, _ib, _ta, _tb, _last_y) {
    var _ra = array_length(_a) - _ia;   // stops left in each column
    var _rb = array_length(_b) - _ib;
    if (_ta > _ra || _tb > _rb) return false;
    var _la = _ra - _ta;                // what would be left after this star
    var _lb = _rb - _tb;
    if ((_la == 0) != (_lb == 0)) return false;
    if (_la > 2 * _lb || _lb > 2 * _la) return false;
    for (var _i = _ia; _i < _ia + _ta; _i++) {
        if (global.map[_a[_i]].y <= _last_y) return false;
    }
    for (var _j = _ib; _j < _ib + _tb; _j++) {
        if (global.map[_b[_j]].y <= _last_y) return false;
    }
    return true;
}

/// Gives every stop a kind: column 1 easy houses, the other columns a random mix (map_roll_stop),
/// rolled again (up to 10 times) while a stop would repeat a stop that leads to it.
function map_roll_kinds(_cols) {
    var _easy_a = choose(tutorial, h_cottage);
    var _easy_b = (_easy_a == tutorial) ? h_cottage : tutorial;
    var _easy = [_easy_a, _easy_b, choose(tutorial, h_cottage)];   // 2 stops: one of each
    // The very first run: every first stop is the cottage, a real stealth house (no flat tutorial).
    if (variable_global_exists("save") && global.save.runs == 0) _easy = [h_cottage, h_cottage, h_cottage];
    var _first = _cols[1];
    for (var _i = 0; _i < array_length(_first); _i++) {
        global.map[_first[_i]].kind = "house";
        global.map[_first[_i]].rm = _easy[_i];
    }
    for (var _c = 2; _c < array_length(_cols) - 1; _c++) {
        var _col = _cols[_c];
        for (var _i = 0; _i < array_length(_col); _i++) {
            for (var _k = 0; _k < 10; _k++) {
                map_roll_stop(global.map[_col[_i]]);
                if (!map_repeats_before(_col[_i], _cols[_c - 1])) break;
            }
        }
    }
}

/// A random stop: a house (45%), a shop (18%), an event (22%) or a dice den (15%).
/// Which house: a second roll r2: below 0.4 the townhouse, below 0.8 the penthouse, else
/// (BUNGALOW_SHARE, 20%) the bungalow, the bridge house between the cottage and the townhouse.
/// Gentle first nights (map_gentle_run): a house in column 2 is the townhouse or the bungalow
/// (half and half), so the penthouse only comes from column 3 on.
function map_roll_stop(_node) {
    var _r = random(1);
    _node.rm = noone;
    if (_r < 0.45) {
        _node.kind = "house";
        if (map_gentle_run() && _node.col <= 2) {
            _node.rm = choose(h_townhouse, h_bungalow);
        } else {
            var _r2 = random(1);
            if (_r2 < 0.4) {
                _node.rm = h_townhouse;
            } else if (_r2 < 1 - BUNGALOW_SHARE) {
                _node.rm = h_apartment;
            } else {
                _node.rm = h_bungalow;
            }
        }
    } else if (_r < 0.63) {
        _node.kind = "shop";
    } else if (_r < 0.85) {
        _node.kind = "event";
    } else {
        _node.kind = "den";
    }
}

/// Is node _i the same stop as one of the stops in _prev_col that lead to it?
function map_repeats_before(_i, _prev_col) {
    for (var _p = 0; _p < array_length(_prev_col); _p++) {
        var _from = global.map[_prev_col[_p]];
        if (array_contains(_from.next, _i) && map_same_stop(_from, global.map[_i])) return true;
    }
    return false;
}

/// Two stops in a row that would feel the same: the same kind (and for houses the same house).
function map_same_stop(_a, _b) {
    if (_a.kind != _b.kind) return false;
    if (_a.kind == "house") return _a.rm == _b.rm;
    return true;
}

/// Is the mix of stops good? Both middle houses are on the map, no road joins two of the same
/// stop, and EVERY way from the hideout to the mansion has a shop and 3 or 4 houses.
/// Worked out from the mansion backwards (nodes are numbered column by column):
///   _fewest / _most: the fewest / most houses on the way from that node to the mansion,
///   _no_shop: true if there is a way on to the mansion that passes no shop.
function map_kinds_ok() {
    var _has_town = false;
    var _has_flat = false;
    var _count = map_count();
    for (var _i = 0; _i < _count; _i++) {
        var _node = global.map[_i];
        if (_node.rm == h_townhouse) _has_town = true;
        if (_node.rm == h_apartment) _has_flat = true;
        for (var _k = 0; _k < array_length(_node.next); _k++) {
            if (map_same_stop(_node, global.map[_node.next[_k]])) return false;
        }
    }
    if (!_has_town || !_has_flat) return false;

    var _fewest = array_create(_count, 0);
    var _most = array_create(_count, 0);
    var _no_shop = array_create(_count, true);   // the mansion: true (the way ends there)
    for (var _i = _count - 2; _i >= 0; _i--) {
        var _node = global.map[_i];
        var _house = (_node.kind == "house") ? 1 : 0;
        _fewest[_i] = 1000;
        _most[_i] = 0;
        _no_shop[_i] = false;
        for (var _k = 0; _k < array_length(_node.next); _k++) {
            var _j = _node.next[_k];
            _fewest[_i] = min(_fewest[_i], _fewest[_j] + _house);
            _most[_i] = max(_most[_i], _most[_j] + _house);
            if (_no_shop[_j] && _node.kind != "shop") _no_shop[_i] = true;
        }
    }
    return _fewest[0] >= 3 && _most[0] <= 4 && !_no_shop[0];
}

/// Gives the 2.5D houses their twists (node.modifier, see the top of this file). Per house
/// (cottage, townhouse, penthouse - never the tutorial or the mansion) one roll r:
///   from column TWIST_DOUBLE_COL on, r < TWIST_DOUBLE_CHANCE: a DOUBLE twist, one boon + one bane
///     (never power + trigger, never key + bolts in the cottage: map_roll_double);
///   else r < TWIST_CHANCE: one twist, a boon or a bane (half and half);
///   else no twist (node.modifier stays "").
/// Only twists that work in that house are picked (map_mod_valid). The very first run
/// (global.save.runs == 0) has no bane in column 1: a new player's first house is never harder.
/// Gentle first nights (map_gentle_run: the first TIP_RUNS runs at N0): no bane in columns 1-2
/// at all (a double has a bane, so none there either; they only start at column 3 at N0 anyway).
/// Notoriety (scr_run): from N1 TWIST_CHANCE is map_twist_chance() and TWIST_DOUBLE_COL is
/// map_double_col(); at N5 the mansion (the boss, never rolled) always gets ["trigger"]. That is
/// a special case here, not a map_mod_valid rule: house_mod_start copies it like any twist, so
/// the alarm (security_alarm_time), the cameras (camera_see_rate) and the bane pay all follow.
function map_roll_mods() {
    var _first_run = variable_global_exists("save") && global.save.runs == 0;
    var _gentle = map_gentle_run();
    var _chance = map_twist_chance();
    var _double_col = map_double_col();
    for (var _i = 0; _i < map_count(); _i++) {
        var _node = global.map[_i];
        if (_node.kind == "boss") {
            if (notoriety() >= 5 && _node.rm == h_mansion) _node.modifier = ["trigger"];
            continue;
        }
        if (_node.kind != "house" || !map_mod_room_ok(_node.rm)) continue;
        var _no_bane = (_first_run && _node.col == 1) || (_gentle && _node.col <= 2);
        var _r = random(1);
        if (_node.col >= _double_col && _r < TWIST_DOUBLE_CHANCE && !_no_bane) {
            _node.modifier = map_roll_double(_node.rm);
        } else if (_r < _chance) {
            var _bane = (random(1) < 0.5);
            if (_no_bane) _bane = false;
            _node.modifier = [ map_roll_twist(_bane, _node.rm, "") ];
        }
    }
}

/// Run by map_try_build right after map_roll_mods: maybe makes one house the BIG FISH.
/// Never on gentle first nights (map_gentle_run) or the very first run. Else with chance
/// BIGFISH_CHANCE one house is picked (uniformly) among the townhouses and penthouses from
/// column BIGFISH_COL on that the route can skip (map_big_fish_avoidable): never the cottage
/// (the easy house; its double twist is weak). It gets big_fish = true and a new double twist
/// (map_roll_double: one boon + one bane, never power + trigger), whatever map_roll_mods gave it.
/// No candidate: no Big Fish on this map. tools/render_map.py has a copy (same random order).
function map_roll_big_fish() {
    if (map_gentle_run()) return;
    if (variable_global_exists("save") && global.save.runs == 0) return;
    if (random(1) >= BIGFISH_CHANCE) return;
    var _cands = [];
    for (var _i = 0; _i < map_count(); _i++) {
        var _node = global.map[_i];
        if (_node.kind != "house") continue;
        if (_node.rm != h_townhouse && _node.rm != h_apartment) continue;
        if (_node.col < BIGFISH_COL) continue;
        if (!map_big_fish_avoidable(_i)) continue;
        array_push(_cands, _i);
    }
    if (array_length(_cands) == 0) return;
    var _fish = global.map[_cands[irandom(array_length(_cands) - 1)]];
    _fish.big_fish = true;
    _fish.modifier = map_roll_double(_fish.rm);
}

/// Is there a way from the hideout to the mansion that does not pass stop _i? Worked out from
/// the mansion backwards like map_kinds_ok: _ok[j] is true when a way on from j to the mansion
/// skips _i. map_kinds_ok already made every way good (a shop, 3-4 houses), so that one is too.
function map_big_fish_avoidable(_i) {
    var _count = map_count();
    var _ok = array_create(_count, false);
    _ok[_count - 1] = true;   // the mansion
    for (var _j = _count - 2; _j >= 0; _j--) {
        if (_j == _i) continue;   // stays false: this way passes _i
        var _next = global.map[_j].next;
        for (var _k = 0; _k < array_length(_next); _k++) {
            if (_ok[_next[_k]]) {
                _ok[_j] = true;
                break;
            }
        }
    }
    return _ok[0];
}

/// Is map stop _node the Big Fish? (Old nodes and saves have no big_fish field.)
function map_is_big_fish(_node) {
    return variable_struct_exists(_node, "big_fish") && _node.big_fish;
}

/// Share of the houses that get a twist: TWIST_CHANCE, or NOTORIETY_TWIST_CHANCE from N1 on.
function map_twist_chance() {
    if (notoriety() >= 1) return NOTORIETY_TWIST_CHANCE;
    return TWIST_CHANCE;
}

/// The first column with double twists: TWIST_DOUBLE_COL, or NOTORIETY_DOUBLE_COL from N1 on.
function map_double_col() {
    if (notoriety() >= 1) return NOTORIETY_DOUBLE_COL;
    return TWIST_DOUBLE_COL;
}

/// Gentle first nights: true in the first TIP_RUNS runs (global.save.runs) at notoriety 0.
/// Then column 2 never has the penthouse (map_roll_stop) and columns 1-2 have no bane
/// (map_roll_mods). map_kinds_ok still wants both middle houses, so the penthouse comes later.
function map_gentle_run() {
    if (!variable_global_exists("save")) return false;
    return global.save.runs < TIP_RUNS && notoriety() == 0;
}

/// A double twist for a house in room _room: [boon, bane]. The bane must never be empty:
///   never "power" with "trigger" (the power cut switches the cameras and lasers off, so the Hair
///   trigger would do nothing), and never "key" with "bolts" in the one-lock houses, the cottage
///   and the bungalow (their only locked door is the one the Spare key opens, so no door would be
///   left to bolt). The other houses have 2+ locked doors, so key + bolts is a real bane there.
///   Rooms cannot be looked into at map time, so the one-lock houses are named here
///   (tools/render_map.py and reach.py check the door count).
function map_roll_double(_room) {
    var _boon = map_roll_twist(false, _room, "");
    var _skip = "";
    if (_boon == "power") _skip = "trigger";
    else if (_boon == "key" && (_room == h_cottage || _room == h_bungalow)) _skip = "bolts";
    var _bane = map_roll_twist(true, _room, _skip);
    return [_boon, _bane];
}

/// One random twist for room _room: a bane if _bane is true, else a boon. Only the twists that
/// work in that room (map_mod_valid), and never _skip ("" = skip nothing).
function map_roll_twist(_bane, _room, _skip) {
    var _all = _bane ? ["light", "trigger", "bolts"] : ["power", "big", "key"];
    var _ok = [];
    for (var _k = 0; _k < array_length(_all); _k++) {
        if (_all[_k] != _skip && map_mod_valid(_all[_k], _room)) array_push(_ok, _all[_k]);
    }
    return _ok[irandom(array_length(_ok) - 1)];   // never empty: "big" and "light" work everywhere
}

/// Can a house in room _room have a twist at all? The four 2.5D houses of the route
/// (not the tutorial, not the mansion: the boss house is always the same).
function map_mod_room_ok(_room) {
    return _room == h_cottage || _room == h_bungalow || _room == h_townhouse || _room == h_apartment;
}

/// Does twist _id work in room _room? (What the house needs for it.)
///   "power"           a fuse box (and not the mansion): the bungalow, the townhouse, the penthouse
///   "trigger"         a camera or a laser: the bungalow, the townhouse and the penthouse
///   "key", "bolts"    a locked door: all four (the cottage and the bungalow have one each)
///   "big", "light"    all four
function map_mod_valid(_id, _room) {
    if (!map_mod_room_ok(_room)) return false;
    switch (_id) {
        case "power":
        case "trigger":
            return _room == h_townhouse || _room == h_apartment || _room == h_bungalow;
        case "big":
        case "light":
        case "key":
        case "bolts":
            return true;
    }
    return false;
}

/// Is twist _id a bane (makes the house harder, pays more)? The others are boons.
function map_mod_is_bane(_id) {
    return _id == "light" || _id == "trigger" || _id == "bolts";
}

/// Does the list of twists _mods (an array of ids) have a bane in it?
function map_mods_bane(_mods) {
    for (var _k = 0; _k < array_length(_mods); _k++) {
        if (map_mod_is_bane(_mods[_k])) return true;
    }
    return false;
}

/// The twists in _value as a new array of ids: "" -> [], "big" -> ["big"],
/// ["key", "bolts"] -> a copy of it. node.modifier and global.house_mod_next are read with this.
function map_mods_of(_value) {
    if (is_array(_value)) {
        var _copy = [];
        for (var _k = 0; _k < array_length(_value); _k++) array_push(_copy, _value[_k]);
        return _copy;
    }
    if (is_string(_value) && _value != "") return [_value];
    return [];
}

/// The old fixed route, only used if map_build could not make a new one.
function map_build_fixed() {
    var _middle = choose(h_townhouse, h_apartment);
    global.map = [
        map_node( 160, 508, "start", noone,     [1, 2]),   // 0
        map_node( 460, 248, "house", tutorial,  [3]),      // 1
        map_node( 460, 764, "house", h_cottage, [4]),      // 2
        map_node( 760, 248, "shop",  noone,     [5]),      // 3
        map_node( 760, 764, "event", noone,     [6]),      // 4
        map_node(1100, 248, "house", _middle,   [7]),      // 5
        map_node(1100, 764, "shop",  noone,     [7]),      // 6
        map_node(1500, 508, "boss",  h_mansion, []),       // 7
    ];
    var _cols = [0, 1, 1, 2, 2, 3, 3, 4];
    for (var _i = 0; _i < 8; _i++) global.map[_i].col = _cols[_i];
    global.map[0].done = true;
}


// ============================================================== the house twists

/// Run by house_start (scr_score) when a house starts: global.house_mods becomes the list of
/// twists of the map stop you came in by ([] when there is none, or the room was started on
/// its own), and the twists that change the house at the start are done here, in this order:
///   "big"   every item and safe is worth 1.5x (before house_start counts the loot)
///   "power" the fuse box is cut, without the click that awake people would hear
///   "key"   one locked door is unlocked (house_mod_spare_key)
///   "bolts" every door still locked gets +1 pin and a bolt (house_mod_deadbolts)
/// "light" is read by stealth_noise (scr_stealth), "trigger" by security_alarm_time and
/// camera_see_rate (scr_security), all with house_mod_is.
/// global.house_mod (the first twist, or "") is only kept for old code: read house_mods.
/// Only in 2.5D houses (the flat rooms have no sleepers or fuse boxes).
function house_mod_start() {
    global.house_mods = [];
    if (variable_global_exists("house_mod_next")) {
        if (style25_active()) global.house_mods = map_mods_of(global.house_mod_next);
        global.house_mod_next = "";   // used up: a restarted room has no twist
    }
    global.house_mod = (array_length(global.house_mods) > 0) ? global.house_mods[0] : "";
    if (house_mod_is("big")) {
        with (o_item) item_value = round(item_value * 1.5);
        with (o_safe) item_value = round(item_value * 1.5);
    }
    if (house_mod_is("power")) {
        with (o_fusebox25) fusebox_cut(true);   // scr_security; quiet: it was cut before you came
    }
    if (house_mod_is("key")) house_mod_spare_key();
    if (house_mod_is("bolts")) house_mod_deadbolts();
}

/// "Spare key": the easiest locked door of the house is unlocked. It stays shut (E opens it
/// with the normal creak) and has no padlock mark any more (door_draw_lock_mark reads locked).
/// The easiest = the fewest pins; a tie goes to the door most to the left, then the highest.
/// Cottage: the bedroom. Townhouse: the bedroom (x 832). Penthouse: the closet (x 560).
function house_mod_spare_key() {
    var _best = noone;
    with (o_door25) {
        if (locked && !is_open) {
            if (_best == noone || house_mod_door_first(id, _best)) _best = id;
        }
    }
    if (_best != noone) _best.locked = false;
}

/// Is door _a picked before door _b by the Spare key? Fewer pins, then smaller door_x1,
/// then smaller door_y1.
function house_mod_door_first(_a, _b) {
    if (_a.pins != _b.pins) return _a.pins < _b.pins;
    if (_a.door_x1 != _b.door_x1) return _a.door_x1 < _b.door_x1;
    return _a.door_y1 < _b.door_y1;
}

/// "Deadbolts": every door that is still locked gets one more pin to pick and a bolt: the
/// first kick only knocks the bolt off (door_kick_try in scr_doors), the second one opens it.
function house_mod_deadbolts() {
    with (o_door25) {
        if (locked && !is_open) {
            pins += 1;
            bolt = 1;
        }
    }
}

/// Does the house being robbed have twist _mod? ("power", "big", "key", "light", "trigger", "bolts")
function house_mod_is(_mod) {
    if (!variable_global_exists("house_mods")) return false;
    return array_contains(global.house_mods, _mod);
}

/// The name of a twist, as shown on the map and under the house's name when it starts.
function map_mod_title(_mod) {
    switch (_mod) {
        case "power": return "Power cut";
        case "big":   return "Big score";
        case "key":   return "Spare key";
        case "light": return "Light sleepers";
        case "trigger": return "Hair trigger";
        case "bolts": return "Deadbolts";
        case "insider": return "Inside man";   // only bought on the CASE THE MANSION panel (scr_run)
    }
    return "";
}

/// One line about what a twist does. _alarm_s: the Hair trigger's alarm seconds to show. Left out
/// (-1): inside a house, that house's real alarm (security_alarm_time); elsewhere (the route map),
/// a trigger house's alarm at this run's notoriety (5 s from N3 on). The Mansion's floor
/// (NOTORIETY_ALARM_FLOOR) needs the caller: pass notoriety_alarm_time(notoriety(), true, true).
function map_mod_text(_mod, _alarm_s = -1) {
    if (_alarm_s < 0) {
        if (house_is_room(room)) _alarm_s = security_alarm_time();
        else _alarm_s = notoriety_alarm_time(notoriety(), true, false);
    }
    switch (_mod) {
        case "power": return "Fuse already off: cameras and lasers dead, darker";
        case "big":   return "Everything here is worth 1.5x";
        case "key":   return "One locked door was left open";
        case "light": return "Sleepers hear you from 1.5x as far";
        case "trigger": return "Alarm gives " + string(_alarm_s) + " s; cameras spot you "
            + string(round((TWIST_TRIGGER_SEE - 1) * 100)) + "% faster";
        case "bolts": return "Locked doors: +1 pin, kicks need 2 hits";
        case "insider":
            // At N5 the Mansion also has the Hair trigger, whose line already counts these seconds
            if (house_is_room(room) && house_mod_is("trigger")) {
                return "Alarm gives " + string(INTEL_INSIDER_TIME) + " s more (in the "
                    + string(security_alarm_time()) + " s above)";
            }
            return "Alarm gives " + string(INTEL_INSIDER_TIME) + " s more";
    }
    return "";
}


// ============================================================== what the map shows

/// How a stop is shown: "current" (you are here), "go" (you can go there), "done" (visited)
/// or "locked" (not reachable yet).
function map_node_state(_i) {
    if (_i == global.run.node) return "current";
    if (map_can_go(_i)) return "go";
    if (global.map[_i].done) return "done";
    return "locked";
}

/// The name under a stop: the house's title, or what the stop is.
function map_node_name(_node) {
    switch (_node.kind) {
        case "start": return "Hideout";
        case "shop":  return "Shop";
        case "den":   return "Dice Den";
        case "event": return "???";
    }
    if (_node.rm == tutorial) return "Tutorial";
    return house_title(_node.rm);
}

/// Are the twists of node _i shown (it has at least one)? Always for the stops you can go to and where you are;
/// for all of them once the shop's Town map was bought (global.run.scouted).
/// The mansion's twist (only ever the N5 Hair trigger, map_roll_mods) is always shown: the
/// player chose it on the planning board. So are the Big Fish's (the fork must be readable).
function map_mod_shown(_i) {
    if (array_length(map_mods_of(global.map[_i].modifier)) == 0) return false;
    if (map_is_big_fish(global.map[_i])) return true;   // the Big Fish's twists: always shown
    if (global.run.scouted) return true;
    if (global.map[_i].kind == "boss") return true;
    var _state = map_node_state(_i);
    return _state == "go" || _state == "current";
}


// ============================================================== painting: the pen

/// Every map drawing goes through map_box: a box in ART pixels (x2 / y2 not included),
/// drawn global.map_pen_scale times as big (1 into the map surface, 4 on the GUI).
/// global.map_pen_dim darkens the colour (stops not reachable yet: 0.4), global.map_pen_flat
/// draws everything in one colour (-1 = off; the hover outline), global.map_pen_lift moves it up.
function map_pen_reset(_scale) {
    global.map_pen_scale = _scale;
    global.map_pen_dim = 0;
    global.map_pen_flat = -1;
    global.map_pen_lift = 0;
}

function map_box(_x1, _y1, _x2, _y2, _col) {
    var _s = global.map_pen_scale;
    if (global.map_pen_flat != -1) {
        _col = global.map_pen_flat;
    } else if (global.map_pen_dim > 0) {
        _col = merge_colour(_col, c_black, global.map_pen_dim);
    }
    var _lift = global.map_pen_lift;
    draw_box(_x1 * _s, (_y1 - _lift) * _s, _x2 * _s, (_y2 - _lift) * _s, _col, 1);
}

/// A box with a 1 art px INK outline.
function map_box_framed(_x1, _y1, _x2, _y2, _col) {
    map_box(_x1, _y1, _x2, _y2, MAP_INK);
    map_box(_x1 + 1, _y1 + 1, _x2 - 1, _y2 - 1, _col);
}


// ============================================================== painting: the still map

/// Paints the whole still map into a new 480x270 surface and returns it. Run by o_map's
/// Draw GUI when it has no surface (the first frame, or the surface was lost).
/// The random trees use the run's map_seed, so the picture is the same every time.
function map_paint_surface() {
    var _surf = surface_create(MAP_ART_W, MAP_ART_H);
    surface_set_target(_surf);
    draw_clear(MAP_GROUND);
    map_pen_reset(1);
    random_set_seed(global.run.map_seed);
    map_paint_ground();
    map_paint_roads();
    map_paint_trees();
    map_paint_lamps(map_lamp_spots());
    for (var _i = 0; _i < map_count(); _i++) {
        map_icon_draw(global.map[_i], map_node_state(_i));
    }
    randomize();   // back to real random numbers
    surface_reset_target();
    return _surf;
}

/// Snowy ground at night: drifts and bare dark patches from three sine waves (in 2x2 art px
/// blocks, joined into runs of one colour per row), and a few sparkles.
function map_paint_ground() {
    for (var _y = 0; _y < MAP_ART_H; _y += 2) {
        var _run_x = 0;
        var _run_col = map_ground_colour(0, _y);
        for (var _x = 2; _x <= MAP_ART_W; _x += 2) {
            var _col = (_x < MAP_ART_W) ? map_ground_colour(_x, _y) : -1;
            if (_col != _run_col) {
                map_box(_run_x, _y, _x, _y + 2, _run_col);
                _run_x = _x;
                _run_col = _col;
            }
        }
    }
    repeat (1900) {
        var _sx = irandom(MAP_ART_W - 1);
        var _sy = irandom(MAP_ART_H - 1);
        map_box(_sx, _sy, _sx + 1, _sy + 1, MAP_SPARKLE);
    }
}

/// The ground colour at art px (_x, _y).
function map_ground_colour(_x, _y) {
    var _n = (sin(_x * 0.07 + _y * 0.03) + sin(_x * 0.023 - _y * 0.09) + sin((_x + _y) * 0.05)) / 3;
    if (_n < -0.72) return MAP_BARE;
    if (_n > 0.25) return MAP_DRIFT;
    return MAP_GROUND;
}

/// The road pieces of the map in art px: for every road A -> B an L-shaped street, horizontal
/// from A to halfway, down or up to B's row, horizontal to B. Returns [[x1, y1, x2, y2], ...]
/// (a piece of a straight road can be empty: x1 == x2 and y1 == y2).
function map_road_pieces() {
    var _out = [];
    for (var _i = 0; _i < map_count(); _i++) {
        var _a = global.map[_i];
        for (var _k = 0; _k < array_length(_a.next); _k++) {
            var _b = global.map[_a.next[_k]];
            var _ax = _a.x div 4;
            var _ay = _a.y div 4;
            var _bx = _b.x div 4;
            var _by = _b.y div 4;
            var _mx = (_ax + _bx) div 2;
            array_push(_out, [_ax, _ay, _mx, _ay], [_mx, _ay, _mx, _by], [_mx, _by, _bx, _by]);
        }
    }
    return _out;
}

/// Roads 7 art px wide with a dark edge and two tyre tracks, then footprints on the roads
/// already walked (global.run.trail).
function map_paint_roads() {
    var _pieces = map_road_pieces();
    for (var _pass = 0; _pass < 3; _pass++) {   // all edges, then all roads, then all tracks
        for (var _i = 0; _i < array_length(_pieces); _i++) {
            var _p = _pieces[_i];
            var _lx = min(_p[0], _p[2]);
            var _ly = min(_p[1], _p[3]);
            var _hx = max(_p[0], _p[2]);
            var _hy = max(_p[1], _p[3]);
            if (_pass == 0) map_box(_lx - 4, _ly - 4, _hx + 5, _hy + 5, MAP_ROAD_EDGE);
            if (_pass == 1) map_box(_lx - 3, _ly - 3, _hx + 4, _hy + 4, MAP_ROAD);
            if (_pass == 2) {
                if (_ly == _hy) {
                    map_box(_lx, _ly - 2, _hx + 1, _ly - 1, MAP_TRACK);
                    map_box(_lx, _ly + 2, _hx + 1, _ly + 3, MAP_TRACK);
                } else {
                    map_box(_lx - 2, _ly, _lx - 1, _hy + 1, MAP_TRACK);
                    map_box(_lx + 2, _ly, _lx + 3, _hy + 1, MAP_TRACK);
                }
            }
        }
    }
    for (var _i = 0; _i < array_length(global.run.trail); _i++) {
        map_paint_steps(global.run.trail[_i][0], global.run.trail[_i][1]);
    }
}

/// Footprints along the road from node _from to node _to: a dot every 4 art px, left and right
/// of the middle of the road in turn.
function map_paint_steps(_from, _to) {
    var _a = global.map[_from];
    var _b = global.map[_to];
    var _ax = _a.x div 4;
    var _ay = _a.y div 4;
    var _bx = _b.x div 4;
    var _by = _b.y div 4;
    var _mx = (_ax + _bx) div 2;
    var _pieces = [[_ax, _ay, _mx, _ay], [_mx, _ay, _mx, _by], [_mx, _by, _bx, _by]];
    var _k = 0;
    for (var _i = 0; _i < 3; _i++) {
        var _p = _pieces[_i];
        var _n = max(abs(_p[2] - _p[0]), abs(_p[3] - _p[1]));
        var _sx = sign(_p[2] - _p[0]);
        var _sy = sign(_p[3] - _p[1]);
        for (var _t = 0; _t < _n; _t += 4) {
            var _side = (_k mod 2 == 1) ? 1 : -1;
            _k += 1;
            var _px = _p[0] + _sx * _t;
            var _py = _p[1] + _sy * _t;
            if (_p[1] == _p[3]) {
                map_box(_px, _py + _side, _px + 1, _py + _side + 1, MAP_STEP);
            } else {
                map_box(_px + _side, _py, _px + _side + 1, _py + 1, MAP_STEP);
            }
        }
    }
}

/// Is art px (_x, _y) within _gap art px of a road (the road is 4 px wide each side)?
function map_near_road(_pieces, _x, _y, _gap) {
    for (var _i = 0; _i < array_length(_pieces); _i++) {
        var _p = _pieces[_i];
        var _d = _gap + 4;
        if (_x >= min(_p[0], _p[2]) - _d && _x <= max(_p[0], _p[2]) + _d
            && _y >= min(_p[1], _p[3]) - _d && _y <= max(_p[1], _p[3]) + _d) return true;
    }
    return false;
}

/// Is art px (_x, _y) where a stop's icon or label is (24 x 22 art px around it)?
function map_near_node(_x, _y) {
    for (var _i = 0; _i < map_count(); _i++) {
        var _node = global.map[_i];
        if (abs(_x - _node.x div 4) < 24 && abs(_y - _node.y div 4) < 22) return true;
    }
    return false;
}

/// Up to 140 pines in the empty snow, never on a road or a stop, painted from the top down
/// (so a lower tree covers the one behind it).
function map_paint_trees() {
    var _pieces = map_road_pieces();
    var _trees = [];
    repeat (140) {
        var _x = irandom_range(4, 472);
        var _y = irandom_range(24, 254);
        if (map_near_node(_x, _y + 6)) continue;
        if (map_near_road(_pieces, _x, _y + 6, 6)) continue;
        if (map_near_road(_pieces, _x, _y + 12, 2)) continue;
        array_push(_trees, [_x, _y]);
    }
    array_sort(_trees, function(_a, _b) { return _a[1] - _b[1]; });
    for (var _i = 0; _i < array_length(_trees); _i++) map_paint_tree(_trees[_i][0], _trees[_i][1]);
}

/// A 9 x 13 art px pine: 5 tiers, snow on the left tip of each, a trunk. (_x, _y) = its top.
function map_paint_tree(_x, _y) {
    var _pine = make_color_rgb(24, 48, 37);
    var _pine_lo = make_color_rgb(16, 32, 25);
    var _snow = make_color_rgb(138, 131, 150);
    for (var _t = 0; _t < 5; _t++) {
        map_box(_x - _t, _y + 2 * _t, _x + _t + 1, _y + 2 * _t + 1, _pine_lo);
        map_box(_x - _t, _y + 2 * _t + 1, _x + _t + 1, _y + 2 * _t + 2, _pine);
        map_box(_x - _t, _y + 2 * _t, _x - _t + 1, _y + 2 * _t + 1, _snow);
    }
    map_box(_x, _y + 10, _x + 1, _y + 13, make_color_rgb(42, 28, 22));
}

/// Where the street lamps stand (art px, the foot of the post): one every 110 art px along
/// the roads, on alternate sides, never on a stop. The same every time for the same map.
function map_lamp_spots() {
    var _all = map_road_pieces();
    var _pieces = [];   // each road piece once (roads out of one stop share their first piece)
    for (var _i = 0; _i < array_length(_all); _i++) {
        var _p = _all[_i];
        if (_p[0] == _p[2] && _p[1] == _p[3]) continue;
        var _seen = false;
        for (var _k = 0; _k < array_length(_pieces); _k++) {
            var _q = _pieces[_k];
            if (_q[0] == _p[0] && _q[1] == _p[1] && _q[2] == _p[2] && _q[3] == _p[3]) _seen = true;
        }
        if (!_seen) array_push(_pieces, _p);
    }
    var _out = [];
    var _side = 1;
    var _walked = 55;
    for (var _i = 0; _i < array_length(_pieces); _i++) {
        var _p = _pieces[_i];
        var _n = abs(_p[2] - _p[0]) + abs(_p[3] - _p[1]);
        var _sx = sign(_p[2] - _p[0]);
        var _sy = sign(_p[3] - _p[1]);
        for (var _t = 0; _t < _n; _t++) {
            _walked += 1;
            if (_walked < 110) continue;
            var _px = _p[0] + _sx * _t;
            var _py = _p[1] + _sy * _t;
            var _lx = _px + _side * 7;
            var _ly = _py + 4;
            if (_p[1] == _p[3]) {
                _lx = _px;
                _ly = _py + _side * 6 + ((_side > 0) ? 8 : 0);
            }
            if (!map_near_node(_lx, _ly)) {
                array_push(_out, [_lx, _ly]);
                _walked = 0;
                _side = -_side;
            }
        }
    }
    return _out;
}

/// Lamp posts: a 1 x 8 post with a bulb on top (its glow is drawn every frame by o_map).
function map_paint_lamps(_lamps) {
    for (var _i = 0; _i < array_length(_lamps); _i++) {
        var _x = _lamps[_i][0];
        var _y = _lamps[_i][1];
        map_box(_x, _y - 8, _x + 1, _y, make_color_rgb(34, 28, 32));
        map_box(_x, _y - 9, _x + 1, _y - 8, make_color_rgb(255, 225, 167));
    }
}


// ============================================================== painting: the stops

/// Which picture a stop gets: "start", "boss", "shop", "den", "event", "town" (townhouse),
/// "tower" (penthouse), "bung" (bungalow: low and wide) or "easy" (cottage / tutorial).
function map_icon_kind(_node) {
    if (_node.kind != "house") return _node.kind;
    if (_node.rm == h_townhouse) return "town";
    if (_node.rm == h_apartment) return "tower";
    if (_node.rm == h_bungalow) return "bung";
    return "easy";
}

/// A stop's building size and colours (by map_icon_kind): walls w x h art px, roof height,
/// wall and roof colour. Used by map_icon_draw, map_icon_windows and map_hit. The bungalow is
/// low and wide: its small roof_h makes map_icon_roof draw a low roof.
function map_icon_look(_kind) {
    var _look = { w: 20, h: 11, roof_h: 7, wall: make_color_rgb(106, 72, 52), roof: make_color_rgb(58, 34, 34) };
    switch (_kind) {
        case "start": _look = { w: 22, h: 12, roof_h: 7,  wall: make_color_rgb(90, 58, 46), roof: make_color_rgb(42, 32, 48) }; break;
        case "town":  _look = { w: 30, h: 14, roof_h: 10, wall: make_color_rgb(90, 58, 46), roof: make_color_rgb(42, 32, 48) }; break;
        case "tower": _look = { w: 18, h: 20, roof_h: 4,  wall: make_color_rgb(78, 68, 80), roof: make_color_rgb(42, 32, 48) }; break;
        case "bung":  _look = { w: 30, h: 9,  roof_h: 5,  wall: make_color_rgb(112, 84, 60), roof: make_color_rgb(52, 38, 40) }; break;
        case "boss":  _look = { w: 44, h: 18, roof_h: 14, wall: make_color_rgb(94, 80, 86), roof: make_color_rgb(34, 26, 38) }; break;
        case "shop":  _look = { w: 22, h: 11, roof_h: 6,  wall: make_color_rgb(62, 74, 90), roof: make_color_rgb(42, 42, 52) }; break;
        case "den":   _look = { w: 18, h: 10, roof_h: 6,  wall: make_color_rgb(58, 48, 40), roof: make_color_rgb(34, 28, 34) }; break;
    }
    return _look;
}

/// The top-left corners (art px) of a stop's 4 x 4 windows: tower 2 x 3, den 1, the others
/// 2 / 3 (townhouse, bungalow) / 5 (mansion) evenly spaced along the wall, leaving the door
/// free. None for the event signpost.
function map_icon_windows(_node) {
    var _kind = map_icon_kind(_node);
    var _list = [];
    if (_kind == "event") return _list;
    var _look = map_icon_look(_kind);
    var _cx = _node.x div 4;
    var _x1 = _cx - _look.w div 2;
    var _ty = _node.y div 4 + 6 - _look.h;
    if (_kind == "tower") {
        for (var _r = 0; _r < 3; _r++) {
            array_push(_list, [_x1 + 3, _ty + 3 + _r * 5]);
            array_push(_list, [_x1 + 11, _ty + 3 + _r * 5]);
        }
    } else if (_kind == "den") {
        array_push(_list, [_x1 + 2, _ty + 3]);
    } else {
        var _count = 2;
        if (_kind == "town" || _kind == "bung") _count = 3;
        if (_kind == "boss") _count = 5;
        var _span = _look.w - 9;
        for (var _k = 0; _k < _count; _k++) {
            var _wx = _x1 + 3 + (_k * _span) div (_count - 1);
            if (abs(_wx + 2 - _cx) < 4) continue;   // leave the door free
            array_push(_list, [_wx, _ty + 3]);
        }
    }
    return _list;
}

/// True if GUI point (_mx, _my) is on stop _i's drawn building (its box, roof and the boss's
/// chimneys included) or its signpost, with a few px of margin. o_map's hover and inspect.
function map_hit(_i, _mx, _my) {
    if (_i < 0 || _i >= map_count()) return false;
    var _node = global.map[_i];
    var _kind = map_icon_kind(_node);
    var _pad = 8;
    var _by = _node.y + 24 + 4;                  // base (node.y/4 + 6 art px) and the shadow line
    var _half = 9 * 4;                           // the event signpost: 14 art px wide, 16 tall
    var _top = _node.y + 24 - 16 * 4;
    if (_kind != "event") {
        var _look = map_icon_look(_kind);
        _half = (_look.w div 2 + 2) * 4;
        _top = _node.y + 24 - (_look.h + _look.roof_h + 1) * 4;
    }
    return (abs(_mx - _node.x) <= _half + _pad && _my >= _top - _pad && _my <= _by + _pad);
}

/// Draws a stop's little building (or the event's signpost), bottom-centre 6 art px below the
/// node. _state: "go" and "current" have lit windows, "done" houses police tape on the door,
/// "locked" is drawn 40% darker. Uses the pen (map_box), so it works in the surface and on the GUI.
function map_icon_draw(_node, _state) {
    var _cx = _node.x div 4;
    var _by = _node.y div 4 + 6;
    var _lit = (_state == "go" || _state == "current");
    var _dim_before = global.map_pen_dim;
    if (_state == "locked") global.map_pen_dim = 0.4;
    var _kind = map_icon_kind(_node);

    if (_kind == "event") {
        map_box_framed(_cx - 1, _by - 14, _cx + 1, _by, make_color_rgb(58, 38, 28));    // post
        map_box_framed(_cx - 7, _by - 16, _cx + 6, _by - 10, make_color_rgb(106, 72, 52)); // board
        map_icon_question(_cx, _by);
        global.map_pen_dim = _dim_before;
        return;
    }

    // Size and colours: walls w x h, roof height, wall colour, roof colour (map_icon_look)
    var _look = map_icon_look(_kind);
    var _w = _look.w;
    var _h = _look.h;
    var _roof_h = _look.roof_h;
    var _wall = _look.wall;
    var _roof = _look.roof;
    var _x1 = _cx - _w div 2;
    var _x2 = _x1 + _w;
    var _ty = _by - _h;

    if (_kind == "boss") {   // two chimneys behind the roof
        map_box_framed(_x1 + 8, _ty - _roof_h + 2, _x1 + 11, _ty - _roof_h + 7, _wall);
        map_box_framed(_x2 - 11, _ty - _roof_h + 2, _x2 - 8, _ty - _roof_h + 7, _wall);
    }
    map_icon_roof(_cx, _ty, _w div 2 + 2, _roof_h, _roof);
    map_box_framed(_x1, _ty, _x2, _by, _wall);
    map_box(_x1 - 2, _by, _x2 + 2, _by + 1, make_color_rgb(14, 11, 14));   // shadow line

    // Windows (map_icon_windows, shared with the glows in map_draw_glows)
    var _wins = map_icon_windows(_node);
    for (var _wi = 0; _wi < array_length(_wins); _wi++) map_icon_window(_wins[_wi][0], _wins[_wi][1], _lit);
    if (_kind == "den") {
        map_box(_x2 - 5, _ty + 2, _x2 - 2, _ty + 5, make_color_rgb(240, 240, 240));   // the die sign
        map_box(_x2 - 4, _ty + 3, _x2 - 3, _ty + 4, MAP_INK);
        map_box(_cx + 3, _by - 6, _cx + 5, _by - 4, make_color_rgb(122, 223, 122));   // green lantern
    }

    if (_kind == "shop") {   // a striped awning
        for (var _k = 0; _k < _w; _k += 2) {
            var _stripe = ((_k div 2) mod 2 == 0) ? make_color_rgb(184, 68, 58) : make_color_rgb(232, 220, 192);
            map_box(_x1 + _k, _ty - 1, _x1 + _k + 2, _ty + 2, _stripe);
        }
    }

    // The door (the hideout: a red door and a garage door)
    if (_kind == "start") {
        map_box_framed(_x2 - 9, _by - 6, _x2 - 1, _by, make_color_rgb(58, 58, 68));
        map_icon_door(_cx - 3, _by, make_color_rgb(160, 47, 42), false);
    } else {
        var _taped = (_state == "done" && (_node.kind == "house" || _node.kind == "boss"));
        map_icon_door(_cx, _by, make_color_rgb(58, 36, 24), _taped);
    }
    global.map_pen_dim = _dim_before;
}

/// A pitched roof standing on the wall top _ty: rows get narrower upwards, an INK outline,
/// and a line of snow down both slopes. _half: half the width at the bottom.
function map_icon_roof(_cx, _ty, _half, _h, _col) {
    var _snow = make_color_rgb(184, 178, 196);
    for (var _r = 0; _r < _h; _r++) {
        var _w = round(_half * (_h - _r) / _h);
        var _y = _ty - 1 - _r;
        map_box(_cx - _w - 1, _y, _cx + _w + 1, _y + 1, MAP_INK);
        if (_w >= 1) {
            map_box(_cx - _w, _y, _cx + _w, _y + 1, _col);
            map_box(_cx - _w, _y, _cx - _w + 1, _y + 1, _snow);
            map_box(_cx + _w - 1, _y, _cx + _w, _y + 1, _snow);
        }
    }
    map_box(_cx - 1, _ty - 1 - _h, _cx + 1, _ty - _h, MAP_INK);
}

/// A 4 x 4 window: warm light when lit, dark glass when not.
function map_icon_window(_x, _y, _lit) {
    map_box_framed(_x, _y, _x + 4, _y + 4, _lit ? MAP_LIT : make_color_rgb(42, 42, 58));
}

/// A 4 x 6 door standing on _by, with a strip of yellow police tape across it once robbed.
function map_icon_door(_cx, _by, _col, _taped) {
    map_box_framed(_cx - 2, _by - 6, _cx + 2, _by, _col);
    if (!_taped) return;
    var _tape = make_color_rgb(232, 200, 74);
    for (var _i = 0; _i < 5; _i++) {
        var _col_i = (_i mod 2 == 0) ? _tape : MAP_INK;
        var _tx = _cx - 3 + _i + ((_i > 2) ? 1 : 0);
        var _ty = _by - 5 + _i div 2;
        map_box(_tx, _ty, _tx + 1, _ty + 1, _col_i);
    }
}

/// The "?" painted on the event's signpost (3 x 5 art px).
function map_icon_question(_cx, _by) {
    var _col = UI_TEXT;
    map_box(_cx - 1, _by - 15, _cx + 1, _by - 14, _col);
    map_box(_cx + 1, _by - 14, _cx + 2, _by - 13, _col);
    map_box(_cx, _by - 13, _cx + 1, _by - 12, _col);
    map_box(_cx, _by - 11, _cx + 1, _by - 10, _col);
}


// ============================================================== drawn every frame (o_map)

/// Soft warm glows (added light): the street lamps, and the lit windows of the stops you can
/// go to and where you are. Uses spr_glow (96 px across). _lamps: map_lamp_spots().
function map_draw_glows(_lamps, _hover) {
    gpu_set_blendmode(bm_add);
    var _lamp_scale = 32 * 4 / 96;   // 32 art px across
    for (var _i = 0; _i < array_length(_lamps); _i++) {
        draw_sprite_ext(spr_glow, 0, _lamps[_i][0] * 4 + 2, (_lamps[_i][1] - 9) * 4 + 2, _lamp_scale, _lamp_scale, 0, MAP_LAMP, 0.30);
    }
    for (var _i = 0; _i < map_count(); _i++) {
        var _state = map_node_state(_i);
        if (_state != "go" && _state != "current") continue;
        if (map_icon_kind(global.map[_i]) == "event") continue;
        var _alpha = (_i == _hover) ? 0.5 : 0.35;
        var _scale = 20 * 4 / 96;    // 20 art px across, one per lit window (ART_DIRECTION 3.1)
        var _wins = map_icon_windows(global.map[_i]);
        for (var _k = 0; _k < array_length(_wins); _k++) {
            draw_sprite_ext(spr_glow, 0, (_wins[_k][0] + 2) * 4, (_wins[_k][1] + 2) * 4, _scale, _scale, 0, MAP_LAMP, _alpha);
        }
    }
    gpu_set_blendmode(bm_normal);
}

/// The stop under the mouse, drawn again 1 art px higher with a light outline round it.
function map_draw_hover_icon(_i) {
    if (_i < 0 || _i >= map_count()) return;
    var _node = global.map[_i];
    map_pen_reset(4);
    global.map_pen_lift = 1;
    global.map_pen_flat = MAP_HOVER;
    var _offsets = [[-4, 0], [4, 0], [0, -4], [0, 4]];   // 1 art px each way (node x/y are GUI px)
    for (var _k = 0; _k < 4; _k++) {
        var _moved = { x: _node.x + _offsets[_k][0], y: _node.y + _offsets[_k][1], kind: _node.kind, rm: _node.rm };
        map_icon_draw(_moved, "go");
    }
    global.map_pen_flat = -1;
    map_icon_draw(_node, "go");
    map_pen_reset(1);
}

/// A gold ring (an ellipse 34 x 10 art px) around the foot of a stop you can go to: pulsing,
/// or solid and 2 art px thick under the mouse. The part behind the building is not drawn.
function map_draw_ring(_i, _hover) {
    var _node = global.map[_i];
    var _cx = _node.x div 4;
    var _cy = _node.y div 4 + 7;
    var _alpha = 0.6 + 0.4 * sin(current_time / 250);
    var _thick = 1;
    if (_hover) {
        _alpha = 1;
        _thick = 2;
    }
    for (var _t = 0; _t < _thick; _t++) {
        for (var _a = 0; _a < 360; _a += 3) {
            var _px = round(_cx + (17 - _t) * dcos(_a));
            var _py = round(_cy + (5 - _t) * dsin(_a));
            if (_py < _cy - 1 && abs(_px - _cx) <= 12 - 4 * _t) continue;   // behind the house
            draw_box(_px * 4, _py * 4, _px * 4 + 4, _py * 4 + 4, HUD_GOLD, _alpha);
        }
    }
}

/// The name of every stop on a small panel under it (gold border under the mouse), with one
/// diamond per twist when its twists are shown (18 px each): gold for a boon, red for a bane,
/// and after them a small gold crate when the house carries a Fence Order (always shown, 24 px).
/// Green where you are, white where you can go, grey otherwise.
/// The Big Fish shows its two diamonds (always shown, map_mod_shown) and after them a gold fish
/// (16 px, map_draw_fish), before the order crate; its label sits a quarter of its glyph width
/// left of the stop so it keeps clear of both neighbouring columns. A robbed stop (the trophy trail,
/// map_node_rank) shows only its rank letter (30 px, in its rank colour) and, if it was the Big
/// Fish, the fish: bright when landed at rank C or better, dimmed at rank D (also while it is the
/// current stop, right after the house). Its twists and order are spent, so they go. Labels with a fish or a rank leave out
/// "The " ("Penthouse"): the labels of two stops in a row must not run into each other
/// (tools/render_map.py --test checks it).
/// The Mansion, until it is robbed, shows the intel you hold as 3 pips after its name (gold:
/// held, dim: empty; MAP_PIPS_W px more on its label, mirrored in tools/render_map.py).
function map_draw_labels(_hover) {
    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    for (var _i = 0; _i < map_count(); _i++) {
        var _node = global.map[_i];
        var _state = map_node_state(_i);
        var _text = map_node_name(_node);
        var _col = UI_TEXT_DIM;
        if (_state == "go") _col = UI_TEXT;
        if (_state == "current") _col = UI_GREEN;
        var _fish = map_is_big_fish(_node);
        var _rank = map_node_rank(_i);
        var _mods = map_mod_shown(_i) ? map_mods_of(_node.modifier) : [];
        var _order = map_order_of(_node);
        if (_rank != "") {                 // robbed: only the trophy is left
            _mods = [];
            _order = "";
        }
        if ((_fish || _rank != "") && string_copy(_text, 1, 4) == "The ") _text = string_delete(_text, 1, 4);
        var _w = ui_text_width(_text, 26);
        var _extra = 18 * array_length(_mods);
        if (_fish) _extra += 16;          // room for the fish
        if (_order != "") _extra += 24;   // room for the order crate
        if (_rank != "") _extra += 30;    // room for the rank letter
        // The Mansion (not robbed yet): 3 intel pips after the name (Case the Mansion, scr_run)
        var _pips = (_node.kind == "boss" && _rank == "");
        if (_pips) _extra += MAP_PIPS_W;
        // a Big Fish label moves a quarter of its glyphs to the left, so it reaches less far into
        // the next column's label (half would hit the column before it; render_map.py --test)
        var _cx = _node.x - (_fish ? round(_extra / 4) : 0);
        var _x1 = _cx - _w * 0.5 - 14;
        var _x2 = _cx + _w * 0.5 + 14 + _extra;
        var _y = _node.y + 56 + 14;   // 14 art px below the node, middle of the panel
        draw_panel_ui(_x1, _y - 18, _x2, _y + 18, 1, (_i == _hover) ? HUD_GOLD : UI_BORDER);
        ui_text(_x1 + 14, _y, _text, 26, _col, 1);
        for (var _k = 0; _k < array_length(_mods); _k++) {
            var _dcol = map_mod_is_bane(_mods[_k]) ? TWIST_BANE_COLOUR : HUD_GOLD;
            map_draw_diamond(_cx + _w * 0.5 + 16 + _k * 18, _y, _dcol);
        }
        // dimmed like the name on stops you can no longer go to
        var _dim = (_state == "locked" || _state == "done") ? 0.4 : 0;
        var _gx = _cx + _w * 0.5 + array_length(_mods) * 18;   // where the glyphs go on
        if (_fish) {
            var _fish_dim = _dim;
            if (_rank == "D") _fish_dim = max(_dim, 0.4);     // missed: dimmed, even as the current stop
            else if (_rank != "") _fish_dim = 0;               // landed (rank C or better): bright
            map_draw_fish(_gx + 16, _y, _fish_dim);
            _gx += 16;
        }
        if (_order != "") {
            map_draw_order_glyph(_gx + 20, _y, _dim);
            _gx += 24;
        }
        if (_pips) intel_draw_pips(_gx + 10 + 16, _y, intel_count(), INTEL_MAX, 8, 1);   // 32 px strip, 10 px after the glyphs
        if (_rank != "") {
            draw_set_halign(fa_center);
            ui_text(_x2 - 20, _y, _rank, 26, results_rank_colour(_rank), 1);
            draw_set_halign(fa_left);
        }
    }
}

/// The rank letter a robbed stop _i got ("S" ... "D"), or "" when it was not rated in this run.
/// Read from global.run.log (house_rate pushes { node, rank } per rated house); the last wins.
function map_node_rank(_i) {
    if (!variable_struct_exists(global.run, "log")) return "";
    var _log = global.run.log;
    var _rank = "";
    for (var _k = 0; _k < array_length(_log); _k++) {
        if (_log[_k].node == _i) _rank = _log[_k].rank;
    }
    return _rank;
}

/// The gold Big Fish on a map label: 16 x 10 GUI px of 2 px squares (like map_draw_diamond),
/// centred on (_x, _y): a 3-row body with a round nose to the right, a 2-px tail fork to the
/// left and one MAP_INK eye. _dim > 0 draws it see-through (alpha 1 - _dim; 0.4 on stops you
/// can no longer go to, like the order crate).
function map_draw_fish(_x, _y, _dim = 0) {
    var _a = 1 - _dim;
    var _l = round(_x) - 8;   // the 8 x 5 grid of 2 px squares
    var _t = round(_y) - 5;
    draw_box(_l, _t, _l + 2, _t + 2, BIGFISH_GOLD, _a);                  // tail, top tip
    draw_box(_l, _t + 8, _l + 2, _t + 10, BIGFISH_GOLD, _a);             // tail, bottom tip
    draw_box(_l + 2, _t + 2, _l + 4, _t + 4, BIGFISH_GOLD, _a);          // tail fork, top
    draw_box(_l + 2, _t + 6, _l + 4, _t + 8, BIGFISH_GOLD, _a);          // tail fork, bottom
    draw_box(_l + 4, _t + 4, _l + 6, _t + 6, BIGFISH_GOLD, _a);          // where the tail joins
    draw_box(_l + 6, _t + 2, _l + 14, _t + 8, BIGFISH_GOLD, _a);         // body: 3 rows
    draw_box(_l + 14, _t + 4, _l + 16, _t + 6, BIGFISH_GOLD, _a);        // the nose
    draw_box(_l + 10, _t + 2, _l + 12, _t + 4, MAP_INK, _a);             // the eye
}

/// A small diamond: "this house has a twist" (gold: a boon, TWIST_BANE_COLOUR: a bane).
function map_draw_diamond(_x, _y, _col = HUD_GOLD) {
    draw_box(_x - 2, _y - 6, _x + 2, _y + 6, _col, 1);
    draw_box(_x - 6, _y - 2, _x + 6, _y + 2, _col, 1);
    draw_box(_x - 4, _y - 4, _x + 4, _y + 4, _col, 1);
}

/// The twists of the stop under the mouse (_i, any stop) on a panel next to it, if they are
/// shown: one "Title: text" line per twist (a bane's title in red, a boon's in gold), and for
/// a bane house a gold line saying what it pays. A house with a Fence Order adds a gold
/// "ORDER: Necklace  +$450 bounty, +1 REP" line (always shown, so the panel also opens for an
/// order without a twist). The Big Fish starts with a "BIG FISH: what it pays" line (its twists
/// are always shown). The panel grows with its lines and always stays on the 1920x1080 screen
/// (at most 5 lines: fish + 2 twists + Risky + order, 196 px high). A robbed stop (it has a
/// rank in global.run.log) shows no panel: its twists, order and Big Fish payout are spent
/// (matches map_draw_labels, which shows only its rank letter).
/// The Mansion always has a panel (1.1): after its twist (N5), a gold "INTEL 2/3: case the
/// Mansion when you go in" line and a dim line with the CASE THE MANSION card costs (scr_run).
function map_draw_mod_panel(_i) {
    if (_i < 0 || _i >= map_count()) return;
    if (map_node_rank(_i) != "") return;  // robbed: twists, order and the Big Fish payout are spent (matches map_draw_labels)
    var _node = global.map[_i];
    // The Hair trigger's alarm as this stop will really give it (the Mansion keeps its floor)
    var _alarm_s = notoriety_alarm_time(notoriety(), true, _node.rm == h_mansion);
    var _mods = map_mod_shown(_i) ? map_mods_of(_node.modifier) : [];
    var _order = map_order_of(_node);
    var _boss = (_node.kind == "boss");   // the Mansion: always a panel, with the intel lines
    if (array_length(_mods) == 0 && _order == "" && !_boss) return;
    var _intel_text = "INTEL 0/" + string(INTEL_MAX) + ": earn it at rank A/S or with a filled order";
    if (intel_count() > 0) {
        _intel_text = "INTEL " + string(intel_count()) + "/" + string(INTEL_MAX) + ": case the Mansion when you go in";
    }
    var _cards_text = "Floor plan " + string(INTEL_COST_PLAN) + " / Inside man " + string(INTEL_COST_INSIDER)
        + " / Fence on standby " + string(INTEL_COST_FENCE);
    var _fish = map_is_big_fish(_node);
    var _fish_title = "BIG FISH: ";
    var _fish_text = string(BIGFISH_CARDS) + "-card Crew Kit at rank C+, +" + string(BIGFISH_REP) + " REP at B+";
    var _risky = map_mods_bane(_mods);
    var _risky_text = "Risky: +" + string(round(TWIST_BANE_CASH * 100)) + "% cash, +" + string(TWIST_BANE_REP)
        + " REP at rank B or better";
    var _order_title = "ORDER: ";
    var _order_text = _order + "  +" + money_string(map_order_bounty(_node.rm, _order)) + " bounty, +"
        + string(ORDER_REP) + " REP";
    // How wide: the longest line
    var _w = 0;
    if (_fish) _w = ui_text_width(_fish_title, 26) + ui_text_width(_fish_text, 22);
    for (var _k = 0; _k < array_length(_mods); _k++) {
        var _title = map_mod_title(_mods[_k]) + ": ";
        _w = max(_w, ui_text_width(_title, 26) + ui_text_width(map_mod_text(_mods[_k], _alarm_s), 22));
    }
    if (_risky) _w = max(_w, ui_text_width(_risky_text, 22));
    if (_order != "") _w = max(_w, ui_text_width(_order_title, 26) + ui_text_width(_order_text, 22));
    if (_boss) _w = max(_w, ui_text_width(_intel_text, 22), ui_text_width(_cards_text, 22));
    _w += 32;
    var _lines = (_fish ? 1 : 0) + array_length(_mods) + (_risky ? 1 : 0) + ((_order != "") ? 1 : 0) + (_boss ? 2 : 0);
    var _h = 16 + 36 * _lines;
    // Right of the stop; no room there: above it instead; no room above either (a tall panel
    // over the top row would sit on the stop's own house): left of the stop. Then kept on the screen.
    var _x1 = min(_node.x + 100, 1896 - _w);
    var _y1 = _node.y - 40;
    if (_x1 < _node.x + 100) {
        _y1 = _node.y - 70 - _h;
        if (_y1 < 24 && _node.x - 100 - _w >= 24) {
            _x1 = _node.x - 100 - _w;
            _y1 = _node.y - 40;
        }
    }
    _x1 = clamp(_x1, 24, max(24, 1896 - _w));
    _y1 = clamp(_y1, 24, 1056 - _h);
    draw_panel_ui(_x1, _y1, _x1 + _w, _y1 + _h, 1, HUD_GOLD);
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    var _y = _y1 + 26;
    if (_fish) {
        ui_text(_x1 + 16, _y, _fish_title, 26, BIGFISH_GOLD, 1);
        ui_text(_x1 + 16 + ui_text_width(_fish_title, 26), _y + 1, _fish_text, 22, HUD_GOLD, 1);
        _y += 36;
    }
    for (var _k = 0; _k < array_length(_mods); _k++) {
        var _title = map_mod_title(_mods[_k]) + ": ";
        var _col = map_mod_is_bane(_mods[_k]) ? TWIST_BANE_COLOUR : HUD_GOLD;
        ui_text(_x1 + 16, _y, _title, 26, _col, 1);
        ui_text(_x1 + 16 + ui_text_width(_title, 26), _y + 1, map_mod_text(_mods[_k], _alarm_s), 22, UI_TEXT_DIM, 1);
        _y += 36;
    }
    if (_risky) {
        ui_text(_x1 + 16, _y, _risky_text, 22, HUD_GOLD, 1);
        _y += 36;
    }
    if (_order != "") {
        ui_text(_x1 + 16, _y, _order_title, 26, HUD_GOLD, 1);
        ui_text(_x1 + 16 + ui_text_width(_order_title, 26), _y + 1, _order_text, 22, HUD_GOLD, 1);
        _y += 36;
    }
    if (_boss) {
        ui_text(_x1 + 16, _y, _intel_text, 22, HUD_GOLD, 1);
        ui_text(_x1 + 16, _y + 36, _cards_text, 22, UI_TEXT_DIM, 1);
    }
}

/// Falling snow over the map: flakes of 1 art px (4 GUI px). _flakes: o_map's [x, y, speed] list.
function map_draw_snow(_flakes) {
    var _col = make_color_rgb(200, 200, 215);
    for (var _i = 0; _i < array_length(_flakes); _i++) {
        var _fx = floor(_flakes[_i][0]) * 4;
        var _fy = floor(_flakes[_i][1]) * 4;
        draw_box(_fx, _fy, _fx + 4, _fy + 4, _col, 0.5);
    }
}

/// Moves the snow (o_map's Step): one new flake per step at the top, each falling 0.5-1 art px
/// per step and a little sideways; flakes that leave the bottom go away.
function map_snow_step(_flakes) {
    array_push(_flakes, [random(MAP_ART_W), 0, random_range(0.5, 1)]);
    for (var _i = array_length(_flakes) - 1; _i >= 0; _i--) {
        var _f = _flakes[_i];
        _f[@ 1] += _f[2];
        _f[@ 0] += 0.15 * sin((_f[1] + _i) * 0.05);
        if (_f[1] >= MAP_ART_H) array_delete(_flakes, _i, 1);
    }
}

/// Cash, lockpicks and coins (top left), and what to do (bottom left). At notoriety N1+ a small
/// red-bordered chip "N3" sits after the coins, inside the same (wider) panel.
function map_draw_header() {
    var _head = "Cash " + money_string(global.run.cash) + "      Lockpicks " + string(global.run.picks)
        + "      Coins " + string(global.run.coins);
    var _n = notoriety();
    var _chip = "N" + string(_n);
    var _chip_w = (_n > 0) ? ui_text_width(_chip, 26) + 24 : 0;   // the chip, 0 when there is none
    var _head_w = ui_text_width(_head, 34);
    var _x2 = 24 + _head_w + 48;
    if (_n > 0) _x2 += _chip_w + 20;   // 20 px gap before the chip
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_panel_ui(24, 24, _x2, 92, 1, UI_BORDER);
    ui_text(48, 58, _head, 34, UI_TEXT, 1);
    if (_n > 0) {
        var _cx1 = 48 + _head_w + 20;
        draw_panel_ui(_cx1, 38, _cx1 + _chip_w, 78, 1, TWIST_BANE_COLOUR);
        draw_set_halign(fa_center);
        ui_text(_cx1 + _chip_w * 0.5, 58, _chip, 26, TWIST_BANE_COLOUR, 1);
        draw_set_halign(fa_left);
    }

    var _foot = "Click a lit house to go there";
    // The first runs (First Night) also say what the whole run is for.
    if (global.save.runs < TIP_RUNS) _foot = "Goal: reach the Mansion and steal the Diamonds      " + _foot;
    if (global.run.scouted) _foot += "      Town map: every twist is shown";
    draw_panel_ui(24, 1000, 24 + ui_text_width(_foot, 26) + 40, 1056, 1, UI_BORDER);
    ui_text(44, 1028, _foot, 26, UI_TEXT_DIM, 1);
    draw_set_valign(fa_top);
}


// ============================================================== Fence Orders (0.8)
// About half the 2.5D route houses (ORDER_CHANCE) carry an ORDER: the fence wants one named
// item that is already in that house. A gold crate on the map (always shown) and a hover line
// say which one; in the house it glints brighter and sends out gold rings, and a 5th HUD chip
// "OR" fills once you have it. Leaving the house with it pays the bounty (its base value,
// at most ORDER_MAX; Big score does not raise it) and ORDER_REP at any rank (house_rate).
//   node.order is the item's name or "" (read it with map_order_of: old nodes have no field).
//   global.house_order_next: the order of the stop you are going to (map_enter, scr_run).
//   global.house.order / order_bounty / inv_start: set by house_order_start (house_start).
// tools/render_map.py has a copy of the tables and checks them against the room generators.

/// The items a Fence Order can ask for in room _room: an array of { name, value, weight }.
/// Only items the room generators (tools/rooms/*.py) really place there, with their base value.
/// Things next to a sleeper are asked for twice as often. Any other room: [] (no orders).
function map_order_items(_room) {
    switch (_room) {
        case h_cottage:
            return [
                { name: "Watch",    value: 400, weight: 2 },   // next to the sleeper
                { name: "Laptop",   value: 600, weight: 1 },
                { name: "Necklace", value: 250, weight: 1 },
            ];
        case h_bungalow:
            return [
                { name: "Necklace",   value: 350, weight: 2 },   // next to the sleeper
                { name: "TV",         value: 300, weight: 1 },
                { name: "Silverware", value: 300, weight: 1 },
                { name: "Jewels",     value: 900, weight: 1 },   // in the safe
            ];
        case h_townhouse:
            return [
                { name: "Necklace",   value: 450,  weight: 2 },   // next to the sleeper
                { name: "Laptop",     value: 700,  weight: 1 },
                { name: "Camera",     value: 250,  weight: 1 },
                { name: "Gold coins", value: 1800, weight: 1 },   // in the safe
            ];
        case h_apartment:
            return [
                { name: "Watch",      value: 450,  weight: 2 },   // next to the sleeper
                { name: "Necklace",   value: 500,  weight: 1 },
                { name: "Earrings",   value: 250,  weight: 1 },
                { name: "Tablet",     value: 300,  weight: 1 },
                { name: "Cash stash", value: 2000, weight: 1 },   // in the safe
            ];
    }
    return [];
}

/// Run by map_try_build right after map_roll_mods: every house stop whose room has order items
/// gets an order (a weighted pick) with chance ORDER_CHANCE, the others get "".
/// The tutorial and the mansion have no items in map_order_items, so never an order.
function map_roll_orders() {
    for (var _i = 0; _i < map_count(); _i++) {
        var _node = global.map[_i];
        _node.order = "";
        if (_node.kind != "house") continue;
        var _items = map_order_items(_node.rm);
        if (array_length(_items) == 0) continue;
        if (random(1) >= ORDER_CHANCE) continue;
        var _total = 0;
        for (var _k = 0; _k < array_length(_items); _k++) _total += _items[_k].weight;
        var _r = random(_total);
        for (var _k = 0; _k < array_length(_items); _k++) {
            _r -= _items[_k].weight;
            if (_r < 0 || _k == array_length(_items) - 1) {
                _node.order = _items[_k].name;
                break;
            }
        }
    }
}

/// The Fence Order of map stop _node: the item's name, or "" (also for a node without the field).
function map_order_of(_node) {
    if (!is_struct(_node)) return "";
    if (!variable_struct_exists(_node, "order")) return "";
    var _order = variable_struct_get(_node, "order");
    if (!is_string(_order)) return "";
    return _order;
}

/// What filling order _name in room _room pays: the item's base value, at most ORDER_MAX.
/// 0 when the room has no such order item.
function map_order_bounty(_room, _name) {
    var _items = map_order_items(_room);
    for (var _k = 0; _k < array_length(_items); _k++) {
        if (_items[_k].name == _name) return min(ORDER_MAX, _items[_k].value);
    }
    return 0;
}

/// Run by house_start (scr_score) right after house_mod_start: the house takes the order of the
/// map stop you came in by (global.house_order_next, set by map_enter) and uses it up, like the
/// twist. "" outside the 2.5D houses, or when the room has no such item. Also remembers how
/// many things were in the bag already (inv_start): only what is picked up from here on counts.
function house_order_start() {
    if (!variable_global_exists("house_order_next")) global.house_order_next = "";
    var _order = "";
    if (style25_active() && is_string(global.house_order_next)) _order = global.house_order_next;
    global.house_order_next = "";   // used up: a restarted room has no order
    var _bounty = map_order_bounty(room, _order);
    if (_bounty <= 0) _order = "";   // not an order item of this room
    global.house.order = _order;
    global.house.order_bounty = _bounty;
    global.house.inv_start = array_length(global.inventory);
}

/// The Fence Order of the house being robbed ("" = none, or no house).
function house_order_name() {
    if (!house_active()) return "";
    if (!variable_struct_exists(global.house, "order")) return "";
    return global.house.order;
}

/// Is the house's order filled: is an item with the order's name in the bag, picked up in this
/// house (global.inventory from inv_start on)? A safe's loot drops as an o_item with the same
/// name (lock_open in scr_doors), so ordered safes count too.
function house_order_filled() {
    var _order = house_order_name();
    if (_order == "") return false;
    for (var _i = global.house.inv_start; _i < array_length(global.inventory); _i++) {
        if (global.inventory[_i].item_name == _order) return true;
    }
    return false;
}

/// A gold ring, 2 px thick and snapped to whole art pixels (S25), that grows from radius _r0
/// to _r0 + 24 and fades over 20 frames, once every ORDER_GLINT_EVERY frames (the game clock,
/// global.time_frames). Drawn round the ordered item (loot25_draw_glint) and its safe (o_safe).
function house_order_ring(_x, _y, _r0) {
    if (!variable_global_exists("time_frames")) return;
    var _t = global.time_frames mod ORDER_GLINT_EVERY;
    if (_t >= 20) return;
    var _k = _t / 20;
    var _r = _r0 + 24 * _k;
    var _alpha = 0.9 * (1 - _k);
    var _steps = max(16, round(_r * 2 * pi / S25));   // about one box per art pixel round the ring
    for (var _a = 0; _a < _steps; _a++) {
        var _ang = 360 * _a / _steps;
        var _px = round((_x + _r * dcos(_ang)) / S25) * S25;
        var _py = round((_y - _r * dsin(_ang)) / S25) * S25;
        draw_box(_px - 1, _py - 1, _px + 1, _py + 1, HUD_GOLD, _alpha);
    }
}

/// The small gold crate on a map label: "this house has a Fence Order". A 5 x 4 art px box with
/// a 1 px darker lid line, centred near (_x, _y) in GUI px, drawn 4x with map_box.
/// _dim darkens it (0.4 for stops you can no longer go to, like their names).
function map_draw_order_glyph(_x, _y, _dim = 0) {
    map_pen_reset(4);
    global.map_pen_dim = _dim;
    var _ax = round(_x / 4) - 2;   // art px: 5 wide (_ax .. _ax + 5), 4 high
    var _ay = round(_y / 4) - 2;
    var _lid = merge_colour(HUD_GOLD, MAP_INK, 0.45);
    map_box(_ax, _ay, _ax + 5, _ay + 4, HUD_GOLD);
    map_box(_ax, _ay + 1, _ax + 5, _ay + 2, _lid);          // the lid line
    map_pen_reset(1);
}
