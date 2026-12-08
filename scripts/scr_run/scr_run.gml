/// scr_run - one run: the route map, cash, lockpicks.

function run_start() {
    randomize();                 // without this, every run rolls the same "random" numbers
    if (!variable_global_exists("save")) save_load();
    game_reset();                // empty bag, timer at zero (scr_game)
    global.run = {
        cash: 0,
        banked: 0,               // how much of global.loot_value is already sold
        cut: 0.8 + 0.05 * global.save.up_cut,   // the fence pays 80% of the value, more with upgrades
        picks: 3 + global.save.up_picks,
        heists: 0,
        node: 0,                 // where you are on the map
        over: false,
    };
    map_build();
}

/// Called by o_player when it reaches the exit of a house.
function heist_complete() {
    var _gain = global.loot_value - global.run.banked;
    global.run.banked = global.loot_value;
    global.run.cash += round(_gain * global.run.cut);
    global.run.heists += 1;
    if (global.map[global.run.node].kind == "boss") {
        run_end(true);
        global.escaped = true;   // shows the existing end screen; R then goes back to the hideout
    } else {
        room_goto(r_map);
    }
}

/// Ends the run and moves part of the cash into the permanent stash.
function run_end(_won) {
    if (global.run.over) return;
    global.run.over = true;
    var _keep = _won ? 1 : 0.25;         // giving up keeps a quarter
    global.save.stash += round(global.run.cash * _keep);
    global.save.rep += global.run.heists;
    save_write();
}

// ------------------------------------------------------------ the map

function map_node(_x, _y, _kind, _room, _next) {
    return { x: _x, y: _y, kind: _kind, room: _room, next: _next, done: false };
}

/// The route. x and y are screen positions on the 1920x1080 map.
/// _next lists the nodes you can go to from this one (by their number in the list).
function map_build() {
    global.map = [
        map_node( 160, 540, "start", noone,    [1, 2]),   // 0
        map_node( 460, 340, "house", tutorial, [3]),      // 1
        map_node( 460, 740, "house", level1,   [4]),      // 2
        map_node( 760, 340, "shop",  noone,    [5]),      // 3
        map_node( 760, 740, "event", noone,    [5, 6]),   // 4
        map_node(1100, 540, "house", level1,   [7]),      // 5
        map_node(1100, 840, "den",   noone,    [7]),      // 6
        map_node(1500, 540, "boss",  level1,   []),       // 7
    ];
    global.map[0].done = true;
}

function map_can_go(_i) {
    var _next = global.map[global.run.node].next;
    for (var _k = 0; _k < array_length(_next); _k++) {
        if (_next[_k] == _i) return true;
    }
    return false;
}

function map_enter(_i) {
    global.run.node = _i;
    var _node = global.map[_i];
    _node.done = true;
    switch (_node.kind) {
        case "house":
        case "boss":  room_goto(_node.room); break;
        case "shop":  room_goto(r_shop);     break;
        case "den":   room_goto(r_den);      break;
        case "event": room_goto(r_event);    break;
    }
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