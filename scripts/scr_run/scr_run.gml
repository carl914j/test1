/// scr_run - one run: the route map, cash, lockpicks.

#macro BOSS_WIN_SHARE 0.5   // share of the boss house's loot you must take for the run to count as won

function run_start() {
    randomize();                 // without this, every run rolls the same "random" numbers
    if (!variable_global_exists("save")) save_load();
    game_reset();                // empty bag, timer at zero (scr_game)
    global.run = {
        cash: 0,
        banked: 0,               // how much of global.loot_value is already sold
        cut: run_fence_cut(),    // fence pays 80%, +5% per upgrade (max 4, so never over 100%)
        picks: 3 + global.save.up_picks,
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
    };
    global.house_mod_next = "";  // the twist of the next house (map_enter), see scr_map
    global.house_mod = "";
    map_build();                 // a new route (scr_map)
}

/// The share of the loot's value the fence pays at the start of a run: 80%, +5% per "Better
/// fence cut" upgrade, at most 4 of them (so never over 100%, even with an old save that has
/// more). run_start and the hideout's planning panel both use this.
function run_fence_cut() {
    return 0.8 + 0.05 * min(global.save.up_cut, 4);
}

/// Did the burglar take the boss house's big score? True when the results panel of the boss
/// house is up and at least BOSS_WIN_SHARE of its loot was stolen (in the mansion that means
/// the vault). Walking in and straight out again is not a won run.
function run_boss_won() {
    if (!results_open()) return false;
    if (!variable_global_exists("map")) return false;
    if (global.map[global.run.node].kind != "boss") return false;
    return global.results.loot_taken >= BOSS_WIN_SHARE * global.results.loot_total;
}

/// Called by o_player when it reaches the exit of a house.
/// Sells the loot. In a house, the house is rated (scr_score) and the results panel opens:
/// o_game leaves the house (heist_leave) when the player presses a key.
function heist_complete() {
    if (results_open()) return;   // already finished: the results panel is up
    var _gain = global.loot_value - global.run.banked;
    global.run.banked = global.loot_value;
    var _cash = round(_gain * global.run.cut);
    global.run.cash += _cash;
    global.run.heists += 1;
    if (house_is_room(room)) {
        global.results = house_rate(_cash);   // bonus cash and reputation are added here
        sfx(snd_results);                     // a little jingle (the music stops, scr_audio)
        return;
    }
    heist_leave();
}

/// Leaves a finished house: back to the map, or the end screen after the boss house.
/// Run by heist_complete, or by results_step (scr_score) when the results panel is closed.
/// The run only counts as won when the boss house's big score was taken (run_boss_won):
/// otherwise you got away, but it ends like giving up (a quarter of the cash, no best time).
function heist_leave() {
    if (global.map[global.run.node].kind == "boss") {
        run_end(run_boss_won());
        global.escaped = true;   // shows the existing end screen; R then goes back to the hideout
    } else {
        room_goto(map);
    }
}

/// Ends the run and moves part of the cash into the permanent stash.
/// The reputation the houses' ranks earned is kept even when you are caught or give up.
/// A won run (the boss house escaped) can set a new best time (scr_score).
/// Counts the run in global.save.runs (First Night: tips and the first route, scr_game / scr_map).
function run_end(_won) {
    if (global.run.over) return;
    global.run.over = true;
    global.run.won = _won;
    var _keep = _won ? 1 : 0.25;         // giving up keeps a quarter
    global.save.stash += round(global.run.cash * _keep);
    global.save.rep += global.run.rep_gain;
    if (_won) score_check_best();
    global.save.runs += 1;   // the First Night tips and the cottage-only first route stop after a few runs
    save_write();            // also writes the tips seen (global.save.tips_seen)
}

// ------------------------------------------------------------ the map

/// A stop on the route map: where it is (GUI px), what it is, the room it leads to (houses),
/// the stops you can go to next, whether you have been there, its twist ("" = none, see
/// scr_map) and its column (0 = the hideout). The route is made by map_build (scr_map).
function map_node(_x, _y, _kind, _room, _next) {
    return { x: _x, y: _y, kind: _kind, room: _room, next: _next, done: false, modifier: "", col: 0 };
}

function map_can_go(_i) {
    var _next = global.map[global.run.node].next;
    for (var _k = 0; _k < array_length(_next); _k++) {
        if (_next[_k] == _i) return true;
    }
    return false;
}

/// Goes to stop _i: remembers the road for the footprints and the stop's twist for the house
/// (house_mod_start in scr_map reads it when the house starts).
function map_enter(_i) {
    array_push(global.run.trail, [global.run.node, _i]);
    global.run.node = _i;
    var _node = global.map[_i];
    _node.done = true;
    global.house_mod_next = _node.modifier;
    switch (_node.kind) {
        case "house":
        case "boss":  room_goto(_node.room); break;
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