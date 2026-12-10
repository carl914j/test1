/// scr_run - one run: the route map, cash, lockpicks, and the Crew Kit (run-only perks).

#macro BOSS_WIN_SHARE 0.5   // share of the boss house's loot you must take for the run to count as won

// Out the door (0.9): touching a house's exit starts a short getaway beat before the results
// (heist_getaway_begin below). The world and the run timer stand still, the music cuts out, a
// door slams, the burglar slides out and fades, and a stamp names how you got out.
#macro GETAWAY_TIME   40    // frames the beat lasts (0.67 s), then heist_complete
#macro GETAWAY_HAIR   1.5   // seconds of alarm left below which you got out BY A HAIR
#macro BY_A_HAIR_CASH 40    // $ a BY A HAIR getaway pays (house_rate in scr_score)
#macro GETAWAY_SLIDE  24    // room px the burglar slides out through the door
#macro GETAWAY_FADE   20    // frames the burglar takes to fade out

// Crew Kit (0.7): after each house a draft panel offers 2-3 perks for the rest of the run
// (perk_list below). Stealth perks are kept weak and capped (PLAYTEST.md section 10).
#macro PERK_STEALTH_MAX 2      // stealth-tagged perks you can own per run (then they leave the pool)
#macro PERK_SNEAK_SPEED 0.6    // Soft Soles: sneak speed share (normal 0.5)
#macro PERK_DARK_SEE    0.85   // Night Eyes: see-rate factor while you stand in the DARK band
#macro PERK_COIN_RANGE  200    // Rubber Coins: how far a coin flies (COIN_RANGE is 160)
#macro PERK_COIN_RADIUS 240    // Rubber Coins: how far the landing is heard (COIN_NOISE_RADIUS is 180)
#macro PERK_CRACK_TIME  2      // Safe Ears: seconds per pin to crack a safe by ear (SAFE_CRACK_TIME is 3)
#macro PERK_ZONE_EXTRA  0.04   // Wide Pick: extra lockpick green zone (also raises the cap by the same amount)
#macro PERK_PICKS       2      // Pick Roll: lockpicks you get at once
#macro PERK_CUT         0.05   // Fence Friend: fence cut you get at once (capped at 1)
#macro PERK_FUSE_SPEED  2      // Quick Fuse: fuse progress per held step (2 = 1 s instead of 2 s)
#macro PERK_MIN_WAIT    12     // frames before the draft accepts a pick (the key that closed the results is ignored)
#macro PERK_SKIP_WAIT   30     // frames without an Enter press before Enter can skip the draft (mash-proof)

// Notoriety (0.8): an opt-in ladder of harder runs, N0-N5, chosen on the planning board.
// Every level keeps the ones below it and pulls a lever that already exists (PLAYTEST.md 15):
//   N1 more twists, doubles from column 2   (map_twist_chance, map_double_col in scr_map)
//   N2 one lockpick and one free coin less  (run_start, perk_house_start)
//   N3 the alarm gives 8 s (Hair trigger 5) (notoriety_alarm_time; the Mansion stays at 12 s)
//   N4 the fence pays 10% less              (run_start_cut)
//   N5 the mansion always has Hair trigger  (map_roll_mods in scr_map)
// A won run pays the cash x (1 + NOTORIETY_PAY x N) and N more REP (run_end).
#macro NOTORIETY_MAX          5      // the highest level
#macro NOTORIETY_TWIST_CHANCE 0.75   // N1+: share of the houses with a twist (TWIST_CHANCE is 0.55)
#macro NOTORIETY_DOUBLE_COL   2      // N1+: the first column with double twists (TWIST_DOUBLE_COL is 3)
#macro NOTORIETY_ALARM_CUT    2      // N3+: seconds less on the alarm (ALARM_TIME 10 -> 8)
#macro NOTORIETY_TRIGGER_CUT  1      // N3+: seconds less with the Hair trigger (6 -> 5)
#macro NOTORIETY_CUT          0.1    // N4+: the fence pays this share less ...
#macro NOTORIETY_CUT_FLOOR    0.6    // ... but never less than this
#macro NOTORIETY_PAY          0.15   // a won run pays the cash x (1 + this x N)
#macro NOTORIETY_ALARM_FLOOR  12     // the Mansion's alarm is never shorter, at every level (vault to
                                     // exit 8.8 s at walk speed = 80% of 11.1 s: tools/notoriety_sim.py)

function run_start() {
    randomize();                 // without this, every run rolls the same "random" numbers
    if (!variable_global_exists("save")) save_load();
    game_reset();                // empty bag, timer at zero (scr_game)
    global.run = {
        cash: 0,
        banked: 0,               // how much of global.loot_value is already sold
        // Notoriety level of this run (0-5): the one picked on the planning board, never above
        // the highest unlocked (see notoriety below run_end). cut and picks depend on it.
        notoriety: notoriety_picked(),
        notoriety_unlocked: 0,   // the level a won run unlocked (run_end), 0 = none, for the end screen
        new_best_level: false,   // true once a won run beat the best time of its level (scr_score)
        cut: 0.8,                // the fence's share: set right below (run_start_cut)
        picks: 3,                // lockpicks: set right below (notoriety_picks)
        heists: 0,
        node: 0,                 // where you are on the map
        over: false,
        rep_gain: 0,             // reputation earned by the houses' ranks (scr_score), paid at run_end
        houses: 0,               // houses robbed (rated) in this run
        new_best: false,         // true once a won run beat the best time (scr_score)
        won: false,              // true once the run ended as a win (run_end)
        // Coins bought in the shop (3 per buy). house_start adds them to the 2 free coins of the
        // next house (global.house.coins) and empties this.
        coins: 0,
        trail: [],               // the roads walked on the map: [from node, to node] (footprints)
        scouted: false,          // true once the shop's Town map shows every house's twist
        map_seed: 0,             // trees and snow on the map picture (set by map_build, scr_map)
        // Crew Kit (see the perk_ functions below). R anywhere calls run_start, so it wipes these too.
        perks: [],               // the keys of the perks you own ("SOL", "EYE", ...), in pick order
        perk_offer: [],          // the cards rolled at a house's exit, not shown yet (heist_complete)
        perk_nodes: [],          // map stops that already rolled an offer (a stop never offers twice)
        draft: undefined,        // the open draft panel: { cards, t, hover, enter_quiet } (perk_draft_open)
        // The trophy trail (1.0): one { node, rank } per rated house (house_rate in scr_score);
        // the map shows each robbed stop's rank letter on its label (map_node_rank, scr_map)
        log: [],
    };
    global.run.cut = run_start_cut(global.run.notoriety);    // 80% +5% per upgrade, N4: -10%
    global.run.picks = notoriety_picks(global.run.notoriety); // 3 + upgrades, N2: one less
    global.house_mod_next = "";  // the twist of the next house (map_enter), see scr_map
    global.house_mod = "";
    global.house_big_next = false;   // is the next house the Big Fish (map_enter, scr_map)
    getaway_reset();             // no getaway beat left over (R during the beat comes here)
    map_build();                 // a new route (scr_map)
}

/// The share of the loot's value the fence pays at the start of a run: 80%, +5% per "Better
/// fence cut" upgrade, at most 4 of them (so never over 100%, even with an old save that has
/// more). run_start_cut (run_start and the hideout's planning panel) starts from this.
function run_fence_cut() {
    return 0.8 + 0.05 * min(global.save.up_cut, 4);
}

/// The fence's share at the start of a run at notoriety level _n: run_fence_cut, and from N4 on
/// NOTORIETY_CUT less (never below NOTORIETY_CUT_FLOOR). run_start and the planning panel use it.
/// Fence Friend still adds PERK_CUT on top during the run (perk_take, capped at 100%).
function run_start_cut(_n) {
    var _cut = run_fence_cut();
    if (_n >= 4) _cut = max(NOTORIETY_CUT_FLOOR, _cut - NOTORIETY_CUT);
    return _cut;
}

/// Did the burglar take the boss house's big score? True when the results panel of the boss
/// house is up and at least BOSS_WIN_SHARE of its loot was stolen (in the mansion that means
/// the vault). Walking in and straight out again is not a won run.
function run_boss_won() {
    if (!variable_global_exists("map")) return false;
    if (global.map[global.run.node].kind != "boss") return false;
    if (!results_open()) return false;
    return global.results.loot_taken >= BOSS_WIN_SHARE * global.results.loot_total;
}

/// Called by o_player when it reaches the exit of a house.
/// Sells the loot. In a house, the house is rated (scr_score) and the results panel opens:
/// o_game leaves the house (heist_leave) when the player presses a key.
function heist_complete() {
    global.getaway_t = 0;         // the getaway beat (if any) is over
    if (results_open()) return;   // already finished: the results panel is up
    var _gain = global.loot_value - global.run.banked;
    global.run.banked = global.loot_value;
    var _cash = round(_gain * global.run.cut);
    global.run.cash += _cash;
    global.run.heists += 1;
    if (house_is_room(room)) {
        global.results = house_rate(_cash);   // bonus cash and reputation are added here
        perk_offer_after_house(global.results.rank);   // the Crew Kit cards, shown after the results
        sfx(snd_results);                     // a little jingle (the music stops, scr_audio)
        return;
    }
    heist_leave();
}

// ------------------------------------------------------------ the getaway beat (0.9)

/// Sets the getaway globals to "no beat going on". Run by run_start and heist_getaway_begin.
///   getaway_t     - frames left of the beat (0 = none)
///   getaway_fresh - true on the frame the beat started (getaway_step does not count it)
///   getaway_line  - the stamp's text ("CLEAN GETAWAY", ...)
///   getaway_col   - the stamp's colour
///   getaway_spare - seconds of alarm left when you touched the exit, or -1 without an alarm
///   getaway_dir   - the way the burglar faced at the exit (degrees): they slide out that way
function getaway_reset() {
    global.getaway_t = 0;
    global.getaway_fresh = false;
    global.getaway_line = "";
    global.getaway_col = c_white;
    global.getaway_spare = -1;
    global.getaway_dir = 0;
}

/// Is the getaway beat going on (the burglar touched a house's exit, the results are not up yet)?
function getaway_active() {
    return variable_global_exists("getaway_t") && global.getaway_t > 0;
}

/// The stamp of a getaway: [text, colour] for whether you were seen (_seen), the alarm rang at
/// the exit (_alarm) and the seconds of alarm left (_spare). tools/getaway_sim.py copies it.
function getaway_stamp(_seen, _alarm, _spare) {
    if (!_alarm && !_seen) return ["GHOSTED OUT", c_white];
    if (!_alarm) return ["CLEAN GETAWAY", HUD_GREEN];
    // one decimal, rounded down: 1.49 s shows as 1.4 (never more time than you had)
    var _secs = string_format(floor(max(0, _spare) * 10) / 10, 1, 1);
    if (_spare < GETAWAY_HAIR) return ["BY A HAIR  " + _secs + " s", STEALTH_RED];
    return ["ESCAPED  " + _secs + " s TO SPARE", STEALTH_RED];
}

/// Called by o_player when it touches the exit of a house (not the hideout's front door).
/// Starts the GETAWAY_TIME-frame getaway beat: the world and the run timer stand still
/// (stealth_paused, score_timer_running), the siren cuts out at once and the music fades
/// (audio_music_wanted, audio_step), a door slams, and o_game's Draw GUI shows the stamp.
/// getaway_step (o_game) then calls heist_complete. Does nothing while a beat or the results
/// are already going on, so touching the exit again never finishes the house twice.
function heist_getaway_begin() {
    if (getaway_active() || results_open()) return;
    // Flat rooms (the tutorial, level1-3) keep finishing on the touch frame, as before 0.9:
    // the slide and fade only exist in the 2.5D draw, and they have no watchers to stamp.
    if (!style25_active()) {
        heist_complete();
        return;
    }
    getaway_reset();
    global.getaway_t = GETAWAY_TIME;
    global.getaway_fresh = true;

    // Where the burglar is and which way they face (they slide out that way)
    var _x = 0;
    var _y = 0;
    var _dir = 270;
    with (o_player) {
        _x = box_cx();
        _y = box_cy();
        _dir = facing;
    }
    global.getaway_dir = _dir;

    // How you got out: seen or not, the alarm, and how much of it was left
    var _alarm = variable_global_exists("alarm_on") && global.alarm_on;
    global.getaway_spare = _alarm ? global.alarm_timer : -1;
    var _seen = house_active() && global.house.seen;
    var _stamp = getaway_stamp(_seen, _alarm, global.getaway_spare);
    global.getaway_line = _stamp[0];
    global.getaway_col = _stamp[1];

    // The feel: a small white jolt (no freeze), the siren cut dead, a door slam
    juice_hit(0.3, _x, _y, 0, 0.25, c_white);   // scr_juice
    music_stop("siren", 0);                      // scr_audio: audio_step will not start it again
    sfx(snd_door_slam);
    if (_alarm && global.getaway_spare < GETAWAY_HAIR) {
        sfx(snd_heartbeat, undefined, undefined, HEART_GAIN_MAX);   // one last thump: that was close
    }
}

/// Run by o_game every Step (not during a hitstop): the getaway beat counts down, and when it
/// is over the house is finished (heist_complete: the results panel).
function getaway_step() {
    if (!getaway_active()) return;
    if (global.getaway_fresh) {
        // The frame the exit was touched: o_player (made first) has already run this frame, so
        // the beat starts counting on the next one (GETAWAY_TIME whole frames, like a hitstop).
        global.getaway_fresh = false;
        return;
    }
    global.getaway_t -= 1;
    if (global.getaway_t <= 0) heist_complete();
}

/// Run by o_game in Draw GUI: the getaway stamp in the middle of the screen (y 300, 40 px, with
/// a dark outline). It lands from 1.6x to 1x over 6 frames (results_pop_scale) and fades out in
/// its last 8 frames.
function getaway_draw() {
    if (!getaway_active()) return;
    if (global.getaway_line == "") return;
    var _t = GETAWAY_TIME - global.getaway_t;   // frames since the exit was touched
    var _scale = results_pop_scale(_t, 0);       // scr_score: 1.6x -> 1x over RESULTS_STAMP_TIME
    var _alpha = clamp(global.getaway_t / 8, 0, 1);
    var _px = 40 * _scale;
    var _x = display_get_gui_width() * 0.5;
    var _y = 300;
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    // the dark outline: the text four times in black, 2 px around, then the shadowed text
    ui_text(_x - 2, _y, global.getaway_line, _px, c_black, 0.8 * _alpha);
    ui_text(_x + 2, _y, global.getaway_line, _px, c_black, 0.8 * _alpha);
    ui_text(_x, _y - 2, global.getaway_line, _px, c_black, 0.8 * _alpha);
    ui_text(_x, _y + 2, global.getaway_line, _px, c_black, 0.8 * _alpha);
    ui_text_shadow(_x, _y, global.getaway_line, _px, global.getaway_col, _alpha);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

/// Leaves a finished house: back to the map, or the end screen after the boss house.
/// Run by heist_complete, or by results_step (scr_score) when the results panel is closed.
/// The run only counts as won when the boss house's big score was taken (run_boss_won):
/// otherwise you got away, but it ends like giving up (a quarter of the cash, no best time).
/// After any other house the Crew Kit draft may open first (perk_draft_open): the room stays,
/// and the draft panel goes to the map once you pick a perk or skip (perk_draft_close).
function heist_leave() {
    if (global.map[global.run.node].kind == "boss") {
        run_end(run_boss_won());
        global.escaped = true;   // shows the existing end screen; R then goes back to the hideout
    } else {
        if (perk_draft_open()) return;   // the draft panel is up; it goes to the map when closed
        room_goto(map);
    }
}

/// Ends the run and moves part of the cash into the permanent stash.
/// The reputation the houses' ranks earned is kept even when you are caught or give up.
/// A won run (the boss house escaped) can set a new best time (scr_score).
/// Counts the run in global.save.runs (First Night: tips and the first route, scr_game / scr_map).
/// Notoriety (0.8): a won run pays the cash x notoriety_pay(N) and N more REP; giving up and
/// busts keep a quarter, with no bonus. A win at your top level unlocks the next one
/// (notoriety_unlock): the first ever win unlocks N1.
function run_end(_won) {
    if (global.run.over) return;
    global.run.over = true;
    global.run.won = _won;
    var _n = notoriety();
    var _keep = _won ? notoriety_pay(_n) : 0.25;   // giving up keeps a quarter
    global.save.stash += round(global.run.cash * _keep);
    global.save.rep += global.run.rep_gain;
    if (_won) {
        global.save.rep += _n;   // notoriety REP: +N for a win at level N
        score_check_best();
        notoriety_unlock();
    }
    global.save.runs += 1;   // the First Night tips and the cottage-only first route stop after a few runs
    save_write();            // also writes the tips seen (global.save.tips_seen)
}

// ------------------------------------------------------------ notoriety (0.8)

/// The notoriety level of the run going on (0-5), or 0 when there is no run (a room tested on
/// its own before run_start, or an old run without the field).
function notoriety() {
    if (!variable_global_exists("run") || !is_struct(global.run)) return 0;
    if (!variable_struct_exists(global.run, "notoriety")) return 0;
    return global.run.notoriety;
}

/// The level picked on the planning board (global.save.notoriety_pick), kept within 0 and the
/// highest unlocked level (an edited save can hold anything). run_start uses it.
function notoriety_picked() {
    var _top = clamp(global.save.notoriety_max, 0, NOTORIETY_MAX);
    return clamp(global.save.notoriety_pick, 0, _top);
}

/// Lockpicks at the start of a run at level _n: 3 + the upgrades, from N2 on one less (at least 1).
function notoriety_picks(_n) {
    var _picks = 3 + global.save.up_picks;
    if (_n >= 2) _picks = max(1, _picks - 1);
    return _picks;
}

/// What a won run at level _n is paid: the cash x this (1, 1.15, 1.3 ... 1.75).
function notoriety_pay(_n) {
    return 1 + NOTORIETY_PAY * _n;
}

/// Run by run_end after a won run: a win at your top level unlocks the next one (up to
/// NOTORIETY_MAX). global.run.notoriety_unlocked remembers it for the end screen (scr_score).
/// The pick stays where it is: the player chooses the new level on the planning board.
function notoriety_unlock() {
    var _n = notoriety();
    if (_n != global.save.notoriety_max) return;
    if (global.save.notoriety_max >= NOTORIETY_MAX) return;
    global.save.notoriety_max += 1;
    global.run.notoriety_unlocked = global.save.notoriety_max;
}

/// Seconds from the alarm to the police at level _n: ALARM_TIME, or TWIST_TRIGGER_ALARM with the
/// "Hair trigger" twist (_trigger), from N3 on NOTORIETY_ALARM_CUT / NOTORIETY_TRIGGER_CUT less.
/// In the Mansion (_is_mansion) it is never shorter than NOTORIETY_ALARM_FLOOR, at every level:
/// the walk from the vault to the exit takes 8.8 s, so the Mansion alarm is 12 s from N0 to N5
/// and a harder level never gives more time there (tools/notoriety_sim.py checks it).
/// security_alarm_time (scr_security) uses it for the house you are in; the map and the house
/// banner can use it to show the real number.
function notoriety_alarm_time(_n, _trigger, _is_mansion) {
    var _time = _trigger ? TWIST_TRIGGER_ALARM : ALARM_TIME;
    if (_n >= 3) {
        if (_trigger) _time -= NOTORIETY_TRIGGER_CUT;
        else _time -= NOTORIETY_ALARM_CUT;
    }
    if (_is_mansion) _time = max(_time, NOTORIETY_ALARM_FLOOR);
    return _time;
}

/// What level _n changes, all the levels up to it together, for the planning panel:
/// "More twists, 1 pick and 1 coin less, alarm 8 s (Mansion 12 s)  |  Win pays +45% and +3 REP".
function notoriety_effects_text(_n) {
    if (_n <= 0) return "A normal night: no extra heat, no extra pay";
    var _parts = ["More twists"];
    if (_n >= 2) array_push(_parts, "1 pick and 1 coin less");
    if (_n >= 3) array_push(_parts, "alarm " + string(ALARM_TIME - NOTORIETY_ALARM_CUT) + " s (Mansion " + string(NOTORIETY_ALARM_FLOOR) + " s)");
    if (_n >= 4) array_push(_parts, "fence " + string(round(NOTORIETY_CUT * 100)) + "% less");
    if (_n >= 5) array_push(_parts, "Hair trigger in the Mansion (faster cameras)");
    var _text = "";
    for (var _i = 0; _i < array_length(_parts); _i++) {
        if (_i > 0) _text += ", ";
        _text += _parts[_i];
    }
    var _pay = round(NOTORIETY_PAY * _n * 100);
    return _text + "  |  Win pays +" + string(_pay) + "% and +" + string(_n) + " REP";
}

// ------------------------------------------------------------ the map

/// A stop on the route map: where it is (GUI px), what it is, the room it leads to (houses),
/// the stops you can go to next, whether you have been there, its twist ("" = none, see
/// scr_map), its column (0 = the hideout), its Fence Order ("" = none; read it with
/// map_order_of) and whether it is the Big Fish (big_fish; read it with map_is_big_fish. Not
/// called "big": that is the Big score twist's id). The route is made by map_build (scr_map).
function map_node(_x, _y, _kind, _room, _next) {
    return { x: _x, y: _y, kind: _kind, rm: _room, next: _next, done: false, modifier: "", col: 0, order: "",
        big_fish: false };
}

function map_can_go(_i) {
    var _next = global.map[global.run.node].next;
    for (var _k = 0; _k < array_length(_next); _k++) {
        if (_next[_k] == _i) return true;
    }
    return false;
}

/// Goes to stop _i: remembers the road for the footprints and the stop's twist, Fence Order
/// and Big Fish flag for the house (house_mod_start and house_order_start in scr_map, and
/// house_start in scr_score, read them when it starts).
function map_enter(_i) {
    array_push(global.run.trail, [global.run.node, _i]);
    global.run.node = _i;
    var _node = global.map[_i];
    _node.done = true;
    global.house_mod_next = _node.modifier;
    global.house_order_next = map_order_of(_node);   // "" when the stop has no order
    global.house_big_next = map_is_big_fish(_node);   // the Big Fish (scr_map)
    switch (_node.kind) {
        case "house":
        case "boss":  room_goto(_node.rm); break;
        case "shop":  room_goto(shop);     break;
        case "den":   room_goto(den);      break;
        case "event": room_goto(event);    break;
    }
}

/// Run in the Create event of the screens between houses: the route map (o_map), the shop
/// (o_shop), the dice den (o_dice) and the event (o_event). Their rooms have no burglar, so
/// this makes sure a run is going and creates the game controller (o_game: the timer, R to
/// give up and Esc to quit) that o_player would otherwise create.
function run_screen_setup() {
    display_set_gui_size(1920, 1080);
    if (!variable_global_exists("run")) run_start();   // lets you test the room on its own
    if (!instance_exists(o_game)) instance_create_depth(0, 0, 0, o_game);
}

function map_label(_kind) {
    switch (_kind) {
        case "start": return "START";
        case "house": return "HOUSE";
        case "shop":  return "SHOP";
        case "den":   return "DICE";
        case "event": return "?";
        case "boss":  return "BOSS";
    }
    return _kind;
}

// ------------------------------------------------------------ Crew Kit: run-only perks (0.7)
// After a house's results panel is closed, a draft panel offers 2-3 perks (S or A rank: 3,
// B or C: 2, D: none). You take one with 1-3 or a click, or skip with Enter. Perks last for
// the rest of the run (global.run.perks) and are gone when a new run starts (run_start).
// Each perk changes a single number somewhere else; the helpers below return exactly the old
// macro value when you do not own the perk.

/// Every perk there is: key (3 letters, also the tag drawn on the card and the map), name,
/// what it does, and whether it is a stealth perk (at most 1 per offer, PERK_STEALTH_MAX per run).
function perk_list() {
    return [
        { key: "SOL", tag: "SOL", name: "Soft Soles",   text: "Sneak at 60% speed instead of 50%",          stealth: true },
        { key: "EYE", tag: "EYE", name: "Night Eyes",   text: "People spot you 15% slower in the DARK",     stealth: true },
        { key: "RUB", tag: "RUB", name: "Rubber Coins", text: "Coins fly 200 px and are heard 240 px away", stealth: false },
        { key: "PKT", tag: "PKT", name: "Deep Pockets", text: "+1 coin in every house",                     stealth: false },
        { key: "EAR", tag: "EAR", name: "Safe Ears",    text: "Crack safes by ear in 2 s per pin",          stealth: false },
        { key: "STD", tag: "STD", name: "Steady Hands", text: "Your first missed pin in a house is silent", stealth: false },
        { key: "WID", tag: "WID", name: "Wide Pick",    text: "Lockpick sweet spot a bit wider",            stealth: false },
        { key: "ROL", tag: "ROL", name: "Pick Roll",    text: "+2 lockpicks now",                           stealth: false },
        { key: "FEN", tag: "FEN", name: "Fence Friend", text: "Fence pays 5% more this run",                stealth: false },
        { key: "FUS", tag: "FUS", name: "Quick Fuse",   text: "Cut a fuse box in 1 s",                      stealth: false },
    ];
}

/// The perk with this key (a struct from perk_list), or undefined.
function perk_find(_key) {
    var _list = perk_list();
    for (var _i = 0; _i < array_length(_list); _i++) {
        if (_list[_i].key == _key) return _list[_i];
    }
    return undefined;
}

/// Is it a perk that sells right away (Pick Roll, Fence Friend) instead of lasting all run?
function perk_is_instant(_key) {
    return _key == "ROL" || _key == "FEN";
}

/// Does the burglar own this perk? Safe anywhere: false when no run (or an old run) exists.
function perk_has(_key) {
    if (!variable_global_exists("run") || !is_struct(global.run)) return false;
    if (!variable_struct_exists(global.run, "perks")) return false;
    return array_contains(global.run.perks, _key);
}

/// How many stealth perks the burglar owns (the cap is PERK_STEALTH_MAX).
function perk_stealth_owned() {
    if (!variable_global_exists("run") || !is_struct(global.run)) return 0;
    if (!variable_struct_exists(global.run, "perks")) return 0;
    var _n = 0;
    for (var _i = 0; _i < array_length(global.run.perks); _i++) {
        var _p = perk_find(global.run.perks[_i]);
        if (!is_undefined(_p) && _p.stealth) _n += 1;
    }
    return _n;
}

// --- The numbers the perks change (each returns the old value without the perk)

/// Sneaking speed share (o_player Step): 0.5, or PERK_SNEAK_SPEED with Soft Soles.
function perk_sneak_speed() {
    return perk_has("SOL") ? PERK_SNEAK_SPEED : 0.5;
}

/// How far a coin flies (scr_stealth): COIN_RANGE, or PERK_COIN_RANGE with Rubber Coins.
function perk_coin_range() {
    return perk_has("RUB") ? PERK_COIN_RANGE : COIN_RANGE;
}

/// How far a coin's landing is heard (scr_stealth): COIN_NOISE_RADIUS, or PERK_COIN_RADIUS.
function perk_coin_radius() {
    return perk_has("RUB") ? PERK_COIN_RADIUS : COIN_NOISE_RADIUS;
}

/// Seconds per pin to crack a safe by ear (scr_doors): SAFE_CRACK_TIME, or PERK_CRACK_TIME.
function perk_crack_time() {
    return perk_has("EAR") ? PERK_CRACK_TIME : SAFE_CRACK_TIME;
}

/// Extra width of the lockpick's green zone (o_lockpick Create): 0, or PERK_ZONE_EXTRA.
function perk_zone_extra() {
    return perk_has("WID") ? PERK_ZONE_EXTRA : 0;
}

/// Run by o_lockpick when a pin is missed: true (the miss makes no noise) once per house with
/// Steady Hands. Uses global.house.perk_steady (set by perk_house_start), then clears it.
function perk_steady_use() {
    if (!house_active()) return false;
    if (!variable_struct_exists(global.house, "perk_steady")) return false;
    if (!global.house.perk_steady) return false;
    global.house.perk_steady = false;
    return true;
}

/// Run by o_game right after house_start (first Step of a house): Deep Pockets adds a coin in
/// a 2.5D house (only they have coins), and Steady Hands gets its one silent miss back.
/// Notoriety N2+: one free coin less (never below 0), taken before Deep Pockets adds its coin.
function perk_house_start() {
    if (!house_active()) return;
    if (style25_active() && notoriety() >= 2) global.house.coins = max(0, global.house.coins - 1);
    if (style25_active() && perk_has("PKT")) global.house.coins += 1;
    global.house.perk_steady = perk_has("STD");
}

// --- The offer

/// How many cards a house's rank offers: S or A 3, B or C 2, D (also an empty-handed exit) 0.
/// The Big Fish (_big_fish) offers BIGFISH_CARDS (3) at rank C or better, and still 0 at D.
function perk_offer_count(_rank, _big_fish = false) {
    if (_big_fish && (_rank == "S" || _rank == "A" || _rank == "B" || _rank == "C")) return BIGFISH_CARDS;
    switch (_rank) {
        case "S":
        case "A": return 3;
        case "B":
        case "C": return 2;
    }
    return 0;
}

/// The perks that may be offered now: not owned yet, no Fence Friend once the fence pays 100%,
/// and no stealth perk once PERK_STEALTH_MAX of them are owned. Returns an array of keys.
function perk_candidates() {
    var _list = perk_list();
    var _stealth_full = perk_stealth_owned() >= PERK_STEALTH_MAX;
    var _out = [];
    for (var _i = 0; _i < array_length(_list); _i++) {
        var _p = _list[_i];
        if (perk_has(_p.key)) continue;
        if (_p.key == "FEN" && global.run.cut >= 0.999) continue;
        if (_p.stealth && _stealth_full) continue;
        array_push(_out, _p.key);
    }
    return _out;
}

/// Rolls the cards for a house of rank _rank: the candidates shuffled (Fisher-Yates), then
/// taken in order, at most one stealth card per offer. Fewer cards when the pool runs dry.
/// Returns an array of keys (empty = no draft). tools/perk_sim.py is a copy of this.
/// _big_fish: the house was the Big Fish (more cards, perk_offer_count).
function perk_roll_offer(_rank, _big_fish = false) {
    var _count = perk_offer_count(_rank, _big_fish);
    var _offer = [];
    if (_count <= 0) return _offer;
    var _cands = perk_candidates();
    for (var _i = array_length(_cands) - 1; _i > 0; _i--) {
        var _j = irandom(_i);
        var _swap = _cands[_i];
        _cands[_i] = _cands[_j];
        _cands[_j] = _swap;
    }
    var _has_stealth = false;
    for (var _i = 0; _i < array_length(_cands); _i++) {
        if (array_length(_offer) >= _count) break;
        var _p = perk_find(_cands[_i]);
        if (_p.stealth) {
            if (_has_stealth) continue;   // at most one stealth card per offer
            _has_stealth = true;
        }
        array_push(_offer, _cands[_i]);
    }
    return _offer;
}

/// Run by heist_complete right after the house is rated: rolls the Crew Kit cards for the
/// draft (shown after the results panel), unless this is the boss house or this map stop
/// already rolled once. A house tested on its own sits on stop 0 ("start"), which may roll once.
function perk_offer_after_house(_rank) {
    if (!variable_global_exists("map")) return;
    var _node = global.run.node;
    if (global.map[_node].kind == "boss") return;
    if (array_contains(global.run.perk_nodes, _node)) return;
    array_push(global.run.perk_nodes, _node);
    global.run.perk_offer = perk_roll_offer(_rank, map_is_big_fish(global.map[_node]));
}

/// Takes a perk: owned from now on; Pick Roll and Fence Friend pay out at once.
function perk_take(_key) {
    array_push(global.run.perks, _key);
    if (_key == "ROL") global.run.picks += PERK_PICKS;
    if (_key == "FEN") global.run.cut = min(1, global.run.cut + PERK_CUT);
}

// --- The draft panel (o_game: perk_draft_step in Step, perk_draft_draw in Draw GUI End)

/// Is the Crew Kit draft panel up?
function perk_draft_is_open() {
    if (!variable_global_exists("run") || !is_struct(global.run)) return false;
    if (!variable_struct_exists(global.run, "draft")) return false;
    return is_struct(global.run.draft);
}

/// Run by heist_leave: opens the draft panel when cards were rolled at the exit. Returns true
/// when it opened (heist_leave then stays in the room; the panel goes to the map when closed).
function perk_draft_open() {
    if (!variable_struct_exists(global.run, "perk_offer")) return false;
    if (array_length(global.run.perk_offer) == 0) return false;
    if (perk_draft_is_open()) return false;
    global.run.draft = { cards: global.run.perk_offer, t: 0, hover: -1, enter_quiet: 0 };
    global.run.perk_offer = [];
    return true;
}

/// Closes the draft panel and goes on to the route map.
function perk_draft_close() {
    global.run.draft = undefined;
    room_goto(map);
}

/// Where card _i of _n sits on the GUI (1920 x 1080): [x1, y1, x2, y2], before the hover lift.
function perk_draft_card_rect(_i, _n) {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _total = _n * 360 + (_n - 1) * 40;
    var _x1 = _gw * 0.5 - _total * 0.5 + _i * 400;
    var _y1 = _gh * 0.5 - 310 + 150;
    return [_x1, _y1, _x1 + 360, _y1 + 380];
}

/// The card under the GUI point (_mx, _my), or -1.
function perk_draft_card_at(_mx, _my) {
    var _n = array_length(global.run.draft.cards);
    for (var _i = 0; _i < _n; _i++) {
        var _r = perk_draft_card_rect(_i, _n);
        if (_mx >= _r[0] && _mx < _r[2] && _my >= _r[1] - 8 && _my < _r[3]) return _i;
    }
    return -1;
}

/// Run by o_game every Step, right after results_step: the draft panel's clock, the card under
/// the mouse, and the keys. From PERK_MIN_WAIT frames 1-3 or a click takes a card; from
/// PERK_SKIP_WAIT frames without an Enter press Enter skips: Enter is also a results "continue"
/// key, so every Enter that comes too soon starts that wait again (tapping on can never skip).
/// E and Space do nothing here, so mashing "continue" on the results panel can never pick or
/// skip. R and Esc are handled by o_game after this.
function perk_draft_step() {
    if (!perk_draft_is_open()) return;
    if (room == map) {
        global.run.draft = undefined;   // should not happen: never keep a draft on the map
        return;
    }
    var _d = global.run.draft;
    _d.t += 1;
    _d.hover = perk_draft_card_at(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0));
    // Enter skips only after a pause in Enter presses (also counted before PERK_MIN_WAIT,
    // so the Enter that closed the results and any mashed after it restart the wait)
    _d.enter_quiet += 1;   // frames since the last Enter press (or since the draft opened)
    var _skip = false;
    if (keyboard_check_pressed(vk_enter)) {
        if (_d.enter_quiet >= PERK_SKIP_WAIT) _skip = true;
        else _d.enter_quiet = 0;   // pressed too soon (still mashing through the results): wait again
    }
    if (_d.t < PERK_MIN_WAIT) return;

    var _n = array_length(_d.cards);
    var _pick = -1;
    for (var _i = 0; _i < _n; _i++) {
        if (keyboard_check_pressed(ord(string(_i + 1)))) _pick = _i;
    }
    if (_pick < 0 && _d.hover >= 0 && mouse_check_button_pressed(mb_left)) _pick = _d.hover;
    if (_pick >= 0) {
        perk_take(_d.cards[_pick]);
        sfx(snd_lock_open);
        perk_draft_close();
        return;
    }
    if (_skip) perk_draft_close();   // a card taken in the same step wins over the skip
}

/// The colour of a perk's tag: stealth perks in a camera-like blue, the rest gold.
function perk_tag_colour(_p) {
    return _p.stealth ? make_color_rgb(90, 200, 255) : HUD_GOLD;
}

/// A card's text as 1 or 2 lines: split on the space nearest the middle when it is wider
/// than _max_w at _px pixels.
function perk_text_lines(_text, _px, _max_w) {
    if (ui_text_width(_text, _px) <= _max_w) return [_text];
    var _len = string_length(_text);
    var _mid = _len * 0.5;
    var _best = -1;
    for (var _i = 1; _i <= _len; _i++) {
        if (string_char_at(_text, _i) != " ") continue;
        if (_best < 0 || abs(_i - _mid) < abs(_best - _mid)) _best = _i;
    }
    if (_best < 0) return [_text];
    return [string_copy(_text, 1, _best - 1), string_copy(_text, _best + 1, _len - _best)];
}

/// Run by o_game in Draw GUI End, right after results_draw (which draws nothing once the
/// results are closed): the CREW KIT panel with its 2-3 cards, alone on the screen.
function perk_draft_draw() {
    if (!perk_draft_is_open()) return;
    if (global.escaped || global.busted) return;
    var _d = global.run.draft;
    var _a = min(1, _d.t / 8);   // fades in over 8 frames
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    draw_box(0, 0, _gw, _gh, c_black, 0.6 * _a);

    var _px1 = _gw * 0.5 - 620;
    var _py1 = _gh * 0.5 - 310;
    var _px2 = _gw * 0.5 + 620;
    var _py2 = _gh * 0.5 + 310;
    draw_panel(_px1, _py1, _px2, _py2, 28, HUD_DARK, 0.96 * _a);

    draw_set_valign(fa_middle);
    draw_set_halign(fa_center);
    ui_text_shadow(_gw * 0.5, _py1 + 60, "CREW KIT", 56, HUD_GOLD, _a);
    var _rank = results_open() ? global.results.rank : "?";
    // After the Big Fish (house_start's big_fish): a gold header line in the same place
    var _big_fish = house_active() && variable_struct_exists(global.house, "big_fish") && global.house.big_fish;
    if (_big_fish) {
        ui_text(_gw * 0.5, _py1 + 108, "BIG FISH: pick 1 of " + string(array_length(_d.cards)), 26, BIGFISH_GOLD, _a);
    } else {
        ui_text(_gw * 0.5, _py1 + 108, "Rank " + _rank + " - pick one perk for this run", 26, c_white, 0.7 * _a);
    }

    var _n = array_length(_d.cards);
    for (var _i = 0; _i < _n; _i++) {
        perk_draft_draw_card(_i, _n, perk_find(_d.cards[_i]), _i == _d.hover, _a);
    }

    // How to go on: the Enter part stays faint until it works (PERK_SKIP_WAIT frames without Enter)
    var _pulse = (0.6 + 0.3 * sin(current_time / 350)) * _a;
    var _take = "1-" + string(_n) + " or click: take a perk      ";
    var _skip = "Enter: skip";
    var _w1 = ui_text_width(_take, 24);
    var _w2 = ui_text_width(_skip, 24);
    var _lx = _gw * 0.5 - (_w1 + _w2) * 0.5;
    draw_set_halign(fa_left);
    ui_text(_lx, _py2 - 40, _take, 24, c_white, _pulse);
    ui_text(_lx + _w1, _py2 - 40, _skip, 24, c_white, (_d.enter_quiet >= PERK_SKIP_WAIT) ? _pulse : 0.35 * _a);

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_colour(c_white);
    draw_set_alpha(1);
}

/// One card of the draft (perk _p, card _i of _n): key cap, tag, name, text, and a note.
/// The card under the mouse is lifted 8 px and framed in gold.
function perk_draft_draw_card(_i, _n, _p, _hover, _a) {
    var _r = perk_draft_card_rect(_i, _n);
    var _x1 = _r[0];
    var _y1 = _r[1] - (_hover ? 8 : 0);
    var _x2 = _r[2];
    var _y2 = _r[3] - (_hover ? 8 : 0);
    var _cx = (_x1 + _x2) * 0.5;
    if (_hover) {
        draw_box(_x1 - 4, _y1 - 4, _x2 + 4, _y1, HUD_GOLD, _a);   // gold frame, 4 px
        draw_box(_x1 - 4, _y2, _x2 + 4, _y2 + 4, HUD_GOLD, _a);
        draw_box(_x1 - 4, _y1, _x1, _y2, HUD_GOLD, _a);
        draw_box(_x2, _y1, _x2 + 4, _y2, HUD_GOLD, _a);
    }
    draw_panel(_x1, _y1, _x2, _y2, 20, HUD_DARK, 0.96 * _a);

    // The key cap, like the HUD's: a white key with dark text
    draw_panel(_x1 + 18, _y1 + 18, _x1 + 62, _y1 + 62, 8, c_white, 0.95 * _a);
    draw_set_valign(fa_middle);
    draw_set_halign(fa_center);
    ui_text(_x1 + 40, _y1 + 40, string(_i + 1), 28, HUD_DARK, _a);

    ui_text_shadow(_cx, _y1 + 115, _p.tag, 64, perk_tag_colour(_p), _a);
    ui_text(_cx, _y1 + 190, _p.name, 32, c_white, _a);
    var _lines = perk_text_lines(_p.text, 22, 320);
    for (var _k = 0; _k < array_length(_lines); _k++) {
        ui_text(_cx, _y1 + 240 + _k * 30, _lines[_k], 22, c_white, 0.75 * _a);
    }
    var _note = "";
    if (_p.stealth) _note = "STEALTH";
    if (perk_is_instant(_p.key)) _note = "INSTANT";
    if (_note != "") ui_text(_cx, _y2 - 36, _note, 18, c_white, 0.5 * _a);
}

/// Run by o_map in Draw GUI, right under the cash / lockpicks header: "CREW" and a small chip
/// with the tag of every perk owned, from (_x, _y). Nothing when no perk is owned.
function perk_draw_owned(_x, _y) {
    if (!variable_global_exists("run") || !is_struct(global.run)) return;
    if (!variable_struct_exists(global.run, "perks")) return;
    var _n = array_length(global.run.perks);
    if (_n == 0) return;
    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    ui_text_shadow(_x, _y + 17, "CREW", 20, c_white, 0.8);
    var _cx = _x + ui_text_width("CREW", 20) + 12;
    draw_set_halign(fa_center);
    for (var _i = 0; _i < _n; _i++) {
        var _p = perk_find(global.run.perks[_i]);
        if (is_undefined(_p)) continue;
        draw_panel(_cx, _y, _cx + 56, _y + 34, 8, HUD_DARK, 0.96);
        ui_text(_cx + 28, _y + 17, _p.tag, 20, perk_tag_colour(_p), 1);
        _cx += 62;
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
