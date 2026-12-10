/// scr_stealth - sneaking, noise, people who see and hear, the eye meter and BUSTED.
///
/// Only 2.5D rooms (rooms with an o_world25) use any of this. o_world25 creates the
/// controller o_stealth25 by itself, so flat rooms are untouched.
///
/// How it plays:
///   - Walking makes a footstep sound every STEALTH_STEP_EVERY frames. Hold Shift to sneak:
///     half speed, no sound at all.
///   - People (o_npc25) hear sounds. Sleepers wake up when their "?" is full. People who are
///     awake turn round to look where a sound came from.
///   - Awake people see in a cone (drawn on the floor). Walls and furniture block their view,
///     darkness and sneaking make you harder to spot, and being close makes it quicker.
///   - The eye meter (top of the screen) fills while anyone sees you and drains slowly when
///     nobody does. Full = BUSTED. Walking into someone who is awake = BUSTED at once.
///   - SEARCHING: when someone who is up hears enough to fill their "?", or loses sight of you
///     after seeing you, they turn towards it, WALK to the spot, look left and right there for
///     SEARCH_LOOK_TIME seconds, then walk back the way they came and carry on with their routine
///     (talkers face their partner again, patrols carry on along their route, sleepers lie down).
///     While searching their cone is a bit wider. They open unlocked doors on the way; locked
///     doors, walls and furniture stop them, and if they are stuck for SEARCH_STUCK_TIME
///     seconds they give up and turn back. When the alarm rings, everyone hunts for you.
///   - HIDING: E next to a wardrobe or tall cabinet (catalog entries with hide = true) climbs in.
///     Hidden, nobody and no camera can see you. E again climbs out. Someone who SAW you climb
///     in comes over, looks around and opens it: BUSTED. Everyone else walks past.
///   - COINS: C throws a coin COIN_RANGE pixels the way you face (it stops at the first wall).
///     Where it lands it makes a noise: people nearby go to look there. COIN_START per house.
///   - KNUCKLE KNOCK: Q next to a wall or shut door knocks on it. Everyone AWAKE within
///     KNOCK_RADIUS (half that through a wall) comes to look where you stood. Sleepers never
///     hear it. Free and unlimited, KNOCK_COOLDOWN frames between knocks, not during the alarm.
///     Hold Q to see the earshot ring and who would come before you let go.
///
/// Angles in GameMaker: 0 = right, 90 = up, 180 = left, 270 = down.

#macro STEALTH_VIEW_RANGE  300    // how far people see, in room pixels
#macro STEALTH_VIEW_HALF   35     // half the width of the vision cone, in degrees
#macro STEALTH_STEP_EVERY  20     // frames between two footsteps when walking normally
#macro STEALTH_STEP_RADIUS 120    // how far a footstep can be heard, in room pixels
#macro STEALTH_STEP_LOUD   0.25   // how much one footstep fills a listener's "?" (1 = full)
#macro STEALTH_DRAIN       0.003  // how fast the eye meter empties per step when nobody sees you
#macro STEALTH_SNEAK_SEE   0.35   // sneaking multiplies the see rate by this (less than 0.5: see stealth_see_rate)
#macro SEARCH_SPEED        1.6    // room pixels per step while walking to a noise (patrols walk 1.2, you 3)
#macro SEARCH_BACK_SPEED   1.2    // room pixels per step while walking back
#macro SEARCH_REACT        0.5    // seconds of turning towards the noise before walking off
#macro SEARCH_LOOK_TIME    3      // seconds of looking around at the spot
#macro SEARCH_LOOK_SWAP    0.75   // seconds per look to one side
#macro SEARCH_LOOK_TURN    55     // degrees they turn left and right while looking around
#macro SEARCH_CHECK_TIME   1      // seconds of opening and looking inside a wardrobe
#macro SEARCH_STUCK_TIME   1      // seconds of being blocked before giving up
#macro SEARCH_GO_MAX       10     // seconds of walking to a spot at most before giving up
#macro SEARCH_ARRIVE       6      // room pixels: this close to the spot counts as there
#macro SEARCH_VIEW_EXTRA   10     // degrees wider cone (each side) while searching
#macro SEARCH_TRAIL_STEP   12     // room pixels between the breadcrumbs of the way back
#macro COIN_START          2      // coins the burglar has at the start of every house
#macro COIN_RANGE          160    // how far a coin flies (room pixels), unless a wall is closer
#macro COIN_FLIGHT         0.45   // seconds a coin is in the air
#macro COIN_NOISE_RADIUS   180    // how far the coin landing is heard
#macro COIN_NOISE_LOUD     1      // full "?" at once: whoever hears it goes to look
#macro COIN_TAP_FRAMES     15     // C held shorter than this (frames, ~0.25 s) is a tap: a quick throw the way you face
#macro COIN_AIM_MIN        48     // shortest aimed throw (room pixels)
#macro COIN_AIM_TIME       0.6    // seconds the aimed distance takes to swing from shortest to longest
#macro COIN_COOLDOWN       10     // frames after a throw before C does anything again
#macro KNOCK_RADIUS        110    // how far a knuckle knock (Q) is heard (room pixels); half that through a wall
#macro KNOCK_LOUD          1      // full "?" at once: whoever is awake and hears it comes to look
#macro KNOCK_COOLDOWN      180    // frames after a knock before Q knocks again (3 s)
#macro KNOCK_REACH         18     // room pixels past the edge of the feet box (the way you face) a wall must be
#macro KNOCK_TAP_FRAMES    COIN_TAP_FRAMES   // Q held shorter than this is a tap; longer shows the preview
#macro KNOCK_LOCK_BLOCK    10     // frames Q does nothing after a lockpick (or the hideout menu) was open
#macro STEALTH_RED         make_color_rgb(235, 64, 52)
#macro STEALTH_ORANGE      make_color_rgb(255, 146, 44)
#macro STEALTH_YELLOW      make_color_rgb(255, 222, 96)
#macro STEALTH_CONE        make_color_rgb(255, 220, 140)   // an awake person's vision cone (ART_DIRECTION.md 3.6)
#macro STEALTH_RING        make_color_rgb(255, 236, 200)   // sound rings on the floor
#macro STEALTH_INK_CHAR    make_color_rgb(35, 26, 33)      // outline of the "!" and "?" (INK_CHAR)
#macro STEALTH_BANG_HI     make_color_rgb(255, 180, 170)   // the highlight pixel of the "!"


// ============================================================== basics

/// True when nothing stealthy should happen: in the hideout, no burglar in the room, the run is
/// over, or the house is finished and its results panel is up (scr_score): nobody can catch you then.
function stealth_paused() {
    if (room == hideout) return true;   // home: nobody to catch you, no eye meter (scr_hideout)
    if (!instance_exists(o_player)) return true;
    if (!variable_global_exists("busted")) return true;
    if (results_open()) return true;
    if (getaway_active()) return true;   // out the door: the world stands still for the getaway beat (scr_run)
    return global.busted || global.escaped;
}

/// "down", "up", "left", "right" -> an angle in degrees.
function stealth_dir_angle(_name) {
    switch (string_lower(string_trim(_name))) {
        case "up":    return 90;
        case "left":  return 180;
        case "right": return 0;
    }
    return 270;   // "down": towards the camera
}

/// Reads a patrol route: "x,y,wait;x,y,wait;..." (room pixels, wait in seconds).
/// Returns an array of { x, y, wait } with wait in frames. The wait may be left out (0).
function stealth_read_route(_text) {
    var _points = [];
    var _parts = string_split(_text, ";", true);
    for (var _i = 0; _i < array_length(_parts); _i++) {
        var _nums = string_split(_parts[_i], ",", true);
        if (array_length(_nums) >= 2) {
            var _wait = 0;
            if (array_length(_nums) >= 3) _wait = real(string_trim(_nums[2]));
            array_push(_points, {
                x: real(string_trim(_nums[0])),
                y: real(string_trim(_nums[1])),
                wait: round(_wait * game_get_speed(gamespeed_fps)),
            });
        }
    }
    return _points;
}


// ============================================================== noise

/// Run by an o_npc25: would it hear a sound made at (_x, _y) that carries _radius room pixels?
/// The same rule stealth_noise uses (it calls this): a wall or shut door on the line halves the
/// reach (unless _through_walls; _ignore is a door that does not count), _awake_only sounds are
/// not heard by sleepers lying down, and with the "Light sleepers" twist sleepers hear 1.5x as far.
/// Also used by the coin aim preview (coin_aim_update), so the marks it shows never lie.
function stealth_npc_would_hear(_x, _y, _radius, _through_walls = false, _ignore = noone, _awake_only = false) {
    var _ex = box_cx();
    var _ey = box_cy();
    var _reach = _radius;
    if (!_through_walls && stealth_wall_on_line(_x, _y, _ex, _ey, _ignore)) _reach *= 0.5;
    if (_awake_only && !stealth_npc_awake()) _reach = 0;   // sleepers do not hear this one
    if (kind == "sleeper" && house_mod_is("light")) _reach *= 1.5;   // "Light sleepers" twist (scr_map)
    return (point_distance(_x, _y, _ex, _ey) < _reach);
}

/// Something made a sound at (_x, _y). Every o_npc25 within _radius hears it and its "?"
/// fills by _loudness (1 = full at once). Sound goes through walls and shut doors, but only
/// half as far - unless _through_walls is true (a door being kicked in: the whole house hears it).
/// _ignore: a shut door that does not muffle this sound (the sound is made at that door itself,
/// e.g. a pick snapping in its lock), or noone.
/// _awake_only: true = only people who are awake hear it (a quiet click), sleepers do not.
/// Nothing in the hideout: nobody lives there to hear it, and no sound ring is shown.
function stealth_noise(_x, _y, _radius, _loudness, _through_walls = false, _ignore = noone, _awake_only = false) {
    if (room == hideout) return;
    with (o_npc25) {
        if (stealth_npc_would_hear(_x, _y, _radius, _through_walls, _ignore, _awake_only)) {
            stealth_npc_hear(_x, _y, _loudness);
        }
    }
    // A faint ring on the floor shows the player how far the sound went.
    with (o_stealth25) array_push(rings, { x: _x, y: _y, radius: _radius, t: 0 });
}

/// Run by o_player every step in a 2.5D room: walking makes a footstep sound every
/// STEALTH_STEP_EVERY frames, sneaking (Shift) makes none. Each footstep also kicks up a
/// little dust puff (style25_dust_add). In the hideout footsteps make no sound (nobody to hear).
/// Floor talk (1.0): how far a walking step carries depends on the floor under the burglar
/// (floor_noise_at below: a rug is quiet, tiles are loud), and so does its pitch. The sound ring
/// stealth_noise leaves on the floor shows that reach. A creaky board (creak_step below) creaks
/// on the step onto it, even when sneaking.
/// Uses: step_noise_t, sneaking (o_player).
function stealth_footsteps() {
    var _moved = (x != xprevious || y != yprevious);
    if (!_moved) return;
    creak_step();   // a step onto a creaky board (only checked while moving)
    step_noise_t += 1;
    if (sneaking) {
        // Sneaking: a very soft step only you can hear, half as often (you are half as fast).
        if (step_noise_t >= 2 * STEALTH_STEP_EVERY) {
            step_noise_t = 0;
            sfx(snd_sneak_step);
        }
        return;
    }
    if (step_noise_t >= STEALTH_STEP_EVERY) {
        step_noise_t = 0;
        style25_dust_add();
        var _f = floor_noise_at(box_cx(), box_cy());
        sfx(snd_step, undefined, undefined, 1, _f.pitch * random_range(0.95, 1.05));
        if (room != hideout) stealth_noise(box_cx(), box_cy(), _f.radius, _f.loud);
    }
}


// ============================================================== floor talk and creaky boards (1.0)
//
// How it plays:
//   - A WALKING footstep carries as far as the floor lets it: a rug or carpet swallows it, wood
//     is the old normal, tiles ring out. The sound ring on the floor (stealth_noise) shows it.
//     Sneaking steps stay silent on every floor.
//   - A creaky board (o_decor25, kind "creak board": a loose plank drawn as a thin seam on a wood
//     floor) creaks LOUDLY on the step onto it - walking or sneaking (sneaking: smaller and
//     quieter, but still heard). Standing on it, or walking along it, creaks only once: the next
//     creak needs a step off and back on. Up close a nail head glints so you can spot it.

#macro FLOOR_CARPET_R      70     // carpet and rugs: how far a walking step is heard (room pixels)
#macro FLOOR_CARPET_LOUD   0.15   //   how much it fills a listener's "?"
#macro FLOOR_CARPET_PITCH  0.85   //   the step sounds lower and softer
#macro FLOOR_WOOD_R        STEALTH_STEP_RADIUS   // wood and light wood: the old footstep (120)
#macro FLOOR_WOOD_LOUD     STEALTH_STEP_LOUD     //   (0.25)
#macro FLOOR_WOOD_PITCH    1
#macro FLOOR_TILE_R        160    // tiles: loud and clacky
#macro FLOOR_TILE_LOUD     0.30
#macro FLOOR_TILE_PITCH    1.2
#macro FLOOR_SNOW_R        100    // snow outside: a muffled crunch
#macro FLOOR_SNOW_LOUD     0.20
#macro FLOOR_SNOW_PITCH    0.8
#macro FLOOR_DIRT_R        110    // frozen dirt (paths, drives)
#macro FLOOR_DIRT_LOUD     0.22
#macro FLOOR_DIRT_PITCH    0.9
#macro CREAK_RADIUS        140    // a creaky board stepped on while walking: how far it is heard
#macro CREAK_LOUD          0.5    //   half a "?" at once
#macro CREAK_RADIUS_SNEAK  100    // ... while sneaking (still heard!)
#macro CREAK_LOUD_SNEAK    0.25
#macro CREAK_PAD           2      // room pixels round a board's art that still count as on it
#macro CREAK_GLINT_DIST    48     // the burglar this close (room pixels): the board's nail glints

/// What kind of floor a floor style name is, tested in the same order as style25_floor_draw
/// (scr_style25): "snow", "dirt", "wood" (also "wood light"), "carpet" (also "pattern"),
/// "tile"; anything else is drawn as plain boards, so it counts as "wood".
function floor_kind_of_style(_style) {
    var _s = string_lower(_style);
    if (string_pos("snow", _s) > 0) return "snow";
    if (string_pos("dirt", _s) > 0) return "dirt";
    if (string_pos("light", _s) > 0) return "wood";
    if (string_pos("wood", _s) > 0) return "wood";
    if (string_pos("carpet", _s) > 0 || string_pos("pattern", _s) > 0) return "carpet";
    if (string_pos("tile", _s) > 0) return "tile";
    return "wood";
}

/// What kind of floor is at the room point (_x, _y): "carpet", "wood", "tile", "snow" or "dirt".
///   1. a rug lying there (an o_decor25 lying flat whose kind starts with "rug") -> "carpet";
///   2. else the o_floor25 there that is drawn on top (the LOWEST depth: indoor 60, dirt 64,
///      snow 65; indoor floors never overlap, tools/reach.py --floor checks it);
///   3. no floor at all -> "wood".
function floor_kind_at(_x, _y) {
    var _rug = false;
    with (o_decor25) {
        if (look.flat && string_pos("rug", string_lower(string_trim(kind))) == 1
            && _x >= art_x1 && _x < art_x2 && _y >= art_y1 && _y < art_y2) _rug = true;
    }
    if (_rug) return "carpet";
    var _style = "";
    var _best = 1000000;
    with (o_floor25) {
        if (depth < _best && _x >= bbox_left && _x < box_x2() && _y >= bbox_top && _y < box_y2()) {
            _best = depth;
            _style = style;
        }
    }
    if (_style == "") return "wood";
    return floor_kind_of_style(_style);
}

/// How a walking footstep at (_x, _y) sounds: { radius (room px), loud (how much it fills a
/// listener's "?"), pitch (of snd_step) } for the floor there (floor_kind_at).
/// ("Light sleepers" still hear it 1.5x as far: stealth_npc_would_hear.)
function floor_noise_at(_x, _y) {
    var _kind = floor_kind_at(_x, _y);
    if (_kind == "carpet") return { radius: FLOOR_CARPET_R, loud: FLOOR_CARPET_LOUD, pitch: FLOOR_CARPET_PITCH };
    if (_kind == "tile") return { radius: FLOOR_TILE_R, loud: FLOOR_TILE_LOUD, pitch: FLOOR_TILE_PITCH };
    if (_kind == "snow") return { radius: FLOOR_SNOW_R, loud: FLOOR_SNOW_LOUD, pitch: FLOOR_SNOW_PITCH };
    if (_kind == "dirt") return { radius: FLOOR_DIRT_R, loud: FLOOR_DIRT_LOUD, pitch: FLOOR_DIRT_PITCH };
    return { radius: FLOOR_WOOD_R, loud: FLOOR_WOOD_LOUD, pitch: FLOOR_WOOD_PITCH };
}

/// The creaky board (an o_decor25 drawn procedurally, look.spr == -3, see style25_catalog) whose
/// art (grown by CREAK_PAD on each side) holds the point (_x, _y), or noone.
function creak_board_at(_x, _y) {
    var _found = noone;
    with (o_decor25) {
        if (look.spr == -3 && _x >= art_x1 - CREAK_PAD && _x < art_x2 + CREAK_PAD
            && _y >= art_y1 - CREAK_PAD && _y < art_y2 + CREAK_PAD) _found = id;
    }
    return _found;
}

/// Run by o_player (from stealth_footsteps) on every step it moves: a step ONTO a creaky board
/// (the board under the feet centre is not the one it was on last time) creaks - loud while
/// walking (CREAK_RADIUS, CREAK_LOUD), smaller while sneaking (CREAK_RADIUS_SNEAK,
/// CREAK_LOUD_SNEAK). stealth_noise draws the sound ring. Nothing in the hideout.
/// global.creak_prev: the board stepped on last (noone: on none); global.creak_room: the room
/// it belongs to (both start again in a new room).
/// Uses: sneaking (o_player).
function creak_step() {
    if (room == hideout) return;
    if (!variable_global_exists("creak_room") || global.creak_room != room) {
        global.creak_room = room;
        global.creak_prev = noone;
    }
    var _cx = box_cx();
    var _cy = box_cy();
    var _board = creak_board_at(_cx, _cy);
    if (_board != noone && _board != global.creak_prev) {
        if (sneaking) {
            stealth_noise(_cx, _cy, CREAK_RADIUS_SNEAK, CREAK_LOUD_SNEAK);
        } else {
            stealth_noise(_cx, _cy, CREAK_RADIUS, CREAK_LOUD);
        }
        sfx(snd_board_creak, _cx, _cy, sneaking ? 0.7 : 1);
    }
    global.creak_prev = _board;
}

/// Run by an o_npc25 (from stealth_noise) when it hears a sound at (_x, _y).
/// Its "?" fills by _amount; once full, it goes to look (o_npc25 Step, stealth_search_start).
function stealth_npc_hear(_x, _y, _amount) {
    heard_x = _x;
    heard_y = _y;
    if (kind == "sleeper" && state == "awake" && search == "") {
        // Already up and standing by the bed: glance at the new sound, and stay up longer.
        look_x = _x;
        look_y = _y;
        quiet_t = 0;
    }
    heard = min(1, heard + _amount);
}


// ============================================================== sight

/// Is there a wall or a shut door (o_door25) on the line between two points?
/// Open doors have no collision box (see door_open in scr_doors), so they never count.
/// _ignore: one door that does not count (optional), e.g. the door a sound is made at.
function stealth_wall_on_line(_x1, _y1, _x2, _y2, _ignore = noone) {
    if (collision_line(_x1, _y1, _x2, _y2, o_wall25, false, true) != noone) return true;
    // Every shut door on the line, so that the ignored one can be skipped.
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_door25, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        if (_list[| _i] != _ignore) return true;
    }
    return false;
}

/// Is the line between two points blocked by a wall or furniture (o_wall and its children)?
/// Anything the first point stands inside does not count (someone lying next to a sofa).
function stealth_line_blocked(_x1, _y1, _x2, _y2) {
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_wall, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        var _w = _list[| _i];
        var _inside = (_x1 >= _w.bbox_left && _x1 <= _w.bbox_right && _y1 >= _w.bbox_top && _y1 <= _w.bbox_bottom);
        if (!_inside) return true;
    }
    return false;
}

// The four light bands of the shadow gem (the HUD, o_stealth25 Draw GUI). The same thresholds
// are meant for any later code that talks about light (the bust debrief will use them too).
// Spotting speed is x (0.35 + 0.65 x light) (stealth_see_rate), so per band:
//   DARK  < 0.22  -> x0.35 .. x0.49    DIM    < 0.35 -> up to x0.58
//   LIT   < 0.55  -> up to x0.71       BRIGHT        -> up to x1.0
#macro LIGHT_BAND_DARK 0.22   // below this: DARK
#macro LIGHT_BAND_DIM  0.35   // below this: DIM
#macro LIGHT_BAND_LIT  0.55   // below this: LIT, from here on: BRIGHT

/// How lit is a light value (0..1, from style25_light_at)? 0 DARK, 1 DIM, 2 LIT, 3 BRIGHT.
function stealth_light_band(_l) {
    if (_l < LIGHT_BAND_DARK) return 0;
    if (_l < LIGHT_BAND_DIM) return 1;
    if (_l < LIGHT_BAND_LIT) return 2;
    return 3;
}

/// The name of a light band (0..3, see stealth_light_band): "DARK", "DIM", "LIT" or "BRIGHT".
function stealth_light_band_name(_band) {
    switch (_band) {
        case 0: return "DARK";
        case 1: return "DIM";
        case 2: return "LIT";
    }
    return "BRIGHT";
}

/// Can someone at (_x, _y), looking towards _dir, see the burglar? _half: half the cone's width.
/// Returns -1 if not, otherwise how close the burglar is: 0 at the far end of the cone, 1 right in front.
/// A burglar hiding in a wardrobe cannot be seen at all.
function stealth_sees_player(_x, _y, _dir, _half = STEALTH_VIEW_HALF) {
    if (!instance_exists(o_player)) return -1;
    if (stealth_player_hidden()) return -1;
    var _px = _x;
    var _py = _y;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _dist = point_distance(_x, _y, _px, _py);
    if (_dist > STEALTH_VIEW_RANGE) return -1;
    if (abs(angle_difference(point_direction(_x, _y, _px, _py), _dir)) > _half) return -1;
    if (stealth_line_blocked(_x, _y, _px, _py)) return -1;
    return 1 - _dist / STEALTH_VIEW_RANGE;
}

/// How much the eye meter fills per step while someone sees the burglar.
/// _close is 0..1 from stealth_sees_player. Close up is quicker, darkness slows it down to
/// about a third, and sneaking cuts it to STEALTH_SNEAK_SEE (about a third). Sneaking also
/// halves your speed, so it must cut the rate by MORE than half: otherwise crossing a vision
/// cone while sneaking would fill the meter exactly as much as walking across it.
function stealth_see_rate(_close) {
    var _sneak = false;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _sneak = sneaking;
        _px = box_cx();
        _py = box_cy();
    }
    return stealth_see_rate_at(_close, style25_light_at(_px, _py), _sneak);
}

/// The see rate itself, with everything given: _close 0..1 (stealth_sees_player), _light 0..1
/// (style25_light_at), _sneak true while sneaking. In full light: about 3 s at the far end of the
/// cone, under 1 s up close; darkness slows it to about a third, sneaking cuts it to STEALTH_SNEAK_SEE.
/// The BUSTED screen uses it too, to say what would have happened (bust_debrief_lines in scr_game).
function stealth_see_rate_at(_close, _light, _sneak) {
    var _rate = (0.005 + 0.025 * _close) * (0.35 + 0.65 * _light);
    if (_sneak) _rate *= STEALTH_SNEAK_SEE;
    // Night Eyes (Crew Kit perk, scr_run): a bit slower to spot in the DARK band. People only:
    // cameras use camera_see_rate.
    if (_light < LIGHT_BAND_DARK && perk_has("EYE")) _rate *= PERK_DARK_SEE;
    return _rate;
}

/// Seconds for a see rate (per step) to fill an empty eye meter.
function stealth_spot_seconds(_rate) {
    if (_rate <= 0) return 0;
    return 1 / (_rate * game_get_speed(gamespeed_fps));
}

// ============================================================== cover shadows (1.1)
//
// The vision cones are drawn by the SAME rule people and cameras see by (stealth_line_blocked):
// walls, shut doors AND furniture and safes stop a cone. So the dark wedge behind a sofa on the
// floor is exactly where nobody in that cone can see you. A cone is a fan of rays:
//   - COVER_RAYS rays spread evenly over the cone,
//   - plus, for every piece of furniture (o_prop25, o_safe, o_stash25) in reach, two rays just
//     either side of each of its two outer corners as seen from the eye (stealth_prop_edge_angles),
//     so the shadow's sides are crisp, not a zigzag between two far-apart rays. At most
//     COVER_EXTRA_MAX of those per cone (the nearest furniture first).
//   - then, where two neighbouring rays still differ by more than COVER_FILL_GAP px (a wall's or
//     a door's end between them), a ray half way between them, up to COVER_FILL_ROUNDS times,
//     from what is left of the same COVER_EXTRA_MAX budget. So no sliver you can be seen in is
//     left out of the drawn cone (tools/cone_sim.py: every cone under 2% off).
//   - Where furniture cut a ray short, a faint COVER_LIP_LEN px "lip" of the cone's colour fades
//     out behind it: a soft shadow edge, so it reads as cover, not as a glitch. People's cones only:
//     cameras (CAMERA_VIEW_HALF) keep a clean edge.
// Only what is drawn changed: who sees whom is still stealth_sees_player / camera_sees_player.
#macro COVER_RAYS       24     // evenly spread rays per cone (was 16)
#macro COVER_EXTRA_MAX  24     // at most this many extra rays per cone (furniture edges first, then gap fillers)
#macro COVER_FILL_GAP   16     // room px: two neighbouring rays differing by more than this get a ray between them
#macro COVER_FILL_ROUNDS 3     // ... up to this many times over (halving the gap each time)
#macro COVER_EDGE_GAP   0.4    // degrees either side of a furniture edge for its two extra rays
#macro COVER_LIP_ALPHA  0.08   // the shadow lip behind furniture: this alpha at the furniture ...
#macro COVER_LIP_LEN    12     // ... fading to 0 this many room px further along the ray
#macro COVER_CULL       600    // a cone whose eye is further than its range + this from the middle of the view is skipped

/// How far a ray goes before something stops it. _props false (coins, earshot rings): only walls
/// and shut doors (stealth_wall_on_line), a coin flies over furniture. _props true (vision cones):
/// walls, doors, furniture and safes, exactly like the sight rule (stealth_line_blocked), found to
/// within about 2 px (7 halvings instead of 6, for a crisp edge on small furniture).
function stealth_ray_length(_x, _y, _dir, _range, _props = false) {
    var _ex = _x + lengthdir_x(_range, _dir);
    var _ey = _y + lengthdir_y(_range, _dir);
    var _hit = false;
    if (_props) {
        _hit = stealth_line_blocked(_x, _y, _ex, _ey);
    } else {
        _hit = stealth_wall_on_line(_x, _y, _ex, _ey);
    }
    if (!_hit) return _range;
    var _lo = 0;
    var _hi = _range;
    var _steps = _props ? 7 : 6;
    repeat (_steps) {
        var _mid = (_lo + _hi) * 0.5;
        var _mx = _x + lengthdir_x(_mid, _dir);
        var _my = _y + lengthdir_y(_mid, _dir);
        if (_props) {
            _hit = stealth_line_blocked(_x, _y, _mx, _my);
        } else {
            _hit = stealth_wall_on_line(_x, _y, _mx, _my);
        }
        if (_hit) {
            _hi = _mid;
        } else {
            _lo = _mid;
        }
    }
    return _lo;
}

/// The extra rays of a vision cone at the edges of furniture (see "cover shadows" above).
/// For every o_prop25, o_safe and o_stash25 whose box is within _range of the eye (_x, _y), the
/// angles from the eye to its 4 corners: the smallest and the largest (relative to _dir) are the
/// sides of its shadow. Each side inside the cone (within _half degrees) adds two rays,
/// COVER_EDGE_GAP degrees either side of it. Furniture the eye stands inside is skipped (like
/// stealth_line_blocked). Returns an array of angles relative to _dir, at most COVER_EXTRA_MAX.
function stealth_prop_edge_angles(_x, _y, _dir, _range, _half) {
    static _list = ds_list_create();   // made once, reused by every cone every frame
    ds_list_clear(_list);
    var _out = [];
    var _n = collision_rectangle_list(_x - _range, _y - _range, _x + _range, _y + _range, o_wall, false, true, _list, true);
    for (var _i = 0; _i < _n; _i++) {
        if (array_length(_out) >= COVER_EXTRA_MAX) break;
        var _w = _list[| _i];
        var _obj = _w.object_index;
        if (_obj != o_prop25 && _obj != o_safe && _obj != o_stash25) continue;   // walls and doors: the plain rays do
        var _l = _w.bbox_left;
        var _t = _w.bbox_top;
        var _r = _w.bbox_right;
        var _b = _w.bbox_bottom;
        if (_x >= _l && _x <= _r && _y >= _t && _y <= _b) continue;   // standing inside it (a bed)
        if (point_distance(_x, _y, clamp(_x, _l, _r), clamp(_y, _t, _b)) > _range) continue;
        // The two sides of its shadow: the smallest and largest corner angle
        var _cxs = [_l, _r, _l, _r];
        var _cys = [_t, _t, _b, _b];
        var _min = 999;
        var _max = -999;
        for (var _c = 0; _c < 4; _c++) {
            var _rel = angle_difference(point_direction(_x, _y, _cxs[_c], _cys[_c]), _dir);
            _min = min(_min, _rel);
            _max = max(_max, _rel);
        }
        var _sides = [_min, _max];
        for (var _s = 0; _s < 2; _s++) {
            var _side = _sides[_s];
            if (abs(_side) > _half) continue;   // that side is outside the cone
            array_push(_out, clamp(_side - COVER_EDGE_GAP, -_half, _half));
            array_push(_out, clamp(_side + COVER_EDGE_GAP, -_half, _half));
        }
    }
    if (array_length(_out) > COVER_EXTRA_MAX) array_resize(_out, COVER_EXTRA_MAX);
    return _out;
}

/// A vision cone on the floor, drawn like a beam of light (ART_DIRECTION.md 3.6): ADDITIVE, so it
/// brightens the dark floor instead of greying it, _alpha at the eye fading to _alpha_end at the
/// far end, with a thin line (2 room px, _edge_alpha) along both sides.
/// _range and _half (how far, and half the width in degrees) are the people's unless given:
/// security cameras (scr_security) pass their own.
/// _props (default true): furniture stops the cone too, exactly where it stops the sight rule
/// (stealth_line_blocked), with extra rays at furniture edges and a soft shadow lip behind them
/// (see "cover shadows" above). The lip is drawn for people only: a cone as wide as a camera's
/// (_half == CAMERA_VIEW_HALF) keeps a clean edge (scr_security is not changed for this).
/// Nothing is drawn (and no ray is cast) when the eye is far off screen (COVER_CULL).
function stealth_cone_draw(_x, _y, _dir, _col, _alpha, _alpha_end, _edge_alpha, _range = STEALTH_VIEW_RANGE, _half = STEALTH_VIEW_HALF, _props = true) {
    // Far off screen: invisible, so do no work at all
    var _cam = view_camera[0];
    var _vcx = camera_get_view_x(_cam) + camera_get_view_width(_cam) * 0.5;
    var _vcy = camera_get_view_y(_cam) + camera_get_view_height(_cam) * 0.5;
    if (point_distance(_x, _y, _vcx, _vcy) > _range + COVER_CULL) return;

    // The ray angles, relative to _dir, from one side of the cone to the other
    var _angs = [];
    for (var _i = 0; _i <= COVER_RAYS; _i++) {
        array_push(_angs, -_half + 2 * _half * _i / COVER_RAYS);
    }
    var _budget = 0;   // extra rays still allowed (COVER_EXTRA_MAX per cone, furniture edges first)
    if (_props) {
        var _extra = stealth_prop_edge_angles(_x, _y, _dir, _range, _half);
        for (var _i = 0; _i < array_length(_extra); _i++) {
            array_push(_angs, _extra[_i]);
        }
        array_sort(_angs, true);   // in order, so the fan of triangles has no gaps or overlaps
        _budget = COVER_EXTRA_MAX - array_length(_extra);
    }

    // Cast every ray: how long it is
    var _lens = [];
    for (var _i = 0; _i < array_length(_angs); _i++) {
        array_push(_lens, stealth_ray_length(_x, _y, _dir + _angs[_i], _range, _props));
    }

    // Fill the gaps: where two neighbouring rays differ by more than COVER_FILL_GAP px, a wall's
    // or a door's end (or a far corner) lies between them, and the straight edge of the fan would
    // cut a sliver off what they can really see. A ray half way between them is added, up to
    // COVER_FILL_ROUNDS times over (so down to 1/8 of the gap), while the budget lasts.
    if (_props) {
        repeat (COVER_FILL_ROUNDS) {
            if (_budget <= 0) break;
            var _na = [_angs[0]];
            var _nl = [_lens[0]];
            for (var _i = 0; _i < array_length(_angs) - 1; _i++) {
                if (_budget > 0 && abs(_lens[_i] - _lens[_i + 1]) > COVER_FILL_GAP && _angs[_i + 1] - _angs[_i] > 0.05) {
                    var _mid = (_angs[_i] + _angs[_i + 1]) * 0.5;
                    array_push(_na, _mid);
                    array_push(_nl, stealth_ray_length(_x, _y, _dir + _mid, _range, true));
                    _budget -= 1;
                }
                array_push(_na, _angs[_i + 1]);
                array_push(_nl, _lens[_i + 1]);
            }
            _angs = _na;
            _lens = _nl;
        }
    }
    var _lip = _props && (_half != CAMERA_VIEW_HALF);

    // Where every ray ends, its alpha there, and whether furniture cut it short
    var _rays = array_length(_angs);
    var _xs = array_create(_rays, 0);
    var _ys = array_create(_rays, 0);
    var _as = array_create(_rays, 0);
    var _cut = array_create(_rays, false);
    for (var _i = 0; _i < _rays; _i++) {
        var _a = _dir + _angs[_i];
        var _len = _lens[_i];
        _xs[_i] = _x + lengthdir_x(_len, _a);
        _ys[_i] = _y + lengthdir_y(_len, _a);
        _as[_i] = lerp(_alpha, _alpha_end, _len / _range);   // a ray stopped by a wall ends brighter
        if (_lip && _len < _range - 4) {
            // stopped by furniture (not by a wall)? Then a wall-only ray gets further.
            _cut[_i] = (_len < stealth_ray_length(_x, _y, _a, _range, false) - 4);
        }
    }
    gpu_set_blendmode(bm_add);
    draw_primitive_begin(pr_trianglelist);
    for (var _i = 0; _i < _rays - 1; _i++) {
        draw_vertex_colour(_x, _y, _col, _alpha);
        draw_vertex_colour(_xs[_i], _ys[_i], _col, _as[_i]);
        draw_vertex_colour(_xs[_i + 1], _ys[_i + 1], _col, _as[_i + 1]);
    }
    // The shadow lip: between two neighbouring rays both cut short by furniture, a strip from
    // their ends to COVER_LIP_LEN px further, COVER_LIP_ALPHA fading to 0.
    if (_lip) {
        for (var _i = 0; _i < _rays - 1; _i++) {
            if (!_cut[_i] || !_cut[_i + 1]) continue;
            var _a1 = _dir + _angs[_i];
            var _a2 = _dir + _angs[_i + 1];
            var _fx1 = _xs[_i] + lengthdir_x(COVER_LIP_LEN, _a1);
            var _fy1 = _ys[_i] + lengthdir_y(COVER_LIP_LEN, _a1);
            var _fx2 = _xs[_i + 1] + lengthdir_x(COVER_LIP_LEN, _a2);
            var _fy2 = _ys[_i + 1] + lengthdir_y(COVER_LIP_LEN, _a2);
            draw_vertex_colour(_xs[_i], _ys[_i], _col, COVER_LIP_ALPHA);
            draw_vertex_colour(_xs[_i + 1], _ys[_i + 1], _col, COVER_LIP_ALPHA);
            draw_vertex_colour(_fx2, _fy2, _col, 0);
            draw_vertex_colour(_xs[_i], _ys[_i], _col, COVER_LIP_ALPHA);
            draw_vertex_colour(_fx2, _fy2, _col, 0);
            draw_vertex_colour(_fx1, _fy1, _col, 0);
        }
    }
    draw_primitive_end();
    // The two edges
    draw_set_alpha(_edge_alpha);
    draw_line_width_colour(_x, _y, _xs[0], _ys[0], 2, _col, _col);
    draw_line_width_colour(_x, _y, _xs[_rays - 1], _ys[_rays - 1], 2, _col, _col);
    draw_set_alpha(1);
    gpu_set_blendmode(bm_normal);
}

/// COVER (the shadow gem, o_stealth25): is the point (_px, _py) - the burglar's box centre - in
/// reach of a watcher's sight but hidden from it by furniture only? True when at least one
/// awake person (stealth_npc_eyes_open) or working camera has it within range and inside their
/// cone, with no wall or shut door in between (stealth_wall_on_line) but the full sight rule
/// blocked (stealth_line_blocked): a sofa, a table or a safe is all that hides you.
/// Never while anyone (a person, or a working camera) is seeing the burglar right now: being
/// spotted by one watcher is not "covered" because a sofa hides you from another.
/// Reads only; nobody's sight changes.
function stealth_cover_at(_px, _py) {
    // Someone has a clear line and is filling the eye meter: no COVER
    var _seen = false;
    with (o_npc25) {
        if (seeing) _seen = true;
    }
    with (o_camera25) {
        if (!disabled && seeing) _seen = true;
    }
    if (_seen) return false;

    var _cover = false;
    with (o_npc25) {
        if (!_cover && stealth_npc_eyes_open()) {
            var _ex = box_cx();
            var _ey = box_cy();
            if (point_distance(_ex, _ey, _px, _py) <= STEALTH_VIEW_RANGE
                && abs(angle_difference(point_direction(_ex, _ey, _px, _py), view_dir)) <= stealth_npc_view_half()
                && !stealth_wall_on_line(_ex, _ey, _px, _py)
                && stealth_line_blocked(_ex, _ey, _px, _py)) {
                _cover = true;
            }
        }
    }
    with (o_camera25) {
        if (!_cover && !disabled) {
            if (point_distance(eye_x, eye_y, _px, _py) <= range
                && abs(angle_difference(point_direction(eye_x, eye_y, _px, _py), view_dir)) <= CAMERA_VIEW_HALF
                && !stealth_wall_on_line(eye_x, eye_y, _px, _py)
                && stealth_line_blocked(eye_x, eye_y, _px, _py)) {
                _cover = true;
            }
        }
    }
    return _cover;
}


// ============================================================== edge eyes and the exit compass (1.1)
// Drawn by edge_eyes_draw and exit_compass_draw (scr_juice), from o_stealth25's Draw GUI. Only
// drawing: nobody sees or hears any differently.
#macro EDGE_INSET        24     // room px: a watcher this far inside the view's edge counts as off screen already
#macro EDGE_GUI_IN       28     // HUD px from the screen's edge to the middle of a chevron
#macro EDGE_GUI_BOTTOM   100    // HUD px from the bottom edge: above o_game's key bar (its top is 70 px up) and a big chevron's half
#macro EDGE_HUD_X2       460    // HUD px from the middle: where the top panels (o_game's loot panel, gem, eye meter, lockpick, coin) end
#macro EDGE_LEFT_HUD_X2  300    // HUD px: the right end of the live-badge block (loot bar, chips, stamp) under o_game's loot panel ...
#macro EDGE_LEFT_HUD_Y2  312    // ... and its bottom (the big-score stamp's middle is at y 290)
#macro EDGE_GUI_PAD      2      // HUD px kept between a chevron and a HUD panel
#macro HUD_STACK_TOP     96     // HUD px: the top of the stack under the eye meter (o_stealth25 Draw GUI) ...
#macro HUD_STACK_HALF    150    // ... its half width (the ALARM panel, security_draw_alarm_timer) ...
#macro HUD_ALARM_H       72     // ... the ALARM panel's height in the stack ...
#macro HUD_SNEAK_H       36     // ... and the SNEAKING panel's height
#macro EDGE_SEARCH_NEAR  120    // room px: a searcher's spot this close to the burglar shows an orange chevron
#macro EDGE_HEARD        0.3    // a "?" fuller than this shows a yellow chevron
#macro EDGE_NEAR         200    // room px: a watcher this close to the burglar gets a chevron twice as big
#macro EDGE_MAX          3      // at most this many chevrons (the nearest)
#macro EDGE_SCALE        2      // a chevron's art pixel is 2 x this HUD px (4 HUD px = one room art pixel on screen)
#macro EDGE_SEE_MAX      0.03   // the quickest see rate (stealth_see_rate_at up close in full light): full red
#macro EXIT_SHARE        0.25   // the exit compass shows from this share of the house's loot (or at once in the alarm)
#macro LEAN_MAX          160    // room px: the camera leans at most this far towards a coin's landing cross (o_world25)

// ============================================================== busted

/// Caught. The run is over (you keep 25% of the cash) and the end screen says BUSTED.
/// R then goes back to the hideout.
/// _cause says how, for the debrief on the BUSTED screen (bust_debrief_lines in scr_game):
/// "spotted" (the eye meter filled), "hiding" (seen climbing into a wardrobe), "breath" (a listener
/// heard you breathing in a wardrobe), "touch" (walked into someone awake) or "police" (the alarm ran out). global.bust_info keeps it, with the
/// watcher who filled the meter last (global.bust_watch, set by o_stealth25 in its End Step).
function stealth_bust(_reason, _cause = "spotted") {
    if (global.busted || global.escaped) return;
    if (results_open()) return;   // the house is finished: too late to catch you
    // Already standing in the exit this step: the burglar got away just in time.
    var _leaving = false;
    with (o_player) {
        if (place_meeting(x, y, o_exit)) _leaving = true;
    }
    if (_leaving) {
        // Keep the meter just below full, so the next house does not start one glance from BUSTED.
        global.detect = min(global.detect, 0.9);
        return;
    }
    global.busted = true;
    // The biggest jolt of all, with a red flash (scr_juice)
    var _bx = 0;
    var _by = 0;
    with (o_player) {
        _bx = box_cx();
        _by = box_cy();
    }
    juice_hit(1.0, _bx, _by, 0, 0.5, STEALTH_RED);
    global.bust_reason = _reason;
    sfx(snd_busted);   // the music stops by itself (audio_step in scr_audio)
    // Stop any lock picking: its panel would be drawn over the BUSTED screen.
    with (o_lockpick) instance_destroy();
    var _watch = variable_global_exists("bust_watch") ? global.bust_watch : undefined;
    global.bust_info = { cause: _cause, watch: _watch };
    run_end(false);
}


// ============================================================== the people (o_npc25)

/// Run by o_npc25 in its Step event for a sleeper: asleep -> standing up -> awake -> asleep.
/// Asleep, the "?" fills with every sound; full means they wake up. Awake, they look at the
/// last sound for 4 seconds, then close their eyes, and lie down after 6 quiet seconds.
function stealth_sleeper_step() {
    var _fps = game_get_speed(gamespeed_fps);
    switch (state) {
        case "sleep":
            if (heard > 0.4) tip_try("sleeper", "Footsteps wake sleepers. Sneak (SHIFT) past beds.");   // First Night (scr_game)
            if (heard >= 1) {
                house_note_wake();   // someone woken up: no GHOST badge for this house (scr_score)
                state = "wake";
                state_t = round(0.5 * _fps);   // half a second to get up
                look_x = heard_x;
                look_y = heard_y;
            }
            break;
        case "wake":
            state_t -= 1;
            if (state_t <= 0) {
                // Up: go and see what that noise was (see stealth_search_start).
                state = "awake";
                quiet_t = 0;
                heard = 0;
                stealth_search_start(look_x, look_y);
            }
            break;
        case "awake":
            // Only once back at the bed: no dozing off in the middle of a search.
            if (search == "") {
                quiet_t += 1;
            } else {
                quiet_t = 0;
            }
            if (quiet_t > 6 * _fps) {
                state = "sleep";
                heard = 0;
            }
            break;
    }
    if (state == "awake" && search == "") {
        view_target = point_direction(box_cx(), box_cy(), look_x, look_y);
    }
}

/// Run by o_npc25 in its Step event for a talker: chats facing `facing`, and every
/// `look_every` seconds glances towards `look_dir` for 2 seconds.
function stealth_talker_step() {
    var _fps = game_get_speed(gamespeed_fps);
    routine_t += 1;
    if (routine_t >= round((look_every + 2) * _fps)) routine_t = 0;
    glancing = (routine_t >= round(look_every * _fps));
    view_target = glancing ? stealth_dir_angle(look_dir) : base_dir;
}

/// Run by o_npc25 in its Step event for a patrol: walks from point to point of its route,
/// waits at each point, then walks on to the next (back to the first after the last).
/// Shut doors on the way are opened as they reach them.
function stealth_patrol_step() {
    walking = false;
    if (array_length(points) < 2) return;   // a route needs two points; otherwise stand still
    if (wait_t > 0) {
        wait_t -= 1;
        return;
    }
    var _goal = points[goal];
    var _dx = _goal.x - box_cx();
    var _dy = _goal.y - box_cy();
    var _dist = point_distance(0, 0, _dx, _dy);
    if (_dist <= walk_speed) {
        // Arrived: stand still for the point's wait, then head for the next point.
        x += _dx;
        y += _dy;
        wait_t = _goal.wait;
        goal = (goal + 1) mod array_length(points);
    } else {
        stealth_patrol_open_doors(_dx, _dy, _dist);   // a shut door right ahead: open it (scr_doors)
        x += _dx / _dist * walk_speed;
        y += _dy / _dist * walk_speed;
        view_target = point_direction(0, 0, _dx, _dy);
        walking = true;
        walk_t += 1;
    }
}

/// Run by an o_npc25 in its Step event: the routine of someone who is not searching.
/// Talkers chat and glance, patrols walk their route; while they stare at the burglar
/// (alert_t, set while they see them) the routine waits. Sleepers: stealth_sleeper_step.
/// Last of all, anyone awake checks for a lamp the burglar switched off (npc_notice_step).
function stealth_npc_routine() {
    if (kind != "sleeper") {
        if (alert_t > 0) {
            alert_t -= 1;
            walking = false;
            view_target = point_direction(box_cx(), box_cy(), look_x, look_y);
        } else if (kind == "patrol") {
            stealth_patrol_step();
        } else {
            stealth_talker_step();
        }
    }
    npc_notice_step();
}

/// Run by an o_npc25 (end of stealth_npc_routine, so only while it is not searching): does it
/// see a lamp the burglar switched off (lamp switches in scr_security)? A lamp counts once it
/// has been off for LAMP_NOTICE_DELAY frames and nobody has noticed it yet; it must be within
/// STEALTH_VIEW_RANGE, inside the cone and not behind a wall or furniture (lamp_line_blocked).
/// The nearest such lamp is theirs (noticed = true, so nobody else takes it): they go and switch
/// it back on (search_kind "lamp", see the "look" part of stealth_search_step).
/// Not during the alarm, not with the power out, not with eyes shut, not while staring at the
/// burglar or about to react to a sound.
/// Uses: search, heard, alert_t, seeing, view_dir, search_lamp.
function npc_notice_step() {
    if (global.alarm_on) return;
    if (!stealth_npc_eyes_open() || !stealth_npc_awake()) return;
    if (search != "" || heard >= 1) return;
    if (alert_t > 0 || seeing) return;
    if (lamp_power_out()) return;   // the whole house is dark: one more dark lamp is no news
    var _ex = box_cx();
    var _ey = box_cy();
    var _dir = view_dir;
    var _half = stealth_npc_view_half();
    var _best = noone;
    var _best_dist = infinity;
    with (o_light25) {
        if (lamp_off && !noticed && dark_t > LAMP_NOTICE_DELAY) {
            // The floor just in front of the lamp, never inside the wall it stands against.
            var _lx = lamp_seen_x(id);
            var _ly = lamp_seen_y(id);
            var _dist = point_distance(_ex, _ey, _lx, _ly);
            var _in_cone = abs(angle_difference(_dir, point_direction(_ex, _ey, _lx, _ly))) <= _half;
            if (_dist <= STEALTH_VIEW_RANGE && _dist < _best_dist && _in_cone && !lamp_line_blocked(_ex, _ey, id)) {
                _best = id;
                _best_dist = _dist;
            }
        }
    }
    if (_best == noone) return;
    _best.noticed = true;
    stealth_search_start(lamp_seen_x(_best), lamp_seen_y(_best), "lamp");   // news: the "Hm?" and its sound
    search_lamp = _best;
}

/// Run by an o_npc25 looking around after a "lamp" search (stealth_search_step, "look"):
/// standing at the dark lamp (within LAMP_RELIGHT_REACH of the floor in front of it, and on the
/// same side of every wall: lamp_seen_x / lamp_seen_y), it faces the lamp for
/// LAMP_RELIGHT_WAIT frames, then switches it back on (lamp_relight in scr_security).
/// Returns true while it is still waiting (the look-around has not started yet).
/// A lamp it cannot reach, one the burglar already switched on, or the power going out: it
/// just looks around (the lamp stays noticed, so it is free darkness until switched again).
/// Uses: search_kind, search_lamp, relight_t, view_target.
function npc_relight_step() {
    if (search_kind != "lamp" || search_lamp == noone) return false;
    var _lamp = search_lamp;
    if (!instance_exists(_lamp) || !_lamp.lamp_off || lamp_power_out()) {
        search_lamp = noone;
        return false;
    }
    var _lx = lamp_seen_x(_lamp);
    var _ly = lamp_seen_y(_lamp);
    if (point_distance(box_cx(), box_cy(), _lx, _ly) > LAMP_RELIGHT_REACH
        || stealth_wall_on_line(box_cx(), box_cy(), _lx, _ly)) {
        search_lamp = noone;   // out of reach, or behind a wall: no relighting from another room
        return false;
    }
    view_target = point_direction(box_cx(), box_cy(), _lx, _ly);
    relight_t += 1;
    if (relight_t < LAMP_RELIGHT_WAIT) return true;
    lamp_relight(_lamp);
    // Somebody keeps switching their lamps off: a bit jumpier, and they say so (nerves, below).
    // The line goes by the level BEFORE the raise: the first time is "Who turned this off?".
    var _was_jumpy = jumpy;
    jumpy_raise(1);
    npc_bark(bark_line("lamp", _was_jumpy, kind));
    search_lamp = noone;
    return false;
}

/// Run by an o_npc25 sleeper (End Step, once): the bed it lies on, or noone.
/// A bed is an o_prop25 whose kind is a bed (look.bed, see style25_catalog) and whose art
/// rectangle has the sleeper's feet in it. Nobody moves while asleep and people never collide
/// with furniture, so the bed's collision box does not get in their way.
function stealth_npc_find_bed() {
    var _fx = box_cx();
    var _fy = box_y2();
    var _bed = noone;
    with (o_prop25) {
        if (look.bed && _fx >= art_x1 && _fx <= art_x2 && _fy >= art_y1 && _fy <= art_y2) _bed = id;
    }
    return _bed;
}

/// Is this o_npc25 awake (eyes open, or at least standing up)? Sleepers lying down are not.
function stealth_npc_awake() {
    if (kind != "sleeper") return true;
    return (state == "awake");
}

/// Are this o_npc25's eyes open, so it can see (and shows a vision cone)?
/// A sleeper who got up looks around for 4 seconds, then just stands there yawning.
function stealth_npc_eyes_open() {
    if (kind != "sleeper") return true;
    return (state == "awake" && quiet_t < 4 * game_get_speed(gamespeed_fps));
}

/// Run by o_npc25 in its Draw event: the shadow and the pixel-art person.
function stealth_npc_draw() {
    if (!variable_global_exists("s25_npc")) return;   // only 2.5D rooms (o_world25) make the sprites
    var _cx = round(box_cx() / S25) * S25;
    var _by = round(box_y2() / S25) * S25;
    var _spr = style25_npc_sprite(outfit_name);

    if (kind == "sleeper" && state == "sleep") {
        // Lying down: head on the left - or on the right on a flipped bed (headboard on the right).
        var _lie_flip = 1;
        if (on_bed != noone && instance_exists(on_bed) && on_bed.flip) _lie_flip = -1;
        if (on_bed == noone) draw_sprite_ext(spr_shadow, 0, _cx, _by - 4, 52 / 64, 14 / 64, 0, c_white, 0.4);
        draw_sprite_ext(_spr, 9, _cx, _by, _lie_flip * S25, S25, 0, c_white, 1);
        return;
    }

    // Which way: side view for left/right, otherwise towards or away from the camera.
    var _dx = lengthdir_x(1, view_dir);
    var _dy = lengthdir_y(1, view_dir);
    var _first = 0;
    var _flip = 1;
    if (abs(_dx) > abs(_dy) + 0.01) {
        _first = 6;
        if (_dx < 0) _flip = -1;
    } else if (_dy < 0) {
        _first = 3;
    }
    var _frame = _first + (walking ? 1 + ((walk_t div 10) mod 2) : 0);

    draw_sprite_ext(spr_shadow, 0, _cx, _by - 2, 24 / 64, 9 / 64, 0, c_white, 0.5);   // v0.5 art: person shadows 0.5 (ART_DIRECTION G8)
    draw_sprite_ext(_spr, _frame, _cx, _by, _flip * S25, S25, 0, c_white, 1);
}

/// The "!" and "?" marks (and the ">", "<", "^", "v" tell arrows) as pixel glyphs
/// (ART_DIRECTION.md 3.6): "#" is the body colour,
/// "h" a highlight pixel, "." empty. stealth_draw_glyph adds the 1 art px INK_CHAR outline.
function stealth_glyph_rows(_name) {
    // The "tell" arrows (5 x 5 art px): where a person is about to look or walk (npc_tell_dir, scr_juice)
    switch (_name) {
        case ">": return ["..#..", "..##.", "#####", "..##.", "..#.."];
        case "<": return ["..#..", ".##..", "#####", ".##..", "..#.."];
        case "^": return ["..#..", ".###.", "#####", "..#..", "..#.."];
        case "v": return ["..#..", "..#..", "#####", ".###.", "..#.."];
    }
    if (_name == "!") {
        return [   // 3 x 9 art px
            "h##",
            "###",
            "###",
            "###",
            "###",
            ".#.",
            "...",
            "###",
            "###",
        ];
    }
    return [       // "?": 5 x 9 art px
        ".###.",
        "#####",
        "##.##",
        "...##",
        "..##.",
        "..##.",
        ".....",
        "..##.",
        "..##.",
    ];
}

/// Draws a pixel glyph (stealth_glyph_rows) with its middle at _cx and its bottom edge at
/// _bottom (room px), _scale whole times bigger than normal (1 art px = S25 * _scale room px),
/// in _col with a 1 art px INK_CHAR outline. Positions are snapped to whole art pixels.
function stealth_draw_glyph(_name, _cx, _bottom, _scale, _col, _alpha) {
    var _rows = stealth_glyph_rows(_name);
    var _h = array_length(_rows);
    var _w = string_length(_rows[0]);
    var _e = S25 * _scale;
    // Top-left corner of the outline box (one art px round the body)
    var _left = round(_cx / S25) * S25 - floor((_w + 2) / 2) * _e;
    var _top = round(_bottom / S25) * S25 - (_h + 2) * _e;
    // The outline: every empty cell (also the ring round the glyph) next to a body pixel
    for (var _gy = -1; _gy <= _h; _gy++) {
        for (var _gx = -1; _gx <= _w; _gx++) {
            if (stealth_glyph_filled(_rows, _gx, _gy)) continue;
            var _near = false;
            for (var _ny = -1; _ny <= 1; _ny++) {
                for (var _nx = -1; _nx <= 1; _nx++) {
                    if (stealth_glyph_filled(_rows, _gx + _nx, _gy + _ny)) _near = true;
                }
            }
            if (_near) {
                var _ox = _left + (_gx + 1) * _e;
                var _oy = _top + (_gy + 1) * _e;
                draw_box(_ox, _oy, _ox + _e, _oy + _e, STEALTH_INK_CHAR, _alpha);
            }
        }
    }
    // The body
    for (var _gy = 0; _gy < _h; _gy++) {
        for (var _gx = 0; _gx < _w; _gx++) {
            var _c = string_char_at(_rows[_gy], _gx + 1);
            if (_c == ".") continue;
            var _pc = (_c == "h") ? STEALTH_BANG_HI : _col;
            var _px = _left + (_gx + 1) * _e;
            var _py = _top + (_gy + 1) * _e;
            draw_box(_px, _py, _px + _e, _py + _e, _pc, _alpha);
        }
    }
}

/// Is the cell (_gx, _gy) of a glyph's rows part of the glyph? Cells outside the rows are not.
function stealth_glyph_filled(_rows, _gx, _gy) {
    if (_gy < 0 || _gy >= array_length(_rows)) return false;
    if (_gx < 0 || _gx >= string_length(_rows[_gy])) return false;
    return (string_char_at(_rows[_gy], _gx + 1) != ".");
}

/// Run by o_npc25 in Draw End (after the night lighting, so it stays readable):
/// "z" while asleep, a "?" that fills with what they heard, "!" when they see you,
/// "..." while chatting, an arrow just before a talker glances or a patrol walks on (scr_juice).
/// Nerves (end of this file): the jumpy pips and a bark's speech bubble.
/// "!" and "?" are pixel glyphs (stealth_draw_glyph) that pop in at
/// 2x for a few frames, then settle at 1x (whole scales only, ART_DIRECTION.md 3.6).
function stealth_npc_draw_marks() {
    var _cx = box_cx();
    var _head = box_y2() - 58;   // just above the head of someone standing
    var _lying = (kind == "sleeper" && state == "sleep");
    if (_lying) _head = box_y2() - 34;
    var _mark_y = _head + 8;     // bottom edge of a glyph: about where the old text marks sat
    var _norm_h = 0;             // art px the normal glyph reaches above _mark_y (0: none drawn)
    var _bark_h = 0;             // the most _norm_h can reach in this state (a bark bubble sits still above it)
    var _tell_dir = npc_tell_dir();   // -1, or where they are about to look / walk (scr_juice)

    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);

    if (_lying) {
        // Floating "z"s, slowly rising and fading
        for (var _k = 0; _k < 2; _k++) {
            var _t = ((current_time / 1400) + _k * 0.5) mod 1;
            ui_text(_cx + 10 + _t * 12, _head - _t * 22, "z", 9 + 5 * _t, make_color_rgb(200, 200, 215), 0.8 * (1 - _t));
        }
    }

    if (seeing) {
        // Pops in at 2x the moment they spot the burglar (seen_pop, see o_npc25 Step: drawn at
        // 0.9, 0.8 ... 0.4 = 6 frames above 0.35), then 1x.
        var _bang_scale = (seen_pop > 0.35) ? 2 : 1;
        stealth_draw_glyph("!", _cx, _mark_y - 6 * seen_pop, _bang_scale, STEALTH_RED, 1);
        _norm_h = 11 * _bang_scale + 6 * seen_pop / S25;
        _bark_h = 22 + 6 / S25;   // the tallest "!" (2x, popping): a bubble above it never moves
    } else if (search != "") {
        // Searching: a "?" that bounces in when the search starts (q_pop: 2x for its first
        // 6 frames), orange while they open a wardrobe.
        var _bounce = abs(sin(q_pop * pi * 2)) * q_pop;
        var _qcol = (search == "check") ? STEALTH_ORANGE : STEALTH_YELLOW;
        var _q_scale = (q_pop > 0.72 || search == "listen") ? 2 : 1;   // 2x while listening (nerves)
        stealth_draw_glyph("?", _cx, _mark_y - 10 * _bounce, _q_scale, _qcol, 1);
        _norm_h = 11 * _q_scale + 10 * _bounce / S25;
        _bark_h = 22 + 10 / S25;  // the tallest "?" (2x, bouncing): a bubble above it never moves
    } else if (kind == "sleeper" && state == "wake") {
        // Getting up: "!?" side by side
        stealth_draw_glyph("!", _cx - 5 * S25, _mark_y, 1, STEALTH_ORANGE, 1);
        stealth_draw_glyph("?", _cx + 3 * S25, _mark_y, 1, STEALTH_ORANGE, 1);
        _norm_h = 11;
    } else if (stealth_npc_eyes_open() && (alert_t > 0 || kind == "sleeper")) {
        stealth_draw_glyph("?", _cx, _mark_y, 1, STEALTH_YELLOW, 1);   // looking for what they heard
        _norm_h = 11;
    } else if (heard > 0.02) {
        // The "?" fades in with every sound they hear, and out again while it is quiet;
        // nearly full, it jumps to 2x (whole scales only).
        var _h_scale = (heard >= 0.75) ? 2 : 1;
        stealth_draw_glyph("?", _cx, _mark_y, _h_scale, STEALTH_YELLOW, 0.4 + 0.6 * heard);
        _norm_h = 11 * _h_scale;
    } else if (_tell_dir != -1) {
        // About to glance (a talker) or to walk on (a patrol): an arrow pointing the way they will
        // turn (npc_tell_dir in scr_juice). Only drawing: it changes nothing about what they do.
        stealth_draw_glyph(npc_tell_glyph(_tell_dir), _cx, _mark_y, 1, STEALTH_YELLOW, 1);
        _norm_h = 7;
    } else if (kind == "talker" && !glancing && !npc_barking()) {
        // Speech bubble (not while they bark a line: npc_bark_draw below)
        draw_panel(_cx - 13, _head - 13, _cx + 13, _head + 3, 5, c_white, 0.9);
        ui_text(_cx, _head - 6, "...", 10, HUD_DARK, 0.6 + 0.4 * sin(current_time / 220));
    } else if (kind == "sleeper" && state == "awake") {
        ui_text(_cx + 8, _head, "z", 9, make_color_rgb(200, 200, 215), 0.8);   // yawning, about to lie down again
    }

    // Coin aim / knock preview (coin_aim_update, player_knock_step): this person would hear a
    // coin landing on the aim point, or the knock. An extra mark above the normal one: a pulsing
    // "?" if they are up, an orange "z!" if they are asleep (the coin would wake them up: no GHOST
    // badge). The knock is never heard by sleepers, so it only ever shows the "?".
    // Its bottom sits 8 art px above the mark slot, or 2 art px above the top of the glyph
    // actually drawn there (a glyph is 11 art px tall at 1x, 22 at 2x, plus any bounce),
    // so it never overlaps the normal mark.
    var _top_y = _mark_y - ceil(_norm_h) * S25;   // the top of the marks drawn so far (the bark goes above)
    if (stealth_preview_hears(id)) {
        var _extra_y = _mark_y - max(8, ceil(_norm_h) + 2) * S25;
        _top_y = _extra_y - 11 * S25;
        var _pulse = 0.6 + 0.4 * sin(current_time / 120);
        if (_lying) {
            ui_text(_cx - 3 * S25, _extra_y - 6 * S25, "z", 12, STEALTH_ORANGE, _pulse);
            stealth_draw_glyph("!", _cx + 3 * S25, _extra_y, 1, STEALTH_ORANGE, _pulse);
        } else {
            stealth_draw_glyph("?", _cx, _extra_y, 1, STEALTH_YELLOW, _pulse);
        }
    }

    // Nerves (end of this file): the jumpy pips just under the marks, and a bark's speech bubble
    // above every mark, so it never covers a "?" or "!".
    if (!_lying) jumpy_pips_draw(_cx, _mark_y);
    // The bubble's bottom: above the highest the marks can reach in this state (_bark_h), not the
    // bouncing "?" itself, so it does not jump about while the "?" pops in.
    var _bark_top = min(_top_y, _mark_y - ceil(max(_norm_h, _bark_h)) * S25);
    if (npc_barking()) npc_bark_draw(_cx, min(_bark_top, _head + 3) - 2 * S25);

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}


// ============================================================== searching (o_npc25)
//
// search (o_npc25) says what they are doing:
//   ""      - not searching: their normal routine
//   "turn"  - just heard something / lost sight of you: turning towards the spot (SEARCH_REACT)
//   "go"    - walking to the spot (search_x, search_y), dropping breadcrumbs (trail) on the way
//   "look"  - at the spot (or stuck): looking left and right for SEARCH_LOOK_TIME seconds
//   "check" - opening the wardrobe they saw the burglar climb into (search_wardrobe)
//   "listen" - stopped by the wardrobe the burglar hides in, listening (nerves, end of this file)
//   "back"  - walking back along the breadcrumbs to where the search started
// The way back follows the breadcrumbs, so it always works: they only walk where they
// walked before. A patrol is then back on its route line and walks on to the same next point.

/// Run by an o_npc25: start (or redirect) a search towards (_x, _y).
/// A new search drops the first breadcrumb where they stand now; a redirected one keeps the
/// old breadcrumbs, so the way back still leads all the way home.
/// _kind: "noise" (they heard something: a yellow "?" pin marks the spot, npc_ghost_draw) or
/// "sight" (they lost sight of the burglar: an orange ghost marks the spot), or "lamp" (they
/// saw a dark lamp and go to switch it back on: npc_notice_step sets search_lamp after this).
/// Any other kind drops a lamp errand (a noise redirects them): the lamp is free to be
/// noticed again (lamp_errand_drop), so a coin cannot keep a reachable lamp dark for good.
function stealth_search_start(_x, _y, _kind = "noise") {
    search_kind = _kind;
    if (_kind != "lamp") {
        lamp_errand_drop(search_lamp);
        search_lamp = noone;
    }
    var _fps = game_get_speed(gamespeed_fps);
    var _was = search;
    if (search == "") {
        trail = [{ x: box_cx(), y: box_cy() }];
        // Furniture they stand in at home (a sleeper's bed) never blocks them (stealth_npc_blocked).
        search_ignore = stealth_npc_touching();
    } else {
        stealth_search_crumb(true);   // the way back passes through here
    }
    search = "turn";
    search_t = round(SEARCH_REACT * _fps);
    search_x = _x;
    search_y = _y;
    search_dir = point_direction(box_cx(), box_cy(), _x, _y);
    stuck_t = 0;
    go_t = 0;
    walking = false;
    alert_t = 0;
    // Nerves (end of this file): a search that never sees the burglar is fruitless. A search that
    // starts because they just lost sight of the burglar (kind "sight") already saw them.
    // A redirect during a search (a noise heard while chasing a lost sighting) keeps search_saw.
    // The walk home ("back") is not a chase: a new noise then is a new, possibly fruitless search.
    search_saw = (_kind == "sight") || (_was != "" && _was != "back" && search_saw);
    glance_state = 0;     // no glance back over the shoulder yet
    listened = false;     // no listening at a wardrobe yet
    // "Hmm?" - only when it is news (not when an ongoing walk is just redirected, and not
    // over and over while the alarm has everyone hunting).
    if (_was != "turn" && _was != "go" && !global.alarm_on) {
        q_pop = 1;
        sfx(snd_hmm, box_cx(), box_cy());
        // (Not for a lamp errand: nothing was heard, and the "lamp" tip in scr_security covers it.)
        if (_kind != "lamp") {
            tip_try("search", "They heard something and will come and look. Move away, or throw a coin (C) to lead them off.");
            // "Hm? Who's there?" ... "THAT'S IT." (nerves) - not when they just saw the burglar
            if (_kind != "sight" && !search_saw) npc_bark(bark_line("start", jumpy, kind));
        }
    }
}

/// The o_wall instances (walls, furniture, safes, shut doors) this o_npc25 stands in right now.
function stealth_npc_touching() {
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = instance_place_list(x, y, o_wall, _list, false);
    var _out = [];
    for (var _i = 0; _i < _n; _i++) array_push(_out, _list[| _i]);
    return _out;
}

/// Run by an o_npc25: would its feet box hit something if it stood at (_nx, _ny)?
/// Walls, furniture, safes and shut doors block (all are o_wall or its children; an open door
/// has no collision box). The room's edges block too. Things listed in search_ignore (what it
/// stood in when the search started, like its bed) do not.
function stealth_npc_blocked(_nx, _ny) {
    static _list = ds_list_create();
    if (bbox_left + (_nx - x) < 0 || bbox_top + (_ny - y) < 0) return true;
    if (box_x2() + (_nx - x) > room_width || box_y2() + (_ny - y) > room_height) return true;
    ds_list_clear(_list);
    var _n = instance_place_list(_nx, _ny, o_wall, _list, false);
    var _hit = false;
    for (var _i = 0; _i < _n; _i++) {
        var _w = _list[| _i];
        var _skip = false;
        for (var _j = 0; _j < array_length(search_ignore); _j++) {
            if (search_ignore[_j] == _w) _skip = true;
        }
        if (!_skip) _hit = true;
    }
    return _hit;
}

/// Run by an o_npc25 before a step of (_mx, _my): an UNLOCKED shut door right ahead is opened
/// (with a creak). Locked doors stay shut and block the way (only patrols on their own route
/// unlock doors, see stealth_patrol_open_doors).
function stealth_search_open_doors(_mx, _my) {
    var _len = point_distance(0, 0, _mx, _my);
    if (_len <= 0) return;
    var _door = instance_place(x + _mx / _len * 12, y + _my / _len * 12, o_door25);
    if (_door != noone && !_door.locked && !_door.is_open) {
        with (_door) {
            door_open();
            sfx(snd_door_creak, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);
        }
    }
}

/// Run by an o_npc25: one step of walking towards (_tx, _ty) at _speed, sliding along walls
/// (each axis is tried on its own). Counts stuck_t up while it hardly moves.
/// Returns how far away the point was before the step (room pixels).
function stealth_npc_walk(_tx, _ty, _speed) {
    var _dx = _tx - box_cx();
    var _dy = _ty - box_cy();
    var _dist = point_distance(0, 0, _dx, _dy);
    if (_dist < 0.01) {
        walking = false;
        return 0;
    }
    var _step = min(_speed, _dist);
    var _mx = _dx / _dist * _step;
    var _my = _dy / _dist * _step;
    stealth_search_open_doors(_mx, _my);
    var _old_x = x;
    var _old_y = y;
    if (!stealth_npc_blocked(x + _mx, y)) x += _mx;
    if (!stealth_npc_blocked(x, y + _my)) y += _my;
    if (point_distance(_old_x, _old_y, x, y) < _step * 0.3) {
        stuck_t += 1;
    } else {
        stuck_t = 0;
    }
    view_target = point_direction(0, 0, _dx, _dy);
    walking = true;
    walk_t += 1;
    return _dist;
}

/// Run by an o_npc25 while walking to the spot: a breadcrumb every SEARCH_TRAIL_STEP pixels
/// (or right now if _always), so the way back can retrace the way there.
function stealth_search_crumb(_always) {
    if (array_length(trail) == 0) {
        array_push(trail, { x: box_cx(), y: box_cy() });
        return;
    }
    var _last = trail[array_length(trail) - 1];
    if (_always || point_distance(_last.x, _last.y, box_cx(), box_cy()) >= SEARCH_TRAIL_STEP) {
        if (point_distance(_last.x, _last.y, box_cx(), box_cy()) > 1) {
            array_push(trail, { x: box_cx(), y: box_cy() });
        }
    }
}

/// Run by an o_npc25: start looking around (at the spot, or where it got stuck).
/// _arrived: false when it gave up on the way - then it does not open a wardrobe from afar.
function stealth_search_look(_arrived) {
    search = "look";
    search_t = 0;
    relight_t = 0;
    walking = false;
    if (!_arrived) {
        search_wardrobe = noone;
        search_lamp = noone;   // gave up on the way to a lamp: no relighting from afar
    }
}

/// Run by an o_npc25: head back home along the breadcrumbs.
/// trail_start_len remembers how many breadcrumbs there were, for the glance back (nerves).
/// A lamp errand still open here was given up (stuck, or too long on the way): the lamp
/// stays noticed, so it is free darkness until the burglar switches it again.
function stealth_search_back() {
    search = "back";
    search_t = 0;
    trail_start_len = array_length(trail);   // a jumpy glance back comes half way home (jumpy_glance_step)
    stuck_t = 0;
    search_wardrobe = noone;
    search_lamp = noone;
}

/// Run by an o_npc25 back home: the search is over, the routine goes on.
/// A fruitless search (search_saw still false, no alarm, not a lamp errand) raises jumpy by 1.
/// Talkers and sleepers stand exactly on their spot again, facing the way they faced before.
/// A patrol is back on its route line and simply walks on to the point it was heading for.
function stealth_search_done() {
    // A fruitless search (they never saw the burglar) makes them jumpier, and they mutter about it.
    // Lamp errands raise it when the lamp is switched back on instead (npc_relight_step).
    // The line goes by the level BEFORE the raise: the first time is "Just the house settling.".
    if (!search_saw && !global.alarm_on && search_kind != "lamp") {
        var _was_jumpy = jumpy;
        jumpy_raise(1);
        npc_bark(bark_line("end", _was_jumpy, kind));
    }
    search = "";
    walking = false;
    stuck_t = 0;
    trail = [];
    search_ignore = [];
    lamp_errand_drop(search_lamp);   // ended early with the errand still open: free it again
    search_lamp = noone;
    alert_t = 0;
    if (kind != "patrol") {
        if (point_distance(box_cx(), box_cy(), home_x, home_y) < SEARCH_ARRIVE) {
            x += home_x - box_cx();
            y += home_y - box_cy();
        }
        view_target = base_dir;
    }
    if (kind == "sleeper") {
        // Eyes shut, yawning; lies down again 2 seconds later (stealth_sleeper_step).
        look_x = box_cx() + lengthdir_x(50, base_dir);
        look_y = box_cy() + lengthdir_y(50, base_dir);
        quiet_t = round(4 * game_get_speed(gamespeed_fps));
    }
}

/// Run by an o_npc25 in its Step event while search != "". See the top of this section.
function stealth_search_step() {
    var _fps = game_get_speed(gamespeed_fps);
    if (seeing) {
        // They can see the burglar: stand still and stare (losing sight restarts the search).
        search_saw = true;   // not a fruitless search (nerves: no jumpy raise at the end)
        walking = false;
        view_target = point_direction(box_cx(), box_cy(), look_x, look_y);
        return;
    }
    switch (search) {
        case "turn":
            walking = false;
            view_target = search_dir;
            search_t -= 1;
            if (search_t <= 0) search = "go";
            break;

        case "go":
            go_t += 1;
            var _left = stealth_npc_walk(search_x, search_y, SEARCH_SPEED);
            stealth_search_crumb(false);
            search_dir = view_target;
            // A burglar hiding in a wardrobe still has a box on the floor in front of it: a
            // searcher whose spot lies inside it stops in front, not on top of them.
            var _arrive = SEARCH_ARRIVE;
            if (stealth_player_hidden()) {
                var _sx = search_x;
                var _sy = search_y;
                with (o_player) {
                    if (point_distance(_sx, _sy, box_cx(), box_cy()) < 16) _arrive = SEARCH_ARRIVE + 20;
                }
            }
            if (_left <= _arrive) {
                stealth_search_look(true);
            } else if (stuck_t > SEARCH_STUCK_TIME * _fps || go_t > SEARCH_GO_MAX * _fps) {
                if (_left < 48) {
                    // Blocked right next to the spot (it is under a piece of furniture):
                    // close enough, look around here.
                    stealth_search_look(true);
                } else {
                    // Blocked (a wall, a locked door) or taking too long: give up and turn back.
                    stealth_search_back();
                }
            }
            break;

        case "look":
            // At a dark lamp (a "lamp" search): first stand at it and switch it back on.
            walking = false;
            if (npc_relight_step()) break;
            // Left, right, left, right... around the way they came.
            search_t += 1;
            var _swap = max(1, round(SEARCH_LOOK_SWAP * _fps));
            var _side = ((search_t div _swap) mod 2 == 0) ? 1 : -1;
            view_target = search_dir + _side * SEARCH_LOOK_TURN;
            // Jumpy people look around longer (jumpy_look_time: 3 s at level 0 = SEARCH_LOOK_TIME).
            if (search_t >= jumpy_look_time(jumpy) * _fps) {
                if (stealth_search_wardrobe_near()) {
                    search = "check";
                    search_t = 0;
                    with (search_wardrobe) sfx(snd_wardrobe_open, box_cx(), box_y2());
                } else if (!npc_listen_try()) {
                    // Nobody hiding right next to them (or they listened already): back home.
                    stealth_search_back();
                }
            }
            break;

        case "listen":
            // Stopped next to the wardrobe the burglar hides in, listening (npc_listen_step).
            npc_listen_step();
            break;

        case "check":
            // Opening the wardrobe they saw the burglar climb into.
            walking = false;
            search_t += 1;
            var _wx = box_cx();
            var _wy = box_cy();
            with (search_wardrobe) {
                _wx = box_cx();
                _wy = box_y2();
            }
            view_target = point_direction(box_cx(), box_cy(), _wx, _wy);
            if (search_t == round(SEARCH_CHECK_TIME * _fps * 0.5)) {
                var _found = false;
                var _box = search_wardrobe;
                with (o_player) {
                    if (hidden && hide_prop == _box) _found = true;
                }
                // listened (reset by stealth_search_start) at this wardrobe = the check came from
                // hearing them breathe, not from seeing them climb in
                if (_found) {
                    if (listened && listen_prop == _box) stealth_bust("They heard you breathing in the wardrobe", "breath");
                    else stealth_bust("Found you hiding in the wardrobe", "hiding");
                }
            }
            if (search_t >= SEARCH_CHECK_TIME * _fps) {
                with (search_wardrobe) sfx(snd_wardrobe_close, box_cx(), box_y2());
                stealth_search_back();
            }
            break;

        case "back":
            if (array_length(trail) == 0) {
                stealth_search_done();
                break;
            }
            // Jumpy enough: half way home, a look back over the shoulder (feet stay put).
            if (jumpy_glance_step()) break;
            var _crumb = trail[array_length(trail) - 1];
            var _away = stealth_npc_walk(_crumb.x, _crumb.y, SEARCH_BACK_SPEED);
            if (_away <= SEARCH_BACK_SPEED || stuck_t > SEARCH_STUCK_TIME * _fps) {
                // Reached this breadcrumb (or cannot: skip it, never teleport).
                array_pop(trail);
                stuck_t = 0;
            }
            break;
    }
}

/// Run by an o_npc25 done looking around: is the wardrobe it saw the burglar climb into
/// (search_wardrobe) right here, so it can open it? From further away it does not bother.
function stealth_search_wardrobe_near() {
    if (search_wardrobe == noone || !instance_exists(search_wardrobe)) return false;
    var _mx = box_cx();
    var _wx = 0;
    var _wy = 0;
    with (search_wardrobe) {
        _wx = clamp(_mx, bbox_left, box_x2());
        _wy = box_y2();
    }
    return point_distance(box_cx(), box_cy(), _wx, _wy) < 80;
}

/// Half the width of this o_npc25's vision cone: a bit wider while it is searching, and wider
/// still the jumpier they are (jumpy_view_extra: SEARCH_VIEW_EXTRA at level 0).
function stealth_npc_view_half() {
    if (search != "") return STEALTH_VIEW_HALF + jumpy_view_extra(jumpy);
    return STEALTH_VIEW_HALF;
}


// ============================================================== hiding (o_player)

/// Is the burglar hiding in a wardrobe right now?
function stealth_player_hidden() {
    var _hidden = false;
    with (o_player) _hidden = hidden;
    return _hidden;
}

/// Run by o_player (2.5D houses): the closest wardrobe or tall cabinet (an o_prop25 whose
/// look.hide is true, see style25_catalog) that the burglar can climb into: standing in front of
/// (below) it, within reach, no wall in between. Not in the hideout. Returns it, or noone.
function player_find_hide() {
    if (room == hideout) return noone;
    var _px = box_cx();
    var _py = box_cy();
    var _best = pickup_range;
    var _found = noone;
    with (o_prop25) {
        if (look.hide && !no_hide) {
            var _cx = clamp(_px, bbox_left, box_x2());
            var _cy = box_y2();
            var _dist = point_distance(_px, _py, _cx, _cy);
            if (_py > _cy && _dist < _best && player_can_reach(_px, _py, _cx, _cy, noone)) {
                _best = _dist;
                _found = id;
            }
        }
    }
    if (_found != noone) tip_try("hide", "E: hide. Nobody sees you inside - unless they watched you climb in.");   // First Night (scr_game)
    return _found;
}

/// Run by o_player: climb into the wardrobe _prop. Anyone who sees the burglar right now
/// remembers it: when they come looking (they lose sight of the burglar, so they search where
/// they last saw them), they open that wardrobe (see stealth_search_step, "check").
function player_hide(_prop) {
    hidden = true;
    hide_prop = _prop;
    breath = 1;              // a full breath (breath_step, end of this file)
    breath_hold = false;
    global.breath_heart = 0;
    target = noone;
    use_target = noone;
    hide_target = noone;
    with (_prop) sfx(snd_wardrobe_open, box_cx(), box_y2());
    with (o_npc25) {
        if (seeing) search_wardrobe = _prop;
    }
}

/// Run by o_player: climb out of the wardrobe again. Not while someone awake stands right
/// where the burglar would step out (that would be an instant bust): then the door stays shut
/// and a "Someone is right outside" note shows (player_unhide_blocked, player_draw_hidden).
function player_unhide() {
    if (player_unhide_blocked()) return;
    if (instance_exists(hide_prop)) {
        with (hide_prop) sfx(snd_wardrobe_close, box_cx(), box_y2());
    }
    hidden = false;
    hide_prop = noone;
    breath = 1;
    breath_hold = false;
    global.breath_heart = 0;
}

/// Run by o_player while hiding: does an awake o_npc25 overlap the burglar's box (where they
/// would step out)?
function player_unhide_blocked() {
    var _blocked = false;
    with (o_npc25) {
        if (stealth_npc_awake() && place_meeting(x, y, other)) _blocked = true;
    }
    return _blocked;
}

/// Run by o_player in Draw End while hiding: two eyes peeking out of the wardrobe's door
/// (so you can see where you are; squeezed shut while holding your breath), the breath bar
/// above them (nerves, end of this file) and the "E Leave" prompt above it.
/// Uses: hide_prop, breath, breath_hold.
function player_draw_hidden() {
    if (!instance_exists(hide_prop)) return;
    var _x = 0;
    var _y = 0;
    var _top = 0;
    with (hide_prop) {
        _x = round((art_x1 + art_x2) / 2 / S25) * S25;
        _y = round((art_y1 + (art_y2 - art_y1) * 0.35) / S25) * S25;
        _top = art_y1;
    }
    var _e = S25;
    // A dark gap in the door with two eyes that blink now and then
    draw_box(_x - 5 * _e, _y - 2 * _e, _x + 5 * _e, _y + 2 * _e, make_color_rgb(28, 18, 21), 0.95);   // INK (ART_DIRECTION.md)
    var _blink = ((current_time div 100) mod 30 == 0);
    if (breath_hold) {
        // Holding your breath: eyes squeezed to a 1 art px slit
        draw_box(_x - 3 * _e, _y, _x - _e, _y + _e, c_white, 1);
        draw_box(_x + _e, _y, _x + 3 * _e, _y + _e, c_white, 1);
        draw_box(_x - 2 * _e, _y, _x - _e, _y + _e, HUD_DARK, 1);
        draw_box(_x + 2 * _e, _y, _x + 3 * _e, _y + _e, HUD_DARK, 1);
    } else if (!_blink) {
        draw_box(_x - 3 * _e, _y - _e, _x - _e, _y + _e, c_white, 1);
        draw_box(_x + _e, _y - _e, _x + 3 * _e, _y + _e, c_white, 1);
        draw_box(_x - 2 * _e, _y - _e, _x - _e, _y + _e, HUD_DARK, 1);
        draw_box(_x + 2 * _e, _y - _e, _x + 3 * _e, _y + _e, HUD_DARK, 1);
    }
    // The breath bar above the eyes, while someone listens or the breath is not full (breath_bar_draw)
    if (breath_listener(hide_prop) != noone || breath < 1) breath_bar_draw(_x, _y - 4 * _e);
    if (!global.busted && !global.escaped) {
        // Someone listening at this wardrobe: always say what Shift does (tips stop after a few runs).
        // (The key boxes of prompt_draw fit one letter, so "Shift" goes in the text.)
        var _listen = (breath_listener(hide_prop) != noone);
        if (player_unhide_blocked()) {
            // Someone stands right outside: leaving now would walk into them. Dimmed prompt.
            if (_listen) prompt_draw(_x, _top - 16, [""], ["Hold Shift: hold your breath"], [c_white]);
            else prompt_draw(_x, _top - 16, [""], ["Someone is right outside"], [c_gray]);
        } else if (_listen) {
            prompt_draw(_x, _top - 16, ["", "E"], ["Hold Shift: hold your breath", "Leave"], [c_white, c_white]);
        } else {
            prompt_draw(_x, _top - 16, ["E"], ["Leave"], [c_white]);
        }
    }
}

/// Run by o_player in Draw End: "E Hide" over the wardrobe in reach.
function player_draw_hide_prompt() {
    if (!instance_exists(hide_target)) return;
    if (global.busted || global.escaped) return;
    var _x = 0;
    var _top = 0;
    with (hide_target) {
        _x = (art_x1 + art_x2) / 2;
        _top = art_y1;
    }
    prompt_draw(_x, _top - 16, ["E"], ["Hide"], [c_white]);
}


// ============================================================== coins (o_player, o_stealth25)

/// How many coins are left in this house (0 outside a house).
function coins_left() {
    if (!house_active()) return 0;
    if (!variable_struct_exists(global.house, "coins")) return 0;
    return global.house.coins;
}

/// Run by o_player every Step in a 2.5D house (o_player Step_0). Tap C: a coin flies the way the
/// burglar faces, up to COIN_RANGE pixels over furniture, stopping before the first wall or shut
/// door. Hold C (COIN_TAP_FRAMES or more): aim. The burglar stands still, WASD turns them, the
/// distance swings long-short-long, and the earshot ring and marks show who would hear it
/// (coin_aim_update, coin_aim_draw). Let go of C to throw at the aim point.
/// Uses: coin_hold, coin_aim, coin_aim_t, coin_cd, coin_aim_x, coin_aim_y, coin_hear, facing.
function player_coin_step() {
    if (coin_cd > 0) coin_cd -= 1;
    if (room == hideout || coins_left() <= 0) {
        coin_aim_reset();
        return;
    }
    // Climbed into a wardrobe or started picking a lock this very step: no throw.
    if (hidden || instance_exists(o_lockpick)) {
        coin_aim_reset();
        return;
    }
    var _key = ord("C");
    if (coin_pressed && coin_cd <= 0) {   // o_player Step: C pressed, or tapped during a hitstop just over
        coin_hold = 1;
    } else if (coin_hold > 0 && keyboard_check(_key)) {
        coin_hold += 1;
    }
    if (coin_hold <= 0) return;

    if (keyboard_check(_key)) {
        // Still held: a long hold turns into aiming.
        if (coin_hold >= COIN_TAP_FRAMES) {
            coin_aim = true;
            coin_aim_t += 1;
            coin_aim_update();
        }
        return;
    }

    // Let go of C: throw.
    if (coin_aim) {
        coin_throw_to(coin_aim_x, coin_aim_y);
    } else {
        // A tap: the way you face, as far as it goes (the throw from before aiming existed).
        var _x = box_cx();
        var _y = box_cy();
        var _len = max(0, stealth_ray_length(_x, _y, facing, perk_coin_range()) - 8);   // COIN_RANGE, more with Rubber Coins (scr_run)
        coin_throw_to(_x + lengthdir_x(_len, facing), _y + lengthdir_y(_len, facing));
    }
    coin_cd = COIN_COOLDOWN;
    coin_aim_reset();
}

/// Run by o_stealth25 every End Step: coins in the air fly on; the moment one lands it makes a
/// noise there (people go to look); it then glints on the floor for a second and is gone.
function coins_step() {
    var _keep = [];
    for (var _i = 0; _i < array_length(coins); _i++) {
        var _c = coins[_i];
        _c.t += 1;
        if (_c.t == _c.life) {
            sfx(snd_coin_land, _c.x2, _c.y2);
            if (!stealth_paused()) stealth_noise(_c.x2, _c.y2, perk_coin_radius(), COIN_NOISE_LOUD);   // COIN_NOISE_RADIUS, more with Rubber Coins
        }
        if (_c.t < _c.life + 60) array_push(_keep, _c);
    }
    coins = _keep;
}

/// Run by o_stealth25 in its Draw event: each coin flying in an arc (with its shadow on the
/// floor), then a small glint where it landed.
function coins_draw() {
    for (var _i = 0; _i < array_length(coins); _i++) {
        var _c = coins[_i];
        var _f = min(1, _c.t / _c.life);
        var _x = lerp(_c.x1, _c.x2, _f);
        var _y = lerp(_c.y1, _c.y2, _f);
        var _h = sin(_f * pi) * 30;   // height of the arc
        if (_f < 1) {
            draw_box(_x - 2, _y - 1, _x + 2, _y + 1, c_black, 0.35);                  // shadow
            draw_box(_x - 3, _y - _h - 3, _x + 3, _y - _h + 3, HUD_GOLD, 1);          // the coin
            draw_box(_x - 1, _y - _h - 3, _x + 1, _y - _h - 1, c_white, 0.9);
        } else {
            var _a = 1 - (_c.t - _c.life) / 60;
            draw_box(_x - 2, _y - 2, _x + 2, _y + 2, HUD_GOLD, _a);
            if ((current_time div 120) mod 2 == 0) draw_box(_x - 1, _y - 5, _x + 1, _y + 5, c_white, 0.6 * _a);
        }
    }
}


// ============================================================== aimed coins (o_player, o_stealth25)

/// Run by o_player: throw a coin from the burglar to (_lx, _ly). Uses one of the house's coins;
/// o_stealth25 flies it (coins) and makes the noise where it lands (coins_step).
function coin_throw_to(_lx, _ly) {
    global.house.coins -= 1;
    var _x = box_cx();
    var _y = box_cy();
    sfx(snd_coin_throw);
    var _life = max(1, round(COIN_FLIGHT * game_get_speed(gamespeed_fps)));
    with (o_stealth25) array_push(coins, { x1: _x, y1: _y, x2: _lx, y2: _ly, t: 0, life: _life });
}

/// Run by o_player: stop aiming without throwing (hiding, picking a lock, busted, results...).
function coin_aim_reset() {
    coin_aim = false;
    coin_hold = 0;
    coin_aim_t = 0;
    coin_hear = [];
}

/// Run by o_player every step while aiming: where the coin would land (coin_aim_x, coin_aim_y)
/// and who would hear it there (coin_hear, the ids of those o_npc25).
/// The distance swings from COIN_RANGE in to COIN_AIM_MIN and back in COIN_AIM_TIME seconds
/// each way. It starts long, so letting go early throws as far as a tap would (a short first
/// swing would drop the coin at the burglar's feet). It stops short of the first wall like a tap.
function coin_aim_update() {
    var _x = box_cx();
    var _y = box_cy();
    var _swing = coin_aim_t / (COIN_AIM_TIME * game_get_speed(gamespeed_fps));
    var _pingpong = abs(1 - (_swing mod 2));   // 1 -> 0 -> 1 -> 0 ... (starts long, so an early release throws far like a tap)
    var _range = perk_coin_range();     // COIN_RANGE, more with Rubber Coins (scr_run)
    var _radius = perk_coin_radius();   // COIN_NOISE_RADIUS, more with Rubber Coins
    var _len = COIN_AIM_MIN + (_range - COIN_AIM_MIN) * _pingpong;
    _len = min(_len, max(0, stealth_ray_length(_x, _y, facing, _range) - 8));
    var _lx = _x + lengthdir_x(_len, facing);
    var _ly = _y + lengthdir_y(_len, facing);
    coin_aim_x = _lx;
    coin_aim_y = _ly;
    var _hear = [];
    with (o_npc25) {
        if (stealth_npc_would_hear(_lx, _ly, _radius)) array_push(_hear, id);
    }
    coin_hear = _hear;
}

/// Is the o_npc25 _who on the aiming burglar's coin_hear list (would it hear the coin)?
/// Kept for older code: stealth_preview_hears covers the coin and the knock.
function coin_aim_hears(_who) {
    return stealth_preview_hears(_who);
}

/// Would the o_npc25 _who hear what the burglar is previewing right now: the coin being aimed
/// (coin_hear) or the knock being held (knock_hear)? Used by stealth_npc_draw_marks for the extra
/// "?" / "z!" mark. Both lists are made with stealth_npc_would_hear, so the marks never lie.
function stealth_preview_hears(_who) {
    if (stealth_paused()) return false;   // busted / results: the preview is over (o_player resets it next step)
    var _in = false;
    with (o_player) {
        if (variable_instance_exists(id, "coin_hear") && coin_aim && array_contains(coin_hear, _who)) _in = true;
        if (variable_instance_exists(id, "knock_hear") && knock_aim && array_contains(knock_hear, _who)) _in = true;
    }
    return _in;
}

/// Run by o_stealth25 in its Draw event (before coins_draw), only while the burglar aims a coin:
/// the arc the coin would fly (12 gold dots), a white cross where it lands, and the earshot ring.
/// The ring is exact for the hearing rule (stealth_npc_would_hear): someone closer than half
/// COIN_NOISE_RADIUS always hears it; further out only with no wall or shut door in between. So
/// along each direction the ring sits at max(R / 2, how far a ray gets before a wall). Solid where
/// it reaches the full radius, dashed where a wall cuts it short.
function coin_aim_draw() {
    var _aiming = false;
    var _x1 = 0;
    var _y1 = 0;
    var _lx = 0;
    var _ly = 0;
    with (o_player) {
        if (variable_instance_exists(id, "coin_aim") && coin_aim) {
            _aiming = true;
            _x1 = box_cx();
            _y1 = box_cy();
            _lx = coin_aim_x;
            _ly = coin_aim_y;
        }
    }
    if (!_aiming || stealth_paused()) return;
    var _e = S25;

    // The arc: 12 dots (2 x 2 art px), raised like a flying coin (see coins_draw)
    for (var _k = 1; _k <= 12; _k++) {
        var _f = _k / 12;
        var _dx = round(lerp(_x1, _lx, _f) / _e) * _e;
        var _dy = round((lerp(_y1, _ly, _f) - sin(_f * pi) * 30) / _e) * _e;
        draw_box(_dx - _e, _dy - _e, _dx + _e, _dy + _e, HUD_GOLD, 0.7);
    }

    // The landing cross: 5 art px arms round a 1 art px middle
    var _cx = round(_lx / _e) * _e;
    var _cy = round(_ly / _e) * _e;
    draw_box(_cx - 5 * _e, _cy, _cx + 6 * _e, _cy + _e, c_white, 0.9);
    draw_box(_cx, _cy - 5 * _e, _cx + _e, _cy, c_white, 0.9);
    draw_box(_cx, _cy + _e, _cx + _e, _cy + 6 * _e, c_white, 0.9);

    // The earshot ring
    stealth_earshot_ring_draw(_lx, _ly, perk_coin_radius());   // COIN_NOISE_RADIUS, more with Rubber Coins (scr_run)
}

/// The earshot ring of a sound made at (_cx, _cy) that carries _r_full room pixels (the coin aim
/// and the knock preview). Exact for the hearing rule (stealth_npc_would_hear): someone closer
/// than half _r_full always hears it; further out only with no wall or shut door in between.
/// So along each of 48 directions the ring sits at max(R / 2, how far a ray gets before a wall).
/// Solid where it reaches the full radius, dashed where a wall cuts it short. Additive, faint.
function stealth_earshot_ring_draw(_cx, _cy, _r_full) {
    var _e = S25;
    var _segs = 48;
    var _rs = [];
    for (var _i = 0; _i <= _segs; _i++) {
        var _r = max(_r_full / 2, stealth_ray_length(_cx, _cy, 360 * _i / _segs, _r_full));
        _rs[_i] = round(_r / _e) * _e;
    }
    gpu_set_blendmode(bm_add);
    for (var _i = 0; _i < _segs; _i++) {
        var _a1 = 360 * _i / _segs;
        var _a2 = 360 * (_i + 1) / _segs;
        var _full = (_rs[_i] >= _r_full && _rs[_i + 1] >= _r_full);
        if (!_full && _i mod 2 == 1) continue;   // dashed where a wall cuts it short
        draw_set_alpha(_full ? 0.25 : 0.18);
        draw_line_width_colour(_cx + lengthdir_x(_rs[_i], _a1), _cy + lengthdir_y(_rs[_i], _a1),
            _cx + lengthdir_x(_rs[_i + 1], _a2), _cy + lengthdir_y(_rs[_i + 1], _a2), 2, STEALTH_RING, STEALTH_RING);
    }
    draw_set_alpha(1);
    gpu_set_blendmode(bm_normal);
}


// ============================================================== the knuckle knock (o_player, o_stealth25)
//
// Q next to a wall or a shut door: knock on it. The opposite of a coin: it calls people TO you.
// Everyone awake within KNOCK_RADIUS (half that through a wall or shut door) gets a full "?" and
// comes to look where you stood (stealth_noise -> stealth_npc_hear -> the o_npc25 Step starts the
// search). Sleepers lying down never hear it, so it never costs the GHOST badge. Free and
// unlimited, KNOCK_COOLDOWN frames between knocks, not during the alarm.
// Tap Q: knock at once (on letting go). Hold Q (KNOCK_TAP_FRAMES or longer): the earshot ring and
// a "?" over everyone who would come; let go to knock, move to call it off.

/// Run by o_player: stop a knock being held, without knocking.
function knock_reset() {
    knock_hold = 0;
    knock_aim = false;
    knock_hear = [];
}

/// Run by o_player: is there a wall or a shut door right in front of the burglar to knock on?
/// A line from the middle of the feet box the way they face, as long as half the feet box in that
/// direction plus KNOCK_REACH. Walls (o_wall25) and shut doors (o_door25: an open door has no
/// collision box) only - never furniture (o_prop25).
function player_knock_wall() {
    var _x = box_cx();
    var _y = box_cy();
    var _half_w = abs(sprite_width) / 2;    // the feet box: 22 x 12 room px in a 2.5D house
    var _half_h = abs(sprite_height) / 2;
    var _half = abs(lengthdir_x(_half_w, facing)) + abs(lengthdir_y(_half_h, facing));
    var _len = _half + KNOCK_REACH;
    var _ex = _x + lengthdir_x(_len, facing);
    var _ey = _y + lengthdir_y(_len, facing);
    if (collision_line(_x, _y, _ex, _ey, o_wall25, false, true) != noone) return true;
    if (collision_line(_x, _y, _ex, _ey, o_door25, false, true) != noone) return true;
    return false;
}

/// Run by o_player every Step in a 2.5D room (o_player Step_0, right after player_coin_step).
/// Q pressed next to a wall starts a knock; held for KNOCK_TAP_FRAMES it shows who would come
/// (knock_hear, drawn by knock_aim_draw and stealth_npc_draw_marks); letting go knocks.
/// Moving while the preview shows, or walking away from the wall, calls the knock off.
/// Uses: knock_hold, knock_aim, knock_cd, knock_block, knock_hear, knock_can, facing,
/// coin_hold, coin_aim, hidden.
function player_knock_step() {
    // knock_cd counts down at the top of o_player Step_0 (so it runs on while hidden or picking).
    knock_can = false;
    if (room == hideout || !house_active() || global.alarm_on) {
        knock_reset();
        return;
    }
    // Busy with a coin, hiding, or Q just closed a lockpick / the hideout menu: no knock.
    if (coin_hold > 0 || coin_aim || hidden || knock_block > 0) {
        knock_reset();
        return;
    }
    knock_can = player_knock_wall();
    if (knock_can) player_knock_tip();

    var _key = ord("Q");
    if (knock_pressed && knock_hold <= 0 && knock_can && knock_cd <= 0) {   // Q, or a Q kept from a hitstop
        knock_hold = 1;
    } else if (knock_hold > 0 && keyboard_check(_key)) {
        knock_hold += 1;
    }
    if (knock_hold <= 0) return;

    // Any movement key while Q is held (tap or preview), or no wall in front any more: called off, no knock.
    if (!knock_can || player_move_input()) {
        knock_reset();
        return;
    }

    if (keyboard_check(_key)) {
        // Still held: a long hold shows the preview.
        if (knock_hold >= KNOCK_TAP_FRAMES) {
            knock_aim = true;
            var _x = box_cx();
            var _y = box_cy();
            var _hear = [];
            with (o_npc25) {
                if (stealth_npc_would_hear(_x, _y, KNOCK_RADIUS, false, noone, true)) array_push(_hear, id);
            }
            knock_hear = _hear;
        }
        return;
    }

    // Let go of Q: knock. Only people who are awake hear it (sleepers never wake, no GHOST cost).
    stealth_noise(box_cx(), box_cy(), KNOCK_RADIUS, KNOCK_LOUD, false, noone, true);
    sfx(snd_knock, box_cx(), box_cy());
    knock_cd = KNOCK_COOLDOWN;
    knock_reset();
}

/// True while any WASD or arrow key is held. The knock is called off by it, and the "Q Knock"
/// prompt hides while it is true (pushing into a wall keeps facing on the wall, but Q would do nothing).
function player_move_input() {
    return keyboard_check(vk_left) || keyboard_check(vk_right) || keyboard_check(vk_up) || keyboard_check(vk_down)
        || keyboard_check(ord("A")) || keyboard_check(ord("D")) || keyboard_check(ord("W")) || keyboard_check(ord("S"));
}

/// Run by o_player while it could knock: the First Night tip, the first time someone awake who
/// does not see the burglar is close enough (1.5 x KNOCK_RADIUS) for a knock to matter.
function player_knock_tip() {
    if (!variable_global_exists("save") || global.save.runs >= TIP_RUNS) return;   // tip_try would return anyway: skip the search
    var _x = box_cx();
    var _y = box_cy();
    var _near = false;
    with (o_npc25) {
        if (stealth_npc_awake() && !seeing && point_distance(_x, _y, box_cx(), box_cy()) < 1.5 * KNOCK_RADIUS) _near = true;
    }
    if (_near) tip_try("knock", "Stand still by a wall and press Q: knock to call someone over. Then slip away or hide.");   // First Night (scr_game)
}

/// Run by o_player in Draw End (2.5D rooms): a small "Q Knock" prompt over the burglar while a
/// knock is possible and nothing else is in reach. Only in the first TIP_RUNS runs (a reminder
/// for new players, like the tips).
function player_draw_knock_prompt() {
    if (!knock_can || knock_cd > 0 || knock_aim) return;
    if (instance_exists(target) || instance_exists(use_target) || instance_exists(hide_target)) return;
    if (coin_aim || coin_hold > 0 || hidden) return;
    if (player_move_input()) return;   // Q only knocks standing still: show the prompt only then
    if (global.busted || global.escaped) return;
    if (!variable_global_exists("save") || global.save.runs >= TIP_RUNS) return;
    // Not while a CLOSE CALL popup rises through this spot (nerve_close_call; 55 = o_popup's life)
    if (variable_global_exists("house") && is_struct(global.house)
        && variable_struct_exists(global.house, "nerve_pop")
        && global.time_frames - global.house.nerve_pop < 55) return;
    // Above the burglar's head (the burglar is 23 art px = 46 room px tall, standing on box_y2)
    prompt_draw(box_cx(), box_y2() - 46 - 16, ["Q"], ["Knock"], [c_white]);
}

/// Run by o_stealth25 in its Draw event (right after coin_aim_draw), only while the burglar holds
/// Q long enough: the knock's earshot ring round the burglar and a small white dot where they knock.
function knock_aim_draw() {
    var _aiming = false;
    var _x = 0;
    var _y = 0;
    with (o_player) {
        if (variable_instance_exists(id, "knock_aim") && knock_aim) {
            _aiming = true;
            _x = box_cx();
            _y = box_cy();
        }
    }
    if (!_aiming || stealth_paused()) return;
    var _e = S25;
    var _dx = round(_x / _e) * _e;
    var _dy = round(_y / _e) * _e;
    draw_box(_dx - _e, _dy - _e, _dx + _e, _dy + _e, c_white, 0.9);   // 2 x 2 art px
    stealth_earshot_ring_draw(_x, _y, KNOCK_RADIUS);
}


// ============================================================== nerves: jumpy guards, barks, holding your breath (1.0)
//
// JUMPY: every person (o_npc25) has a nerve level `jumpy` from 0 to JUMPY_MAX for this house.
//   +1 for every fruitless search (stealth_search_done: they never saw the burglar) and for every
//   lamp they switch back on (npc_relight_step). -1 after JUMPY_CALM_TIME seconds of calm (nothing
//   heard, not searching). The higher it is, the longer they look around (jumpy_look_time), the
//   wider their cone while searching (jumpy_view_extra), from level 2 a glance back over the
//   shoulder half way home (jumpy_glance_step), and at level 3 patrols walk faster. Gentle first
//   nights (map_gentle_run) stop at JUMPY_GENTLE_MAX. 1-3 orange pips under the head marks show it.
// BARKS: short speech bubbles (npc_bark): when a search starts, when a fruitless one ends, when a
//   lamp is switched back on, and when they stop to listen. One on screen at a time.
// HOLD YOUR BREATH: a searcher who ends a look in the same room as the wardrobe the burglar hides
//   in, not too far from it (listen_dist, no wall or shut door between), and who did not see them
//   climb in, creeps over to it and LISTENS (npc_listen_try / npc_listen_step). Hold
//   Shift to hold your breath (breath_step); breathing (or a gasp when the breath runs out) gets
//   the wardrobe opened. Holding until they give up pays one close call through the brush rule
//   (nerve_step in scr_score), never from here.

#macro JUMPY_MAX          3      // highest nerve level
#macro JUMPY_CALM_TIME    25     // seconds without a "?" and without searching before the level drops by 1
#macro JUMPY_GENTLE_MAX   1      // gentle first nights (map_gentle_run): never above this
#macro JUMPY_GLANCE_LEVEL 2      // from this level: a glance back over the shoulder on the way home
#macro JUMPY_GLANCE_TIME  30     // frames of that glance
#macro JUMPY_PATROL_LEVEL 3      // from this level patrols walk faster ...
#macro JUMPY_PATROL_SPEED 1.4    // ... at this speed (room pixels per step; normal 1.2)
#macro JUMPY_PIP_DIST     300    // the pips show while the burglar is this close (room pixels)
#macro JUMPY_PIP_COL      STEALTH_ORANGE
#macro BARK_TIME          96     // frames a bark stays up (1.6 s)
#macro BARK_GAP           240    // frames before the same person barks again
#macro BARK_DIST          520    // room pixels: further from the burglar than this, they say nothing
#macro BARK_PX            11     // text size of a bark (room pixels; the talker "..." is 10, prompts 12)
#macro BARK_MAX_CHARS     28     // the longest bark line (tools/search_sim.py checks the tables)
#macro BREATH_HOLD        2.2    // seconds a full breath lasts while Shift is held
#macro BREATH_HOLD_GENTLE 3.0    // the same on gentle first nights (map_gentle_run)
#macro BREATH_REFILL      1.5    // seconds to refill an empty breath while not holding
#macro LISTEN_TIME        1.6    // seconds a searcher listens at a wardrobe (at jumpy 0) ...
#macro LISTEN_JUMPY       0.2    // ... plus this per jumpy level (level 3: 2.2 s = a full breath)
#macro LISTEN_DIST        240    // room pixels, person box centre to burglar box centre: they come over to listen (jumpy 0) ...
#macro LISTEN_DIST_JUMPY  15     // ... plus this per jumpy level (level 3: 285)
#macro LISTEN_STAND       28     // they creep over until their box centre is this close to the burglar's ...
#macro LISTEN_NEAR        40     // ... or, stuck on the way, listen from where they are if closer than this
                                 //   (< NERVE_HIDE_DIST in scr_score: a listen is always a hidden brush)
#macro LISTEN_CREEP_SPEED 1.2    // room pixels per step while creeping over (careful, like walking back)
#macro LISTEN_CREEP_MAX   4      // seconds of creeping over at most
#macro BREATH_LEAK        0.012  // what a listener hears per frame while you breathe (1 = they open it)
#macro GASP_RADIUS        60     // how far a gasp is heard (room pixels)
#macro GASP_LOUD          1      // a gasp fills the "?" at once
#macro BREATH_COL         make_color_rgb(170, 210, 255)

/// How long (seconds) a person at nerve level _lvl looks around at the spot.
/// Level 0 is SEARCH_LOOK_TIME (3 s).
function jumpy_look_time(_lvl) {
    var _times = [SEARCH_LOOK_TIME, 3.75, 4.5, 5];
    return _times[clamp(_lvl, 0, JUMPY_MAX)];
}

/// How many degrees (each side) the vision cone of a searcher at nerve level _lvl widens.
/// Level 0 is SEARCH_VIEW_EXTRA (10).
function jumpy_view_extra(_lvl) {
    var _extra = [SEARCH_VIEW_EXTRA, 13, 16, 20];
    return _extra[clamp(_lvl, 0, JUMPY_MAX)];
}

/// Run by an o_npc25: _n levels jumpier (at most JUMPY_MAX, or JUMPY_GENTLE_MAX on a gentle
/// first night), and the calm timer starts again. Uses: jumpy, calm_t.
function jumpy_raise(_n) {
    var _cap = map_gentle_run() ? JUMPY_GENTLE_MAX : JUMPY_MAX;
    jumpy = min(_cap, jumpy + _n);
    calm_t = 0;
}

/// Run by o_npc25 in its Step event (not while stealth_paused): calming down, the patrol's
/// walking speed, the bark gap, and the bark on screen counting down if it is theirs.
/// Uses: jumpy, calm_t, heard, search, kind, walk_speed, walk_base, bark_gap.
function jumpy_step() {
    var _fps = game_get_speed(gamespeed_fps);
    // Calm: nothing heard and not searching. Every JUMPY_CALM_TIME seconds of it: one level down.
    if (heard <= 0 && search == "") {
        calm_t += 1;
    } else {
        calm_t = 0;
    }
    if (calm_t >= JUMPY_CALM_TIME * _fps && jumpy > 0) {
        jumpy -= 1;
        calm_t = 0;
    }
    // Very jumpy patrols walk their route faster.
    if (kind == "patrol") {
        walk_speed = (jumpy >= JUMPY_PATROL_LEVEL) ? JUMPY_PATROL_SPEED : walk_base;
    }
    bark_gap = max(0, bark_gap - 1);
    if (npc_barking()) global.bark_t -= 1;
}

/// Run by an o_npc25 in the "back" part of a search: from JUMPY_GLANCE_LEVEL on, once per search,
/// when half of the breadcrumbs home are walked (trail_start_len, set by stealth_search_back),
/// they stop and look back over the shoulder at the spot for JUMPY_GLANCE_TIME frames.
/// The feet never move during the glance. Returns true while glancing (no walking this step).
/// Uses: glance_state (0 not yet, 1 glancing, 2 done), glance_t, jumpy, trail, trail_start_len.
function jumpy_glance_step() {
    if (glance_state == 0 && jumpy >= JUMPY_GLANCE_LEVEL && array_length(trail) * 2 <= trail_start_len) {
        glance_state = 1;
        glance_t = JUMPY_GLANCE_TIME;
    }
    if (glance_state != 1) return false;
    walking = false;
    view_target = point_direction(box_cx(), box_cy(), search_x, search_y);
    glance_t -= 1;
    if (glance_t <= 0) glance_state = 2;   // done: the walk home goes on next step
    return true;
}

/// Run by an o_npc25 in Draw End (stealth_npc_draw_marks): 1-3 orange pips (2 x 2 art px, with
/// a dark outline) in a row just under the marks at _mark_y, while jumpy >= 1 and the burglar
/// is within JUMPY_PIP_DIST. Uses: jumpy.
function jumpy_pips_draw(_cx, _mark_y) {
    if (jumpy < 1) return;
    var _ex = box_cx();
    var _ey = box_cy();
    var _dist = infinity;
    with (o_player) _dist = point_distance(_ex, _ey, box_cx(), box_cy());
    if (_dist > JUMPY_PIP_DIST) return;
    var _e = S25;
    var _n = min(jumpy, JUMPY_MAX);
    var _w = 3 * _n + 1;   // art px: a 1 px outline round and between the 2 px pips
    var _x1 = round(_cx / _e) * _e - floor(_w / 2) * _e;
    var _y1 = round(_mark_y / _e) * _e + _e;
    draw_box(_x1, _y1, _x1 + _w * _e, _y1 + 4 * _e, STEALTH_INK_CHAR, 1);
    for (var _k = 0; _k < _n; _k++) {
        var _px = _x1 + (1 + 3 * _k) * _e;
        draw_box(_px, _y1 + _e, _px + 2 * _e, _y1 + 3 * _e, JUMPY_PIP_COL, 1);
    }
}

/// The bark line for _event ("start", "end", "lamp" or "listen") at nerve level _lvl for a person
/// of kind _kind (sleepers blame the cat when a search ends). "end" and "lamp" are called with
/// the level from just BEFORE their raise (else level 0's line could never show: a raise always
/// leaves 1 or more), so the line counts the times: "Just the house settling." the first time.
/// Every table has JUMPY_MAX + 1 lines (tools/search_sim.py checks it, and their length).
function bark_line(_event, _lvl, _kind) {
    var _lines = [];
    switch (_event) {
        case "start":
            _lines = ["Hm? Who's there?", "Again?", "I heard that.", "THAT'S IT."];
            break;
        case "end":
            if (_kind == "sleeper") {
                _lines = ["Stupid cat.", "That cat again...", "...that's no cat.", "...that's no cat."];
            } else {
                _lines = ["Just the house settling.", "Second time tonight...", "Somebody's here. I know it.", "Next time I'm ready."];
            }
            break;
        case "lamp":
            _lines = ["Who turned this off?", "Off AGAIN?", "Off AGAIN?", "Off AGAIN?"];
            break;
        case "listen":
            _lines = ["...hello?", "...hello?", "...hello?", "...hello?"];
            break;
        default:
            return "";
    }
    return _lines[clamp(_lvl, 0, array_length(_lines) - 1)];
}

/// The bark slot (one bark on screen at a time): made the first time it is needed, and emptied
/// when the room changes. global.bark_who (the person, or noone), global.bark_text, global.bark_t
/// (frames left), global.bark_room.
function bark_slot_ready() {
    if (!variable_global_exists("bark_who") || global.bark_room != room) {
        global.bark_who = noone;
        global.bark_text = "";
        global.bark_t = 0;
        global.bark_room = room;
    }
}

/// Is this o_npc25's bark on screen right now?
function npc_barking() {
    bark_slot_ready();
    return (global.bark_who == id && global.bark_t > 0);
}

/// Run by an o_npc25: say _text in a speech bubble for BARK_TIME frames. Not during the alarm,
/// once busted or paused, within BARK_GAP frames of their last bark, or further than BARK_DIST
/// from the burglar. One bark at a time: someone else's bark that is still up stays if they are
/// nearer to the burglar; else this one takes its place. Uses: bark_gap.
function npc_bark(_text) {
    if (_text == "") return;
    if (stealth_paused() || global.alarm_on || global.busted) return;   // stealth_paused first: it checks the globals exist
    if (bark_gap > 0) return;
    var _ex = box_cx();
    var _ey = box_cy();
    var _bx = _ex;
    var _by = _ey;
    with (o_player) {
        _bx = box_cx();
        _by = box_cy();
    }
    var _dist = point_distance(_ex, _ey, _bx, _by);
    if (_dist > BARK_DIST) return;
    bark_slot_ready();
    var _who = global.bark_who;
    if (global.bark_t > 0 && _who != id && instance_exists(_who)) {
        var _their = infinity;
        with (_who) _their = point_distance(box_cx(), box_cy(), _bx, _by);
        if (_their < _dist) return;   // the nearer one keeps talking
    }
    global.bark_who = id;
    global.bark_text = _text;
    global.bark_t = BARK_TIME;
    bark_gap = BARK_GAP;
}

/// Run by an o_npc25 in Draw End (stealth_npc_draw_marks) while its bark is up: the line in a
/// white speech bubble (the talker "..." style) centred on _cx, its bottom edge at _bottom.
/// Fades in over 6 frames and out over the last 12.
function npc_bark_draw(_cx, _bottom) {
    var _text = global.bark_text;
    var _age = BARK_TIME - global.bark_t;
    var _alpha = clamp(min((_age + 1) / 6, global.bark_t / 12), 0, 1);
    var _w = ui_text_width(_text, BARK_PX) + 16;
    var _h = BARK_PX + 6;
    var _x1 = clamp(_cx - _w / 2, 4, max(4, room_width - _w - 4));
    draw_panel(_x1, _bottom - _h, _x1 + _w, _bottom, 5, c_white, 0.9 * _alpha);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_x1 + _w / 2, _bottom - _h / 2, _text, BARK_PX, HUD_DARK, _alpha);
}

/// How far (room pixels, box centre to the hidden burglar's box centre) a searcher at nerve level
/// _lvl comes over to a wardrobe to listen: LISTEN_DIST plus LISTEN_DIST_JUMPY per level.
function listen_dist(_lvl) {
    return LISTEN_DIST + LISTEN_DIST_JUMPY * clamp(_lvl, 0, JUMPY_MAX);
}

/// Run by an o_npc25 whose look-around is over and who has no wardrobe to open: is the burglar
/// hiding nearby (box centres closer than listen_dist, no wall or shut door on the line: the same
/// room), in a wardrobe they did NOT see them climb into? Then they creep over and listen (search
/// "listen", npc_listen_step) - once per search. The rooms are big and wardrobes stand by the
/// walls: a look-around almost never ends right next to one (LISTEN_DIST 56 made this ~0 %).
/// Returns true if they started. Uses: listened, search_wardrobe, listen_prop, listen_heard, listen_near.
function npc_listen_try() {
    if (listened || global.alarm_on) return false;
    var _prop = noone;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        if (hidden && instance_exists(hide_prop)) {
            _prop = hide_prop;
            _px = box_cx();
            _py = box_cy();
        }
    }
    if (_prop == noone || search_wardrobe == _prop) return false;
    if (point_distance(box_cx(), box_cy(), _px, _py) >= listen_dist(jumpy)) return false;
    if (stealth_wall_on_line(box_cx(), box_cy(), _px, _py)) return false;   // another room
    search = "listen";
    search_t = 0;
    stuck_t = 0;
    walking = false;
    listen_prop = _prop;
    listen_heard = 0;
    listen_near = false;   // creeping over first (npc_listen_step)
    listened = true;
    bark_gap = 0;   // the "...hello?" is the warning that matters: the gap since their "Hm?" does not stop it
    npc_bark(bark_line("listen", jumpy, kind));
    return true;
}

/// Run by an o_npc25 in the "listen" part of a search. First (listen_near false) they creep over
/// to the burglar's box (the wardrobe's door) at LISTEN_CREEP_SPEED, dropping breadcrumbs, until
/// within LISTEN_STAND; stuck or too long (LISTEN_CREEP_MAX) they listen from there if closer than
/// LISTEN_NEAR, else they give up and walk home. Nothing is heard while creeping (breath_listener
/// only counts listen_near). Then: facing the wardrobe's front, listening. What they hear (listen_heard) is filled by breath_step on the burglar's side: breathing leaks
/// a little every frame, a gasp fills it at once. Full: they open it (search "check", which busts
/// the burglar). The burglar gone from it: back home. Listened long enough (LISTEN_TIME, plus
/// LISTEN_JUMPY per jumpy level): they shrug and walk back.
/// Uses: listen_prop, listen_heard, listen_near, search_t, stuck_t, search_wardrobe, jumpy.
function npc_listen_step() {
    var _prop = listen_prop;
    walking = false;
    if (!instance_exists(_prop)) {
        stealth_search_back();
        return;
    }
    if (!listen_near) {
        var _px = 0;
        var _py = 0;
        var _there = false;
        with (o_player) {
            if (hidden && hide_prop == _prop) {
                _there = true;
                _px = box_cx();
                _py = box_cy();
            }
        }
        if (!_there) {
            stealth_search_back();   // the burglar left the wardrobe: nothing to listen to
            return;
        }
        var _fps = game_get_speed(gamespeed_fps);
        search_t += 1;
        var _left = stealth_npc_walk(_px, _py, LISTEN_CREEP_SPEED);
        stealth_search_crumb(false);   // the way home passes back through here
        var _arrived = (_left <= LISTEN_STAND);
        if (!_arrived && (stuck_t > SEARCH_STUCK_TIME * _fps || search_t > LISTEN_CREEP_MAX * _fps)) {
            _arrived = (_left < LISTEN_NEAR);
            if (!_arrived) {
                stealth_search_back();   // cannot get to it: a shrug, and home
                return;
            }
        }
        if (_arrived) {
            listen_near = true;
            search_t = 0;
            walking = false;
            tip_try("breath", "Someone is listening. Hold Shift to hold your breath - but not for too long.");
        }
        return;
    }
    var _wx = box_cx();
    var _wy = box_cy();
    with (_prop) {
        _wx = box_cx();
        _wy = box_y2();
    }
    view_target = point_direction(box_cx(), box_cy(), _wx, _wy);
    search_t += 1;
    var _inside = false;
    with (o_player) {
        if (hidden && hide_prop == _prop) _inside = true;
    }
    if (!_inside) {
        stealth_search_back();
    } else if (listen_heard >= 1) {
        // Heard you: open it up (the "check" part busts a burglar still inside).
        search_wardrobe = _prop;
        search = "check";
        search_t = 0;
        with (_prop) sfx(snd_wardrobe_open, box_cx(), box_y2());
    } else if (search_t >= (LISTEN_TIME + LISTEN_JUMPY * jumpy) * game_get_speed(gamespeed_fps)) {
        stealth_search_back();   // nothing: a shrug, and home
    }
}

/// The o_npc25 listening at wardrobe _prop right now (search "listen", there: listen_near), or noone.
/// Someone still creeping over does not count yet.
function breath_listener(_prop) {
    if (_prop == noone) return noone;
    var _who = noone;
    with (o_npc25) {
        if (search == "listen" && listen_near && listen_prop == _prop) _who = id;
    }
    return _who;
}

/// Run by o_player in its Step event while hiding (before the E check): holding your breath.
/// Shift held = holding, but only while someone listens at this wardrobe: with nobody listening
/// the breath refills even with Shift down (a Shift still held after the listener gave up must
/// not drain on into a gasp that brings them straight back). Holding drains the breath over BREATH_HOLD seconds
/// (BREATH_HOLD_GENTLE on gentle first nights); empty, you GASP: a sound, and every listener at
/// this wardrobe hears it at once. Not holding refills it over BREATH_REFILL seconds, but every
/// listener at this wardrobe hears BREATH_LEAK more each frame.
/// global.breath_heart is 1 while someone listens (the heartbeat in scr_audio races).
/// Uses: breath, breath_hold, hide_prop.
function breath_step() {
    var _fps = game_get_speed(gamespeed_fps);
    var _prop = hide_prop;
    var _listener = breath_listener(_prop);
    var _shift = keyboard_check(vk_shift);
    breath_hold = _shift && _listener != noone;
    if (breath_hold) {
        // Checked before draining: a full breath lasts exactly BREATH_HOLD seconds.
        if (breath <= 0) {
            breath_gasp();
        } else {
            var _hold_s = map_gentle_run() ? BREATH_HOLD_GENTLE : BREATH_HOLD;
            breath = max(0, breath - 1 / (_hold_s * _fps));
        }
    } else {
        breath = min(1, breath + 1 / (BREATH_REFILL * _fps));
        with (o_npc25) {
            if (search == "listen" && listen_near && listen_prop == _prop) listen_heard += BREATH_LEAK;
        }
    }
    global.breath_heart = (breath_listener(_prop) != noone) ? 1 : 0;
}

/// Run by o_player (breath_step): out of breath. A loud gasp: a sound anyone close hears, and
/// every listener at this wardrobe hears it for sure (they open it, npc_listen_step). Their own
/// "?" from the gasp is cleared, so they open the wardrobe instead of walking to the sound.
/// Uses: breath, hide_prop.
function breath_gasp() {
    var _prop = hide_prop;
    breath = 0.35;
    sfx(snd_exhale, undefined, undefined, 0.9, 1.3);
    stealth_noise(box_cx(), box_cy(), GASP_RADIUS, GASP_LOUD);
    with (o_npc25) {
        if (search == "listen" && listen_near && listen_prop == _prop) {
            listen_heard = 1;
            heard = 0;
        }
    }
}

/// Run by o_player (player_draw_hidden): the breath bar, 12 x 1 art px, its middle at _x and its
/// bottom edge at _bottom. A dark back, filled in BREATH_COL as far as the breath goes; below 0.3
/// it blinks red. Uses: breath.
function breath_bar_draw(_x, _bottom) {
    var _e = S25;
    var _x1 = _x - 6 * _e;
    var _y1 = _bottom - _e;
    draw_box(_x1 - _e, _y1 - _e, _x1 + 13 * _e, _bottom + _e, make_color_rgb(28, 18, 21), 0.95);   // INK back with a 1 px rim
    var _col = BREATH_COL;
    if (breath < 0.3 && (current_time div 150) mod 2 == 0) _col = STEALTH_RED;
    var _fill = round(12 * clamp(breath, 0, 1));
    if (_fill > 0) draw_box(_x1, _y1, _x1 + _fill * _e, _bottom, _col, 1);
}
