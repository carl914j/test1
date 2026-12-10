/// scr_score - the speedrun timer, the rating of each house, reputation and the results panel.
///
/// How it works:
///   - SPEEDRUN TIMER: global.time_frames (see game_reset in scr_game) counts game frames while
///     the run is going: not in the hideout, not on the results panel, not once you are BUSTED
///     or have escaped. Counting frames (not real time) means a slow computer does not change
///     your time. It is shown as m:ss.hh (hundredths). The best time of a WON run (the boss
///     house escaped) is kept in global.save.best_time, in seconds (0 = no best time yet).
///   - EACH HOUSE: when a house starts, house_start() fills global.house with what we track:
///       start_time  - global.time_frames when the house started
///       seen        - did any person or camera ever see the burglar? (see house_note_seen)
///       seen_amount - how much eye meter they added in total (a tiny glimpse does not count)
///       alarm       - did the alarm go off? (copied from global.run_alarm at the end)
///       kicks       - doors kicked in (copied from global.run_kicks at the end)
///       wakes       - sleepers woken up (see house_note_wake)
///       loot_start  - global.loot_value when the house started
///       loot_taken  - what was stolen in this house (worked out at the end)
///       loot_total  - the value of every item and safe in the house at the start
///       par         - the target time in seconds (house_par)
///       order, order_bounty, inv_start - the house's Fence Order (house_order_start, scr_map)
///       nerve, nerve_armed, brush, nerve_pop - close calls (the "close calls" section below)
///   - RATING: reaching the exit (heist_complete in scr_run) gives up to 4 badges:
///       GHOST  - never seen, no alarm, no kicks, nobody woken up
///       SILENT - no alarm and no kicks
///       CLEAN  - everything in the house stolen
///       SPEEDY - out within the par time, with at least half the loot (SCORE_SPEEDY_SHARE)
///     GHOST and SILENT also need at least a quarter of the loot (SCORE_QUIET_SHARE): grabbing
///     one thing by the door and leaving is not a professional job.
///     GHOST and SILENT are only given in 2.5D houses: the flat rooms have nobody who can
///     catch you, so there they are always missed (a flat house is rank B at best).
///     4 badges = rank S, 3 = A, 2 = B, 1 = C, 0 = D. The rank gives reputation (S 5, A 3,
///     B 2, C 1, D 0), paid into global.save.rep when the run ends, and bonus cash
///     (S +20%, A +10% of what the house's loot sold for).
///   - RESULTS PANEL: global.results holds the rating while the panel is up. o_game draws it
///     (Draw GUI End) and waits for E / Space / Enter. While it is up the burglar stands still,
///     the timer stops and nobody can catch you (stealth_paused in scr_stealth).

#macro SCORE_SEEN_MIN    0.02   // eye meter added in total before "seen" counts (a few frames of being seen)
#macro SCORE_SPEEDY_SHARE 0.5   // SPEEDY needs at least this share of the house's loot stolen
#macro SCORE_QUIET_SHARE  0.25  // GHOST and SILENT need at least this share of the house's loot stolen
// The results panel's sequence (0.7): tally -> badge stamps -> rank slam -> count, about 2.1 s.
// Frames of the panel's own clock (_r.t), unless the comment says real frames.
#macro RESULTS_TALLY_TIME  36   // frames the TIME and LOOT numbers take to count up from 0
#macro RESULTS_POP_FIRST   40   // frame the first badge starts to stamp down
#macro RESULTS_POP_EVERY   14   // frames between two badge stamps (the rank slam is the 5th: 96)
#macro RESULTS_STAMP_TIME  6    // frames a badge stamp takes to land (1.6x -> 1x)
#macro RESULTS_SLAM_TIME   8    // frames the rank letter takes to fall onto the panel (3x -> 1x)
#macro RESULTS_SLAM_HOLD   6    // real frames the panel's clock stands still when the rank lands
#macro RESULTS_COUNT_TIME  15   // frames the +REP and the bonus cash take to count up after the slam
#macro RESULTS_FLASH_TIME  12   // real frames the white flash of the slam takes to fade
#macro RESULTS_FLASH_ALPHA 0.35 // how strong that white flash starts
#macro RESULTS_MIN_WAIT    20   // frames before a key press counts (the key that was down at the exit)
#macro RESULTS_TICK_EVERY  3    // frames between two tally ticks (12 ticks)
#macro RESULTS_TICK_LOW    0.9  // pitch of the first tally tick
#macro RESULTS_TICK_HIGH   1.3  // pitch of the last tally tick
#macro RESULTS_TICK_PAR    1.6  // pitch of the extra tick when the time is within par
#macro RESULTS_SHAKE_GOT   6    // panel shake (GUI px) when a badge you got lands
#macro RESULTS_SHAKE_MISS  2    // panel shake when a missed badge lands
#macro RESULTS_SHAKE_SLAM  14   // panel shake when the rank lands
#macro RESULTS_SHAKE_DECAY 0.6  // panel shake lost per frame
#macro RESULTS_CROSS_SLIDE 60   // GUI px a missed badge's red cross slides in from (from the right)
#macro RESULTS_CONFETTI    70   // confetti squares for an S rank
#macro RESULTS_CONFETTI_LIFE 90 // frames a confetti square lives
#macro RESULTS_CONFETTI_GRAVITY 0.25   // GUI px per frame added to a confetti square's fall speed
#macro RESULTS_SKIP_SLAM_GAIN 0.6      // volume of the slam when a skip jumps over it
#macro RESULTS_BANE_COLOUR make_color_rgb(235, 64, 52)   // "Bane" on the bane bonus line (TWISTS)
#macro SCORE_S_COLOUR    make_color_rgb(255, 214, 74)
#macro SCORE_A_COLOUR    make_color_rgb(46, 204, 113)
#macro SCORE_B_COLOUR    make_color_rgb(90, 200, 255)
#macro SCORE_C_COLOUR    make_color_rgb(230, 230, 230)
#macro SCORE_D_COLOUR    make_color_rgb(150, 150, 160)
#macro SCORE_RED         make_color_rgb(235, 64, 52)


// ============================================================== the speedrun timer

/// Seconds -> "m:ss.hh" (minutes, seconds, hundredths). With _hundredths false: "m:ss".
function score_time_text(_seconds, _hundredths = true) {
    // Whole hundredths. The tiny extra stops 1.0 from showing as 0.99 (rounding errors).
    var _hund = floor(max(0, _seconds) * 100 + 0.001);
    var _min = _hund div 6000;
    var _sec = (_hund div 100) mod 60;
    var _text = string(_min) + ":";
    if (_sec < 10) _text += "0";
    _text += string(_sec);
    if (_hundredths) {
        var _hh = _hund mod 100;
        _text += ".";
        if (_hh < 10) _text += "0";
        _text += string(_hh);
    }
    return _text;
}

/// The run's time so far, in seconds.
function score_run_seconds() {
    return global.time_frames / game_get_speed(gamespeed_fps);
}

/// Should the run timer count this frame? Run by o_game in its Step event.
/// Not in the hideout, not during the getaway beat or while the results panel is up, and not
/// once the run is over.
function score_timer_running() {
    if (room == hideout) return false;
    if (global.escaped || global.busted) return false;
    if (results_open()) return false;
    if (getaway_active()) return false;   // the getaway beat: the time is the moment you touched the exit (scr_run)
    if (global.run.over) return false;
    return true;
}

/// Run by o_game in Draw GUI End: the timer in the top right corner, and the best time
/// under it. Drawn last, so it stays on top on every screen (also on the route map).
function score_draw_timer() {
    if (room == hideout) return;
    if (global.escaped || global.busted) return;   // the end screens show the time themselves
    var _gw = display_get_gui_width();

    draw_set_valign(fa_middle);
    draw_panel(_gw - 330, 28, _gw - 24, 84, 18, HUD_DARK, 0.82);
    draw_set_halign(fa_left);
    ui_text(_gw - 306, 57, "TIME", 22, c_white, 0.6);
    draw_set_halign(fa_right);
    var _col = c_white;
    if (!score_timer_running()) _col = HUD_GOLD;   // stopped (results panel): shown in gold
    ui_text(_gw - 48, 57, score_time_text(score_run_seconds()), 30, _col, 1);

    // Best full run so far (only once there is one)
    if (global.save.best_time > 0) {
        draw_panel(_gw - 330, 92, _gw - 24, 130, 14, HUD_DARK, 0.7);
        draw_set_halign(fa_left);
        ui_text(_gw - 306, 112, "BEST", 18, c_white, 0.6);
        draw_set_halign(fa_right);
        ui_text(_gw - 48, 112, score_time_text(global.save.best_time), 22, HUD_GOLD, 0.9);
    }

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

/// Run by run_end when the boss house was escaped: a new best time is saved.
/// Sets global.run.new_best so the end screen can say "NEW BEST!".
/// Notoriety (0.8): the best time of each level is kept too, in global.save.best_by_notoriety
/// ({ "2": seconds }, the lowest), and global.run.new_best_level is set when it improves.
/// global.save.best_time stays the best of all levels.
function score_check_best() {
    var _time = score_run_seconds();
    if (global.save.best_time <= 0 || _time < global.save.best_time) {
        global.save.best_time = _time;
        global.run.new_best = true;
    }
    if (!is_struct(global.save.best_by_notoriety)) global.save.best_by_notoriety = {};
    var _bests = global.save.best_by_notoriety;
    var _key = string(notoriety());
    if (!variable_struct_exists(_bests, _key) || _time < variable_struct_get(_bests, _key)) {
        variable_struct_set(_bests, _key, _time);
        global.run.new_best_level = true;
    }
}


// ============================================================== each house

/// Is _room a house (somewhere you rob and get a rating)? The hideout, the route map,
/// the shop, the dice den and the event room are not.
function house_is_room(_room) {
    if (_room == hideout) return false;
    if (_room == map) return false;
    if (_room == shop) return false;
    if (_room == den) return false;
    if (_room == event) return false;
    return true;
}

/// The name a room is shown with: on the banner when it starts, on the results panel and
/// under the houses on the route map. The friend's flat rooms keep their own names.
/// Add a line here when you make a new house.
function house_title(_room) {
    switch (_room) {
        case h_cottage:   return "The Cottage";
        case h_bungalow:  return "The Bungalow";
        case h_townhouse: return "The Townhouse";
        case h_apartment: return "The Penthouse";
        case h_mansion:   return "The Mansion";
        case test25:      return "Test House";
        case hideout:     return "The Hideout";
    }
    return room_get_name(_room);
}

/// The par time of a house, in seconds: beat it for the SPEEDY badge.
/// Add a line here when you make a new house.
function house_par(_room) {
    switch (_room) {
        case test25:      return 90;
        case h_cottage:   return 75;    // first 2.5D house (easy)
        case h_bungalow:  return 95;    // bridge house (easy-medium)
        case h_townhouse: return 120;   // second 2.5D house (medium)
        case h_apartment: return 140;   // penthouse apartment (medium-hard)
        case h_mansion:   return 200;   // the boss house
        case tutorial:    return 60;
        case level1:      return 60;
        case level2:      return 60;
        case level3:      return 60;
    }
    return 60;   // any other house
}

/// Run by o_game on the first Step of a house (by then every item and safe in the room exists).
/// Starts tracking the house in global.house (see the top of this file).
function house_start() {
    house_mod_start();   // the house's twist from the route map, e.g. loot worth 1.5x (scr_map)

    // Everything there is to steal: the loose items, and what is locked in the safes.
    var _total = 0;
    with (o_item) _total += item_value;
    with (o_safe) _total += item_value;

    // Kicks and the alarm are counted per house (o_world25 also resets them in 2.5D rooms).
    global.run_kicks = 0;
    global.run_alarm = false;

    global.house = {
        start_time: global.time_frames,
        seen: false,
        seen_amount: 0,
        alarm_rang: false,
        kicks: 0,
        wakes: 0,
        loot_start: global.loot_value,
        loot_taken: 0,
        loot_total: _total,
        par: house_par(room),
        // coins to throw in this house (C, see scr_stealth): 2 free ones plus any bought in the shop
        coins: COIN_START,
        // Fence Order (scr_map): set by house_order_start just below
        order: "",
        order_bounty: 0,
        inv_start: array_length(global.inventory),
        // Close calls (nerve_step, below): how many were paid, the shake-off latch, per
        // person (string(npc id)) the global.time_frames of their last paid brush, and per
        // person whether they are inside brush range right now (paid when they part)
        nerve: 0,
        nerve_armed: false,
        brush: {},
        brush_near: {},
        nerve_pop: -1000,   // global.time_frames of the last CLOSE CALL popup (one per 30 frames)
        // After a slip (nerve_slip) the eye meter sits at SLIP_RESUME, above NERVE_SHAKE_HI: this
        // keeps the shake-off latch from arming again on that same high meter (nerve_step)
        nerve_slip_hold: false,
        // The HEY! slip window (slip_step, below): true once this house's one slip is used up
        slip_used: false,
        // The Big Fish of the route map (scr_map): set by map_enter for the stop you came in by
        big_fish: variable_global_exists("house_big_next") && global.house_big_next,
    };
    global.house_big_next = false;   // used up: a restarted room or the next house is no Big Fish
    slip_reset();   // no slip window carried over from the last house (slip_step)
    global.or_slam_t = 0;   // no OR chip slam carried over from the last house (loot_pickup_fx)
    // The Fence Order of the stop you came in by. It needs the new global.house, so it runs
    // here and not straight after house_mod_start (which runs before global.house is made).
    house_order_start();
    // Bought coins are packed for this house; whatever is not thrown here is left behind.
    // Only 2.5D houses have coins (C does nothing in the friend's flat rooms): there the bought
    // coins stay in the bag for the next house.
    if (style25_active() && variable_global_exists("run") && is_struct(global.run)) {
        global.house.coins += global.run.coins;
        global.run.coins = 0;
    }
}

/// Is a house being tracked right now?
function house_active() {
    return variable_global_exists("house") && is_struct(global.house);
}

/// Run by o_stealth25 every End Step while a person or a camera sees the burglar:
/// _amount is how much they added to the eye meter this step.
function house_note_seen(_amount) {
    if (!house_active()) return;
    global.house.seen_amount += _amount;
    if (global.house.seen_amount >= SCORE_SEEN_MIN) global.house.seen = true;
}

/// Run by a sleeper (stealth_sleeper_step) when it starts to get up.
function house_note_wake() {
    if (!house_active()) return;
    global.house.wakes += 1;
}

/// A badge for the results panel and the HUD chips: its name, whether you got it, a one-line
/// reason, and (_lost, only used on the HUD) whether it can no longer be earned in this house.
function house_badge(_name, _got, _why, _lost = false) {
    return { name: _name, got: _got, lost: _lost, why: _why };
}

/// The four badges of the house going on right now: GHOST, SILENT, CLEAN, SPEEDY (in that order),
/// each a struct { name, got, lost, why } (house_badge). Changes nothing, it only reads
/// global.house, global.run_alarm, global.run_kicks, global.loot_value, global.time_frames and
/// whether the room is 2.5D.
///   _final true  - the rating at the exit (house_rate): every rule, the loot shares and the
///                  empty-handed rule included. "lost" is simply "not got".
///   _final false - live, for the HUD chips (o_stealth25 Draw GUI): "lost" means it can no longer
///                  be earned in this house (seen, alarm, kicks, someone woken, over par).
///                  The loot shares are NOT a loss yet (more loot can still be taken: the loot
///                  bar on the HUD shows them). CLEAN is never lost live: "got" once all is taken.
/// The "why" lines are the same in both.
function house_badges_now(_final) {
    if (!house_active()) {
        return [
            house_badge("GHOST", false, ""),
            house_badge("SILENT", false, ""),
            house_badge("CLEAN", false, ""),
            house_badge("SPEEDY", false, ""),
        ];
    }
    var _h = global.house;
    var _alarm = global.run_alarm;
    var _kicks = global.run_kicks;
    var _taken = global.loot_value - _h.loot_start;
    var _time = (global.time_frames - _h.start_time) / game_get_speed(gamespeed_fps);

    // Walked in and straight out again without stealing anything? Then no badges at all:
    // a rank is a reward for a real robbery, not for opening the door and leaving.
    var _empty = (_taken <= 0 && _h.loot_total > 0);

    // --- GHOST: nobody saw or heard you
    var _ghost_why = "Nobody saw or heard you";
    if (_h.wakes > 0) _ghost_why = "You woke someone up";
    if (_kicks > 0) _ghost_why = "You kicked a door in";
    if (_alarm) _ghost_why = "The alarm went off";
    if (_h.seen) _ghost_why = "Someone saw you";
    var _ghost = !_h.seen && !_alarm && _kicks == 0 && _h.wakes == 0;

    // --- SILENT: no alarm, no kicks
    var _silent_why = "No alarm, no doors kicked in";
    if (_kicks == 1) _silent_why = "You kicked a door in";
    if (_kicks > 1) _silent_why = "You kicked " + string(_kicks) + " doors in";
    if (_alarm) _silent_why = "The alarm went off";
    var _silent = !_alarm && _kicks == 0;

    // --- CLEAN: everything stolen
    var _clean = (_taken >= _h.loot_total);
    var _clean_why = "You took every last thing";
    if (!_clean) _clean_why = "You left " + money_string(_h.loot_total - _taken) + " behind";

    // --- SPEEDY: out within the par time
    var _speedy = (_time <= _h.par);
    var _speedy_why = "Out within par " + score_time_text(_h.par, false);
    if (!_speedy) _speedy_why = "Slower than par " + score_time_text(_h.par, false);

    // The friend's flat rooms (tutorial, level1-3) have nobody and nothing that can see or hear
    // you, so GHOST and SILENT would come for free there. Only 2.5D houses can earn them:
    // a flat house is rated on CLEAN and SPEEDY only (rank B at best).
    if (!style25_active()) {
        _ghost = false;
        _silent = false;
        _ghost_why = "Nobody here to sneak past";
        _silent_why = "No alarm here to beat";
    }

    // Live (the HUD): what can no longer be earned. Stop here: the loot rules below can still
    // change while you are in the house.
    if (!_final) {
        return [
            house_badge("GHOST", _ghost, _ghost_why, !_ghost),
            house_badge("SILENT", _silent, _silent_why, !_silent),
            house_badge("CLEAN", _clean, _clean_why, false),
            house_badge("SPEEDY", _speedy, _speedy_why, !_speedy),
        ];
    }

    // A quick grab by the door is not a robbery: SPEEDY needs half of the loot, GHOST and
    // SILENT a quarter of it (so a dash in and out can't earn rank A).
    var _share = 1;
    if (_h.loot_total > 0) _share = _taken / _h.loot_total;
    if (_speedy && _share < SCORE_SPEEDY_SHARE) {
        _speedy = false;
        _speedy_why = "Fast, but less than half the loot";
    }
    if (_ghost && _share < SCORE_QUIET_SHARE) {
        _ghost = false;
        _ghost_why = "Unseen, but less than a quarter of the loot";
    }
    if (_silent && _share < SCORE_QUIET_SHARE) {
        _silent = false;
        _silent_why = "Quiet, but less than a quarter of the loot";
    }

    // Left empty-handed: every badge is lost (rank D, no reputation, no bonus)
    if (_empty) {
        _ghost = false;
        _silent = false;
        _clean = false;
        _speedy = false;
        _ghost_why = "You left empty-handed";
        _silent_why = "You left empty-handed";
        _clean_why = "You left empty-handed";
        _speedy_why = "You left empty-handed";
    }

    return [
        house_badge("GHOST", _ghost, _ghost_why, !_ghost),
        house_badge("SILENT", _silent, _silent_why, !_silent),
        house_badge("CLEAN", _clean, _clean_why, !_clean),
        house_badge("SPEEDY", _speedy, _speedy_why, !_speedy),
    ];
}

/// The line of a toast when a HUD chip is lost: "GHOST lost: someone saw you".
/// _b is a badge struct from house_badges_now.
function house_badge_lost_text(_b) {
    var _why = _b.why;
    if (string_length(_why) > 0) {
        _why = string_lower(string_char_at(_why, 1)) + string_delete(_why, 1, 1);
    }
    return _b.name + " lost: " + _why;
}

/// Run by heist_complete: rates the house that was just finished.
/// _cash is what the house's loot sold for (the bonus is a share of it).
/// Pays the bonus cash and adds the reputation to global.run, and returns the results
/// for the panel (stored in global.results by heist_complete).
/// The badges themselves come from house_badges_now(true).
function house_rate(_cash) {
    if (!house_active()) house_start();   // should not happen, but never crash
    var _h = global.house;
    _h.alarm_rang = global.run_alarm;
    _h.kicks = global.run_kicks;
    _h.loot_taken = global.loot_value - _h.loot_start;
    var _time = (global.time_frames - _h.start_time) / game_get_speed(gamespeed_fps);

    // --- The four badges (GHOST, SILENT, CLEAN, SPEEDY): see house_badges_now
    var _badges = house_badges_now(true);

    // --- Rank: one letter per number of badges, and what it pays
    var _count = 0;
    for (var _i = 0; _i < array_length(_badges); _i++) {
        if (_badges[_i].got) _count += 1;
    }
    var _ranks = ["D", "C", "B", "A", "S"];
    var _reps = [0, 1, 2, 3, 5];
    var _bonus_share = [0, 0, 0, 0.1, 0.2];
    var _rep = _reps[_count];
    var _bonus = round(_cash * _bonus_share[_count]);

    global.run.cash += _bonus;
    global.run.rep_gain += _rep;

    // --- A bane house (a red twist on the map, scr_map) pays more at rank B or better
    var _bane = map_mods_bane(variable_global_exists("house_mods") ? global.house_mods : []);
    var _bane_bonus = 0;
    var _bane_rep = 0;
    if (_bane && _count >= TWIST_BANE_RANK) {
        _bane_bonus = round(_cash * TWIST_BANE_CASH);
        _bane_rep = TWIST_BANE_REP;
    }
    global.run.cash += _bane_bonus;
    global.run.rep_gain += _bane_rep;

    // --- The Big Fish (scr_map) pays BIGFISH_REP more at rank B or better (its 3-card Crew Kit
    //     draft at rank C or better is perk_offer_count in scr_run)
    var _big_fish = variable_struct_exists(_h, "big_fish") && _h.big_fish;
    var _big_rep = (_big_fish && _count >= TWIST_BANE_RANK) ? BIGFISH_REP : 0;
    global.run.rep_gain += _big_rep;

    // --- A filled Fence Order (scr_map) pays its bounty and ORDER_REP at ANY rank: you got out
    //     with the item (a bust never comes here)
    var _order = "";
    if (variable_struct_exists(_h, "order")) _order = _h.order;
    var _order_filled = house_order_filled();
    var _order_bonus = 0;
    var _order_rep = 0;
    if (_order_filled) {
        _order_bonus = _h.order_bounty;
        _order_rep = ORDER_REP;
    }
    global.run.cash += _order_bonus;
    global.run.rep_gain += _order_rep;

    // --- Close calls (nerve_step) pay NERVE_CASH each (at most NERVE_MAX were counted)
    var _nerve = 0;
    if (variable_struct_exists(_h, "nerve")) _nerve = _h.nerve;
    var _nerve_cash = _nerve * NERVE_CASH;
    global.run.cash += _nerve_cash;

    // --- Out the door with the alarm about to run out (the getaway beat, scr_run): BY A HAIR
    //     pays BY_A_HAIR_CASH. _spare is the seconds of alarm left at the exit (-1: no alarm).
    var _spare = -1;
    if (variable_global_exists("getaway_spare")) _spare = global.getaway_spare;
    var _hair_cash = 0;
    if (_spare >= 0 && _spare < GETAWAY_HAIR) _hair_cash = BY_A_HAIR_CASH;
    global.run.cash += _hair_cash;

    // Only count the house as robbed when something was actually stolen
    if (_h.loot_taken > 0) global.run.houses += 1;

    // The trophy trail: the map shows this stop's rank letter from now on (map_node_rank)
    if (variable_struct_exists(global.run, "log")) {
        array_push(global.run.log, { node: global.run.node, rank: _ranks[_count] });
    }

    return {
        time: _time,
        par: _h.par,
        loot_taken: _h.loot_taken,
        loot_total: _h.loot_total,
        badges: _badges,
        rank: _ranks[_count],
        rep: _rep,
        bonus: _bonus,
        bane: _bane,               // the house had a bane twist (scr_map)
        bane_bonus: _bane_bonus,   // extra cash it paid (0 below rank B)
        bane_rep: _bane_rep,       // extra REP it paid (0 below rank B)
        big_fish: _big_fish,       // the house was the Big Fish (scr_map)
        big_rep: _big_rep,         // extra REP the Big Fish paid (0 below rank B)
        order: _order,             // the house's Fence Order ("" = none, scr_map)
        order_filled: _order_filled,
        order_bonus: _order_bonus, // the bounty it paid (0 when missed)
        order_rep: _order_rep,     // the REP it paid (0 when missed)
        nerve: _nerve,             // close calls counted (nerve_step)
        nerve_cash: _nerve_cash,   // what they paid
        spare: _spare,             // seconds of alarm left at the exit (-1: no alarm, scr_run)
        hair_cash: _hair_cash,     // what a BY A HAIR getaway paid (0 otherwise)
        t: 0,          // frames since the panel opened (for the badges popping in)
        done: false,   // true once the player pressed a key to leave
    };
}


// ============================================================== the results panel

/// Is the results panel up (or has it just been closed, while we leave the house)?
function results_open() {
    return variable_global_exists("results") && is_struct(global.results);
}

/// The frame (of the panel's own clock) at which badge _i starts to stamp down. The rank
/// letter is _i = 4: its slam starts there (results_slam_time).
function results_pop_time(_i) {
    return RESULTS_POP_FIRST + _i * RESULTS_POP_EVERY;
}

/// Run by o_game every Step: the panel's clock with the sounds and kicks of the sequence
/// (tally -> badge stamps -> rank slam -> count, see results_events), the shake, flash and
/// confetti, and E / Space / Enter. The first press skips to the end (everything shown at
/// once); the next one leaves the house.
/// The clock _r.t stands still for RESULTS_SLAM_HOLD frames when the rank lands (_r.fx.hold).
/// The animation state _r.fx is added here, on the panel's first frame (results_fx_make).
function results_step() {
    if (!results_open()) return;
    var _r = global.results;
    if (_r.done) return;
    var _fx = results_fx_make(_r);

    // The panel's clock: it holds for a moment when the rank slams down
    if (_fx.hold > 0) {
        _fx.hold -= 1;
    } else {
        _r.t += 1;
        results_events(_r, _fx);   // whatever happens at this frame of the clock
    }
    results_fx_step(_fx);          // shake, flash and confetti run in real frames

    if (_r.t < RESULTS_MIN_WAIT) return;
    var _pressed = keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space) || keyboard_check_pressed(vk_enter);
    if (!_pressed) return;
    if (_r.t < results_all_shown()) {
        results_skip(_r, _fx);   // show everything at once
        return;
    }
    // Leave: the panel stays "open" (done) until the next room, so the burglar, who is still
    // standing in the exit, cannot finish the house a second time this frame.
    _r.done = true;
    heist_leave();
}

/// How big a badge stamp that starts at frame _start is drawn: 0 before, then it lands from
/// 1.6x to 1x over RESULTS_STAMP_TIME frames (speeding up, like a stamp coming down), then 1.
function results_pop_scale(_t, _start) {
    if (_t < _start) return 0;
    var _k = (_t - _start) / RESULTS_STAMP_TIME;
    if (_k >= 1) return 1;
    return 1.6 - 0.6 * _k * _k;
}

/// A green tick or a red cross in a round badge, at (_x, _y), _scale 0..1.6.
function results_draw_mark(_x, _y, _got, _scale) {
    var _r = 22 * _scale;
    var _col = _got ? HUD_GREEN : SCORE_RED;
    draw_set_colour(_col);
    draw_circle(_x, _y, _r, false);
    draw_set_colour(c_white);
    var _w = 5 * _scale;
    if (_got) {
        draw_line_width(_x - 10 * _scale, _y + 1 * _scale, _x - 3 * _scale, _y + 8 * _scale, _w);
        draw_line_width(_x - 3 * _scale, _y + 8 * _scale, _x + 11 * _scale, _y - 8 * _scale, _w);
    } else {
        draw_line_width(_x - 8 * _scale, _y - 8 * _scale, _x + 8 * _scale, _y + 8 * _scale, _w);
        draw_line_width(_x - 8 * _scale, _y + 8 * _scale, _x + 8 * _scale, _y - 8 * _scale, _w);
    }
    draw_set_colour(c_white);
}

/// The colour of a rank letter.
function results_rank_colour(_rank) {
    switch (_rank) {
        case "S": return SCORE_S_COLOUR;
        case "A": return SCORE_A_COLOUR;
        case "B": return SCORE_B_COLOUR;
        case "C": return SCORE_C_COLOUR;
    }
    return SCORE_D_COLOUR;
}

/// Run by o_game in Draw GUI End: the results panel of the house that was just finished.
/// The TIME and LOOT numbers tally up, the four badges stamp down one by one, the big rank
/// letter slams onto the panel, then the reputation and bonus cash it pays count up.
/// Everything inside the panel moves with the panel's shake (_r.fx.ox, oy); the dim
/// background does not. Nothing is drawn once the panel is closed (done).
function results_draw() {
    if (!results_open()) return;
    var _r = global.results;
    if (_r.done) return;
    if (global.escaped || global.busted) return;

    // The animation state (results_step adds it on its first frame: maybe not yet)
    var _fx = undefined;
    if (variable_struct_exists(_r, "fx")) _fx = variable_struct_get(_r, "fx");
    var _ox = 0;
    var _oy = 0;
    if (!is_undefined(_fx)) {
        _ox = _fx.ox;
        _oy = _fx.oy;
    }

    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    draw_box(0, 0, _gw, _gh, c_black, 0.6);

    // The panel, moved by the shake (whole GUI pixels)
    var _cx = _gw * 0.5 + _ox;
    var _px1 = _gw * 0.5 - 520 + _ox;
    var _px2 = _gw * 0.5 + 520 + _ox;
    var _py1 = _gh * 0.5 - 380 + _oy;
    var _py2 = _gh * 0.5 + 380 + _oy;
    draw_panel(_px1, _py1, _px2, _py2, 28, HUD_DARK, 0.96);

    draw_set_valign(fa_middle);
    draw_set_halign(fa_center);
    ui_text_shadow(_cx, _py1 + 70, "HOUSE CLEARED", 64, HUD_GREEN, 1);
    ui_text(_cx, _py1 + 118, house_title(room), 26, c_white, 0.7);

    // --- 1 Time and loot (left column): counting up from 0 (the tally)
    var _lx = _px1 + 60;
    var _vx = _px1 + 620;   // right edge of the values
    var _tally = results_ease_out(min(1, _r.t / RESULTS_TALLY_TIME));
    var _time_col = c_white;
    if (_r.t >= RESULTS_TALLY_TIME && _r.time <= _r.par) _time_col = HUD_GREEN;   // within par: green once counted
    draw_set_halign(fa_left);
    ui_text(_lx, _py1 + 160, "TIME", 28, c_white, 0.7);
    ui_text(_lx, _py1 + 210, "LOOT", 28, c_white, 0.7);
    draw_set_halign(fa_right);
    ui_text(_vx, _py1 + 160, score_time_text(_r.time * _tally) + "   par " + score_time_text(_r.par, false), 30, _time_col, 1);
    ui_text(_vx, _py1 + 210, money_string(round(_r.loot_taken * _tally)) + " / " + money_string(_r.loot_total), 30, HUD_GOLD, 1);
    draw_box(_lx, _py1 + 250, _vx, _py1 + 252, c_white, 0.2);

    // --- 2 The four badges, stamped down one by one. A missed one's cross slides in from the right.
    for (var _i = 0; _i < array_length(_r.badges); _i++) {
        var _badge = _r.badges[_i];
        var _start = results_pop_time(_i);
        if (_r.t < _start) continue;
        var _scale = results_pop_scale(_r.t, _start);
        var _k = min(1, (_r.t - _start) / RESULTS_STAMP_TIME);
        var _slide = 0;
        if (!_badge.got) _slide = round(RESULTS_CROSS_SLIDE * (1 - results_ease_out(_k)));
        var _by = _py1 + 310 + _i * 92;
        results_draw_mark(_lx + 24 + _slide, _by, _badge.got, _scale);
        draw_set_halign(fa_left);
        var _name_col = _badge.got ? c_white : make_color_rgb(150, 150, 160);
        ui_text(_lx + 66, _by - 14, _badge.name, 32 * _scale, _name_col, 1);
        ui_text(_lx + 66, _by + 20, _badge.why, 22, c_white, 0.65 * _k);
    }

    // --- 3 The rank letter falls onto the panel (3x -> 1x), 4 then what it pays counts up
    var _rx = _px2 - 210;
    var _ry = _py1 + 340;
    var _slam = results_slam_time();
    var _impact = results_impact_time();
    if (_r.t >= _slam) {
        draw_set_halign(fa_center);
        ui_text(_rx, _py1 + 170, "RANK", 30, c_white, 0.7);
        var _rank_scale = results_slam_scale(_r.t);
        ui_text_shadow(_rx, _ry, _r.rank, 230 * _rank_scale, results_rank_colour(_r.rank), 1);
    }
    if (_r.t >= _impact) {
        var _count = results_ease_out(min(1, (_r.t - _impact) / RESULTS_COUNT_TIME));
        draw_set_halign(fa_center);
        ui_text(_rx, _py1 + 500, "+" + string(round(_r.rep * _count)) + " REP", 36, c_white, 1);
        var _bonus_text = "No bonus";
        if (_r.bonus > 0) _bonus_text = "Bonus +" + money_string(round(_r.bonus * _count));
        ui_text(_rx, _py1 + 550, _bonus_text, 30, HUD_GOLD, (_r.bonus > 0) ? 1 : 0.5);
        results_draw_bane(_r, _rx, _py1 + 596, _count);   // the TWISTS bane bonus, if this house had one
        results_draw_order(_r, _rx, _py1 + 636, _count);  // the Fence Order, if this house had one
        results_draw_nerve(_r, _lx, _py1 + 648, _count);  // close calls (left column), if any
        results_draw_spare(_r, _lx, _py1 + 680, _count);  // the alarm seconds left at the exit, if it rang
    }

    // --- How to go on (once everything is shown)
    if (_r.t >= results_all_shown()) {
        draw_set_halign(fa_center);
        ui_text(_cx, _py2 - 50, "Press E, Space or Enter to continue", 26, c_white, 0.6 + 0.3 * sin(current_time / 350));
    }

    // --- The white flash of the slam, and the S rank's confetti (not moved by the shake)
    if (!is_undefined(_fx)) {
        if (_fx.flash > 0) draw_box(0, 0, _gw, _gh, c_white, RESULTS_FLASH_ALPHA * _fx.flash / RESULTS_FLASH_TIME);
        results_draw_confetti(_fx);
    }

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_colour(c_white);
    draw_set_alpha(1);
}

/// The frame of the panel's clock where the rank letter starts to fall (96).
function results_slam_time() {
    return results_pop_time(4);
}

/// The frame of the panel's clock where the rank letter lands (104): the slam, the hold,
/// the flash, the confetti. The +REP and the bonus count up from here.
function results_impact_time() {
    return results_slam_time() + RESULTS_SLAM_TIME;
}

/// The frame of the panel's clock where everything is shown (120): the count is done and
/// "Press E ..." appears. A skip jumps straight here.
function results_all_shown() {
    return results_impact_time() + RESULTS_COUNT_TIME + 1;
}

/// 0..1 that starts fast and slows down at the end (a number counting up and settling).
function results_ease_out(_k) {
    return 1 - power(1 - _k, 3);
}

/// Which part of the sequence the panel's clock _t is in, and how far into it (0..1):
/// { step: "tally" | "badges" | "slam" | "count" | "done", k }. tools/results_sim.py mirrors it.
function results_phase(_t) {
    if (_t < RESULTS_POP_FIRST) return { step: "tally", k: min(1, _t / RESULTS_TALLY_TIME) };
    var _slam = results_slam_time();
    if (_t < _slam) return { step: "badges", k: (_t - RESULTS_POP_FIRST) / (_slam - RESULTS_POP_FIRST) };
    var _impact = results_impact_time();
    if (_t < _impact) return { step: "slam", k: (_t - _slam) / RESULTS_SLAM_TIME };
    if (_t < results_all_shown()) return { step: "count", k: min(1, (_t - _impact) / RESULTS_COUNT_TIME) };
    return { step: "done", k: 1 };
}

/// How big the rank letter is drawn at clock _t: 3x when it starts to fall, 1x when it lands
/// (speeding up as it falls), 1 after.
function results_slam_scale(_t) {
    var _k = clamp((_t - results_slam_time()) / RESULTS_SLAM_TIME, 0, 1);
    return 3 - 2 * _k * _k;
}

/// The pitch of the tally tick at clock _t (ticks at 1, 4, 7 ... 34): rising from
/// RESULTS_TICK_LOW to RESULTS_TICK_HIGH over the 12 ticks.
function results_tick_pitch(_t) {
    var _last = (RESULTS_TALLY_TIME - 2) div RESULTS_TICK_EVERY;   // index of the last tick (11)
    var _index = (_t - 1) div RESULTS_TICK_EVERY;
    return lerp(RESULTS_TICK_LOW, RESULTS_TICK_HIGH, _index / _last);
}

/// The panel's animation state, added to the results struct on the panel's first frame
/// (never in house_rate). Returns it.
///   hold      - real frames left that the panel's clock stands still (the slam)
///   shake     - how hard the panel shakes (GUI px), ox / oy this frame's shake
///   flash     - real frames left of the white flash
///   confetti  - the S rank's confetti: { x, y, vx, vy, size, col, life }
///   slam_played, confetti_made - so a skip never plays or makes them twice
///   skipped   - true once the player skipped the sequence
function results_fx_make(_r) {
    if (!variable_struct_exists(_r, "fx")) {
        _r.fx = {
            hold: 0,
            shake: 0,
            ox: 0,
            oy: 0,
            flash: 0,
            confetti: [],
            slam_played: false,
            confetti_made: false,
            skipped: false,
        };
    }
    return _r.fx;
}

/// Run by results_step when the panel's clock moves on to a new frame: the sounds and kicks
/// that belong to that frame. Only ever run once per frame of the clock (a skip jumps over
/// the rest, so no tick or stamp is played twice).
function results_events(_r, _fx) {
    var _t = _r.t;

    // 1 The tally: a tick every RESULTS_TICK_EVERY frames, rising in pitch. Done: one high
    //   tick if the time is within par (it turns green).
    if (_t >= 1 && _t < RESULTS_TALLY_TIME && (_t - 1) mod RESULTS_TICK_EVERY == 0) {
        sfx(snd_tally_tick, undefined, undefined, 0.5, results_tick_pitch(_t));
    }
    if (_t == RESULTS_TALLY_TIME && _r.time <= _r.par) {
        sfx(snd_tally_tick, undefined, undefined, 0.6, RESULTS_TICK_PAR);
    }

    // 2 A badge stamp lands
    for (var _i = 0; _i < array_length(_r.badges); _i++) {
        if (_t == results_pop_time(_i) + RESULTS_STAMP_TIME) {
            if (_r.badges[_i].got) {
                sfx(snd_stamp_good);
                _fx.shake = max(_fx.shake, RESULTS_SHAKE_GOT);
            } else {
                sfx(snd_stamp_bad);
                _fx.shake = max(_fx.shake, RESULTS_SHAKE_MISS);
            }
        }
    }

    // 3 The rank letter lands: the clock holds, a boom, a big shake and a white flash.
    //   S: confetti and a fanfare. D: a sad trombone.
    if (_t == results_impact_time()) {
        _fx.hold = RESULTS_SLAM_HOLD;
        _fx.slam_played = true;
        sfx(snd_rank_slam);
        _fx.shake = max(_fx.shake, RESULTS_SHAKE_SLAM);
        _fx.flash = RESULTS_FLASH_TIME;
        if (_r.rank == "S") {
            results_confetti_burst(_fx);
            sfx(snd_rank_s);
        }
        if (_r.rank == "D") sfx(snd_rank_d);
    }
}

/// Run by results_step every frame (real frames, also while the clock holds): the panel's
/// shake (a new random offset of whole GUI pixels, dying down), the flash fading, and the
/// confetti flying and falling.
function results_fx_step(_fx) {
    _fx.ox = round(random_range(-_fx.shake, _fx.shake));
    _fx.oy = round(random_range(-_fx.shake, _fx.shake));
    _fx.shake = max(0, _fx.shake - RESULTS_SHAKE_DECAY);
    _fx.flash = max(0, _fx.flash - 1);

    var _keep = [];
    for (var _i = 0; _i < array_length(_fx.confetti); _i++) {
        var _c = _fx.confetti[_i];
        _c.x += _c.vx;
        _c.y += _c.vy;
        _c.vy += RESULTS_CONFETTI_GRAVITY;
        _c.life -= 1;
        if (_c.life > 0) array_push(_keep, _c);
    }
    _fx.confetti = _keep;
}

/// The first key press before everything is shown: jump to the end of the sequence. No tick or
/// stamp is played again; the slam is heard once (a bit quieter) if it had not been yet, and
/// an S rank still gets its confetti.
function results_skip(_r, _fx) {
    _r.t = results_all_shown();
    _fx.hold = 0;
    _fx.skipped = true;
    if (!_fx.slam_played) {
        _fx.slam_played = true;
        sfx(snd_rank_slam, undefined, undefined, RESULTS_SKIP_SLAM_GAIN);
    }
    if (_r.rank == "S" && !_fx.confetti_made) results_confetti_burst(_fx);
}

/// The S rank's confetti: RESULTS_CONFETTI little gold and white squares bursting up from the
/// rank letter (GUI pixels), then falling.
function results_confetti_burst(_fx) {
    if (_fx.confetti_made) return;
    _fx.confetti_made = true;
    var _x = display_get_gui_width() * 0.5 + 520 - 210;    // where the rank letter is (results_draw)
    var _y = display_get_gui_height() * 0.5 - 380 + 340;
    repeat (RESULTS_CONFETTI) {
        array_push(_fx.confetti, {
            x: _x + random_range(-40, 40),
            y: _y + random_range(-40, 40),
            vx: random_range(-3, 3),
            vy: random_range(-12, -6),
            size: choose(4, 6, 8),
            col: choose(HUD_GOLD, c_white),
            life: RESULTS_CONFETTI_LIFE,
        });
    }
}

/// Draws the confetti (fading out in its last 20 frames).
function results_draw_confetti(_fx) {
    for (var _i = 0; _i < array_length(_fx.confetti); _i++) {
        var _c = _fx.confetti[_i];
        var _x = round(_c.x);
        var _y = round(_c.y);
        draw_box(_x, _y, _x + _c.size, _y + _c.size, _c.col, min(1, _c.life / 20));
    }
}

/// The house's bane bonus (the TWISTS track adds bane_bonus and bane_rep to global.results),
/// centred on _x at _y: "Bane bonus +$X  +N REP", counting up with the bonus (_count 0..1).
/// The Big Fish (_r.big_fish) says "Big fish bonus +$X  +N REP" (gold) instead, its REP being
/// bane_rep + big_rep: the same line, so the panel's layout does not change.
/// Draws nothing when the results have no bane bonus (and no Big Fish REP).
function results_draw_bane(_r, _x, _y, _count) {
    if (!variable_struct_exists(_r, "bane_bonus")) return;
    var _fish = variable_struct_exists(_r, "big_fish") && _r.big_fish;
    var _rep = 0;
    if (variable_struct_exists(_r, "bane_rep")) _rep = _r.bane_rep;
    if (_fish && variable_struct_exists(_r, "big_rep")) _rep += _r.big_rep;
    if (_r.bane_bonus <= 0 && !(_fish && _rep > 0)) return;
    var _px = 24;
    var _part1 = _fish ? "Big fish" : "Bane";
    var _col1 = _fish ? BIGFISH_GOLD : RESULTS_BANE_COLOUR;
    var _part2 = " bonus +" + money_string(round(_r.bane_bonus * _count));
    var _part3 = "  +" + string(round(_rep * _count)) + " REP";
    var _w1 = ui_text_width(_part1, _px);
    var _w2 = ui_text_width(_part2, _px);
    var _w3 = ui_text_width(_part3, _px);
    var _left = round(_x - (_w1 + _w2 + _w3) / 2);
    draw_set_halign(fa_left);
    ui_text(_left, _y, _part1, _px, _col1, 1);
    ui_text(_left + _w1, _y, _part2, _px, HUD_GOLD, 1);
    ui_text(_left + _w1 + _w2, _y, _part3, _px, c_white, 1);
    draw_set_halign(fa_center);
}


// ============================================================== Fence Orders and close calls on the results panel

/// The house's Fence Order (scr_map), centred on _x at _y like results_draw_bane:
/// "Order filled +$X  +1 REP" (gold, white), counting up with _count (0..1); or a dim
/// "Order missed: <name>" when it was not filled. Nothing when the house had no order.
function results_draw_order(_r, _x, _y, _count) {
    if (!variable_struct_exists(_r, "order")) return;
    if (_r.order == "") return;
    var _px = 24;
    if (!_r.order_filled) {
        draw_set_halign(fa_center);
        ui_text(_x, _y, "Order missed: " + _r.order, _px, c_white, 0.5);
        return;
    }
    var _part1 = "Order";
    var _part2 = " filled +" + money_string(round(_r.order_bonus * _count));
    var _part3 = "  +" + string(round(_r.order_rep * _count)) + " REP";
    var _w1 = ui_text_width(_part1, _px);
    var _w2 = ui_text_width(_part2, _px);
    var _w3 = ui_text_width(_part3, _px);
    var _left = round(_x - (_w1 + _w2 + _w3) / 2);
    draw_set_halign(fa_left);
    ui_text(_left, _y, _part1, _px, HUD_GOLD, 1);
    ui_text(_left + _w1, _y, _part2, _px, c_white, 1);
    ui_text(_left + _w1 + _w2, _y, _part3, _px, c_white, 1);
    draw_set_halign(fa_center);
}

/// The close calls of the house, from _x (left aligned) at _y: "Nerve x3" in white and
/// " +$75" in gold, the cash counting up with _count (0..1). Nothing when there were none.
function results_draw_nerve(_r, _x, _y, _count) {
    if (!variable_struct_exists(_r, "nerve")) return;
    if (_r.nerve <= 0) return;
    var _px = 24;
    var _part1 = "Nerve x" + string(_r.nerve);
    var _part2 = " +" + money_string(round(_r.nerve_cash * _count));
    draw_set_halign(fa_left);
    ui_text(_x, _y, _part1, _px, c_white, 1);
    ui_text(_x + ui_text_width(_part1, _px), _y, _part2, _px, HUD_GOLD, 1);
    draw_set_halign(fa_center);
}


/// The seconds of alarm left when you got out (the getaway beat, scr_run), from _x (left
/// aligned) at _y: "Spare 0.8 s" in red, and " +$40 by a hair" in gold (counting up with
/// _count, 0..1) when it was under GETAWAY_HAIR. Nothing when the alarm did not ring.
function results_draw_spare(_r, _x, _y, _count) {
    if (!variable_struct_exists(_r, "spare")) return;
    if (_r.spare < 0) return;
    var _px = 22;
    var _part1 = "Spare " + string_format(floor(_r.spare * 10) / 10, 1, 1) + " s";   // rounded down, like the stamp
    draw_set_halign(fa_left);
    ui_text(_x, _y, _part1, _px, SCORE_RED, 1);
    if (variable_struct_exists(_r, "hair_cash") && _r.hair_cash > 0) {
        var _part2 = "  +" + money_string(round(_r.hair_cash * _count)) + " by a hair";
        ui_text(_x + ui_text_width(_part1, _px), _y, _part2, _px, HUD_GOLD, 1);
    }
    draw_set_halign(fa_center);
}


// ============================================================== close calls (0.8)
// A CLOSE CALL is a near miss the player already feels; each one pays NERVE_CASH at the exit
// (house_rate), at most NERVE_MAX per house, with a white "CLOSE CALL" popup, an exhale, a dip
// in the tension music and one skipped heartbeat (scr_audio). Two kinds:
//   BRUSH     - an awake person who does NOT see you passes within NERVE_BRUSH_DIST, with no
//               wall or shut door between; or, while you hide in a wardrobe, a searcher
//               ("look" / "check") comes within NERVE_HIDE_DIST. It pays when the two PART
//               (global.house.brush_near remembers who is inside the range) and only if that
//               person still does not see you: someone who walks on into you busts you
//               (global.busted, nerve_step returns) and someone standing next to you pays
//               nothing until you separate. Once per person per NERVE_COOLDOWN frames
//               (global.house.brush). A brush never touches house.seen, so it never costs GHOST.
//   SHAKE-OFF - the eye meter reached NERVE_SHAKE_HI and drained back to NERVE_SHAKE_LO
//               without the alarm (global.house.nerve_armed is the latch). While you hide and a
//               searcher is hunting YOUR wardrobe (search_wardrobe == your hide_prop: it saw you
//               climb in, and the bust takes longer than the drain), the payout waits with the
//               latch kept: it pays once that searcher gives up (search_wardrobe back to noone)
//               if the meter is still low, and never if the hunt ends in a bust.
//   SLIP      - (0.9) breaking line of sight inside the HEY! window (slip_step, below):
//               nerve_slip counts it like a close call and disarms the shake-off latch, holding
//               it (global.house.nerve_slip_hold) while the meter drains from SLIP_RESUME, so the
//               same escape is never paid twice.
// tools/nerve_sim.py is a Python copy of these rules.

#macro NERVE_BRUSH_DIST  40     // px (box centres): an unseeing person this close is a brush
#macro NERVE_HIDE_DIST   56     // px: a searcher this close to you in a wardrobe is a brush
#macro NERVE_COOLDOWN    240    // frames before the same person can brush you again
#macro NERVE_SHAKE_HI    0.7    // the eye meter must reach this ...
#macro NERVE_SHAKE_LO    0.1    // ... and drain to this, without the alarm, for a shake-off
#macro NERVE_MAX         4      // close calls paid per house
#macro NERVE_CASH        25     // $ per close call
#macro NERVE_RELIEF      0.25   // how much the tension music dips right after one (scr_audio)
#macro NERVE_RELIEF_TIME 60     // frames the dip takes to fade
#macro NERVE_POP_GAP     30     // frames between two CLOSE CALL popups (and their sounds)

/// Run by o_stealth25 at the END of its End Step (after the eye meter is updated; by then the
/// paused and hitstop exits have already returned). Looks for close calls (see above).
/// Only in a 2.5D house, never once busted or while the alarm rings. Changes nothing on the
/// people (o_npc25): it only reads them; the per-person cooldown lives in global.house.brush.
function nerve_step() {
    if (!house_active()) return;
    if (!variable_struct_exists(global.house, "nerve")) return;   // an old house struct
    if (global.alarm_on) {
        global.house.nerve_armed = false;   // an alarm cancels a shake-off in progress
        if (variable_global_exists("nerve_relief")) global.nerve_relief = 0;   // and a tension dip
        return;
    }
    if (global.busted) return;
    if (!style25_active() || !house_is_room(room) || room == hideout) return;
    if (!instance_exists(o_player)) return;

    // Where the burglar is (box centre) and whether they hide in a wardrobe
    var _px = 0;
    var _py = 0;
    var _hide_prop = noone;   // the wardrobe the burglar hides in (noone when not hiding)
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
        _hide_prop = hide_prop;
    }
    var _hidden = stealth_player_hidden();

    // BRUSH: paid when a close, unseeing person and the burglar part; one per person per
    // NERVE_COOLDOWN frames
    var _brushes = 0;
    var _hunted = false;      // a searcher is hunting the wardrobe you hide in (read-only here)
    if (!variable_struct_exists(global.house, "brush_near")) global.house.brush_near = {};
    var _brush = global.house.brush;
    var _near = global.house.brush_near;
    var _now = global.time_frames;
    with (o_npc25) {
        var _close = false;
        var _d = point_distance(box_cx(), box_cy(), _px, _py);
        if (_hidden && _hide_prop != noone && search != "" && search_wardrobe == _hide_prop) _hunted = true;
        if (_hidden) {
            // a searcher who saw you climb in (search_wardrobe is your wardrobe) will find you:
            // that is a bust coming, never a close call
            // ("listen": stopped at your wardrobe to listen, nerves in scr_stealth. A look that
            // becomes a listen stays one brush; a gasp turns it into a "check" of your wardrobe.)
            _close = (search == "look" || search == "check" || search == "listen") && search_wardrobe != _hide_prop
                && _d < NERVE_HIDE_DIST;
        } else {
            _close = stealth_npc_awake() && !seeing && _d < NERVE_BRUSH_DIST
                && !stealth_wall_on_line(box_cx(), box_cy(), _px, _py);
        }
        var _key = string(id);
        var _was = variable_struct_exists(_near, _key) && variable_struct_get(_near, _key);
        if (_close) {
            variable_struct_set(_near, _key, true);   // close: wait until they part
        } else if (_was) {
            variable_struct_set(_near, _key, false);   // global.house.brush_near, not the person
            // They parted without a grab (a grab sets global.busted and nerve_step returns before
            // this) and still without seeing you; a searcher who turned to hunt YOUR wardrobe is
            // a bust coming, never a close call.
            var _apart = !seeing && !(_hidden && _hide_prop != noone && search_wardrobe == _hide_prop);
            if (_apart) {
                var _last = variable_struct_exists(_brush, _key) ? variable_struct_get(_brush, _key) : -100000;
                if (_now - _last >= NERVE_COOLDOWN) {
                    variable_struct_set(_brush, _key, _now);   // global.house.brush, not the person
                    _brushes += 1;
                }
            }
        }
    }
    for (var _b = 0; _b < _brushes; _b++) nerve_close_call(_px, _py);

    // SHAKE-OFF: the eye meter went high and drained low again without the alarm. Not while a
    // searcher hunts your wardrobe: the latch stays armed until it gives up (or busts you).
    // After a slip the meter starts at SLIP_RESUME (above NERVE_SHAKE_HI): that high meter must not
    // arm the latch again, or draining it would pay the slip a second time. The hold ends once the
    // meter is back down at NERVE_SHAKE_LO (no pay) or climbs past SLIP_RESUME (seen again).
    var _hold = variable_struct_exists(global.house, "nerve_slip_hold") && global.house.nerve_slip_hold;
    if (_hold && (global.detect <= NERVE_SHAKE_LO || global.detect > SLIP_RESUME)) {
        global.house.nerve_slip_hold = false;
        _hold = false;
    }
    if (global.detect >= NERVE_SHAKE_HI && !_hold) global.house.nerve_armed = true;
    if (global.house.nerve_armed && global.detect <= NERVE_SHAKE_LO && !_hunted) {
        global.house.nerve_armed = false;
        nerve_close_call(_px, _py);
    }
}

/// One close call at the burglar's box centre (_px, _py): counted (up to NERVE_MAX per house;
/// past the cap nothing happens at all, since nothing is paid), and, at most once per
/// NERVE_POP_GAP frames, a white "CLOSE CALL" popup above the burglar's head,
/// an exhale, a tension dip and a heartbeat cue (scr_audio: a skipped beat while the heart beats,
/// else one soft beat; global.heart_skip counts down NERVE_RELIEF_TIME frames).
function nerve_close_call(_px, _py) {
    var _h = global.house;
    if (_h.nerve >= NERVE_MAX) return;   // capped: no pay, so no popup / exhale / dip / heart skip
    _h.nerve += 1;
    if (global.time_frames - _h.nerve_pop < NERVE_POP_GAP) return;
    _h.nerve_pop = global.time_frames;
    // Above the art, not the 12 px feet mask (the burglar is 46 room px tall on box_y2)
    var _top = _py;
    with (o_player) _top = box_y2() - 46;
    var _pop = instance_create_depth(_px, _top - 20, -14200, o_popup);   // in front of the lighting (o_world25)
    _pop.text = "CLOSE CALL";
    _pop.col = c_white;
    // snd_exhale comes with another 0.8 track; until then the soft sneak step stands in
    var _snd = asset_get_index("snd_exhale");
    if (_snd == -1) _snd = snd_sneak_step;
    sfx(_snd, undefined, undefined, 0.5);
    global.nerve_relief = NERVE_RELIEF_TIME;
    global.heart_skip = NERVE_RELIEF_TIME;
}

/// A slip (slip_step, below): the burglar broke line of sight inside the HEY! window. It is a close
/// call: counted and paid like nerve_close_call (up to NERVE_MAX per house, house_rate pays them),
/// but the "SLIPPED!" popup (white with a red tint) shows even past the cap, with no pay then.
/// The eye meter is left at SLIP_RESUME, above NERVE_SHAKE_HI, so the shake-off latch is disarmed
/// and held (global.house.nerve_slip_hold, see nerve_step): draining from there pays nothing more.
/// _px, _py: the burglar's box centre.
function nerve_slip(_px, _py) {
    if (!house_active()) return;
    var _h = global.house;
    if (!variable_struct_exists(_h, "nerve")) return;   // an old house struct
    _h.nerve_armed = false;
    _h.nerve_slip_hold = true;
    if (_h.nerve < NERVE_MAX) _h.nerve += 1;   // paid like any close call (house_rate counts nerve)
    _h.nerve_pop = global.time_frames;         // a CLOSE CALL right after waits NERVE_POP_GAP frames
    // Above the art, not the 12 px feet mask (the burglar is 46 room px tall on box_y2)
    var _top = _py;
    with (o_player) _top = box_y2() - 46;
    var _pop = instance_create_depth(_px, _top - 20, -14200, o_popup);   // in front of the lighting (o_world25)
    _pop.text = "SLIPPED!";
    _pop.col = merge_colour(c_white, STEALTH_RED, 0.35);
    var _snd = asset_get_index("snd_exhale");
    if (_snd == -1) _snd = snd_sneak_step;
    sfx(_snd, undefined, undefined, 0.5);
    global.nerve_relief = NERVE_RELIEF_TIME;
    global.heart_skip = NERVE_RELIEF_TIME;
}


// ============================================================== the HEY! slip window (0.9)
// The first time per house that a PERSON fills the eye meter, the bust waits SLIP_WINDOW frames
// (0.6 s; SLIP_WINDOW_GENTLE on a gentle first night, map_gentle_run in scr_map). The watcher
// freezes where they stand (o_npc25 Step: slip_holds) with a red "!!" over their head (o_stealth25
// Draw), the screen edge glows red (o_stealth25 Draw GUI), a sharp sting plays and the heart
// races (audio_heartbeat, scr_audio); lock picking stops so the burglar can move. Out of every
// sight line (nobody and no camera sees you; a wardrobe counts, unless anyone - the frozen watcher
// or another person - saw you climb in: slip_hide_was_seen) for SLIP_CLEAR frames in a row inside the window: SLIPPED! - the eye meter
// drops to SLIP_RESUME, the watcher starts a sight search where they lost you and it is a close
// call (nerve_slip). Still seen when the window runs out: BUSTED, as before.
// No slip: a second full meter in the same house (global.house.slip_used), a security camera
// (it fills the meter, or it sees you on the frame a person fills it), or the alarm ringing.
// Touch, hiding and police busts are other stealth_bust calls and never slip.
// State: global.slip_t (frames left, 0 = no window), global.slip_clear (frames out of sight in a
// row), global.slip_who (the frozen watcher, an o_npc25 or noone), global.slip_watch (the
// bust_watch of the frame the window opened, for the debrief). slip_reset() makes them.
// tools/slip_sim.py is a Python copy of these rules.

#macro SLIP_WINDOW        36    // frames (0.6 s) to break line of sight once the meter is full
#macro SLIP_WINDOW_GENTLE 54    // the same on a gentle first night (map_gentle_run)
#macro SLIP_CLEAR         6     // frames in a row out of every sight line that count as a slip
#macro SLIP_RESUME        0.8   // the eye meter right after a slip

/// No slip window open. Run by house_start (and by slip_step if the globals are missing).
function slip_reset() {
    global.slip_t = 0;
    global.slip_clear = 0;
    global.slip_who = noone;
    global.slip_watch = undefined;
}

/// True while a slip window is open (and the run is still on).
function slip_open() {
    if (!variable_global_exists("slip_t")) return false;
    if (global.slip_t <= 0) return false;
    return !stealth_paused();
}

/// True while the person _id is the frozen watcher of an open slip window (o_npc25 Step).
function slip_holds(_id) {
    return slip_open() && global.slip_who == _id;
}

/// Is the HEY! slip still there to use in this house? (the SLIP pip on the HUD)
function slip_available() {
    if (!house_active()) return false;
    if (!variable_struct_exists(global.house, "slip_used")) return false;
    return !global.house.slip_used;
}

/// Run by o_stealth25 every End Step, after the eye meter moved (in place of the old
/// "full meter = BUSTED"): opens, runs and closes the slip window (see above), and busts
/// the burglar the way it always did when no slip applies.
function slip_step() {
    if (!variable_global_exists("slip_t")) slip_reset();
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }

    // a) The window is open: out of every sight line for SLIP_CLEAR frames in a row, or busted.
    if (global.slip_t > 0) {
        global.detect = 1;
        var _seen = security_camera_sees_player();   // cameras still count as sight lines
        with (o_npc25) {
            if (seeing) _seen = true;   // nobody can see a burglar hiding in a wardrobe
        }
        // ... unless anyone saw them climb in (player_hide set that person's search_wardrobe):
        // that is no slip (they would open the wardrobe later anyway), so it stays "in sight".
        if (slip_hide_was_seen()) _seen = true;
        if (_seen) {
            global.slip_clear = 0;
        } else {
            global.slip_clear += 1;
        }
        if (global.slip_clear >= SLIP_CLEAR) {
            slip_escape(_px, _py);
            return;
        }
        global.slip_t -= 1;
        if (global.slip_t <= 0) {
            global.slip_t = 0;
            global.slip_who = noone;
            slip_bust(true);   // stayed in sight: BUSTED
        }
        return;
    }

    // b) The meter just filled: open the window if a slip applies, else BUSTED as always.
    if (global.detect < 1) return;
    if (slip_can_open()) {
        slip_start(_px, _py);
    } else {
        slip_bust(false);
    }
}

/// Can a full eye meter open the slip window right now? Only once per house, never while the
/// alarm rings, and only when a PERSON filled it with no security camera on the burglar.
function slip_can_open() {
    if (!slip_available()) return false;
    if (global.alarm_on) return false;
    var _w = variable_global_exists("bust_watch") ? global.bust_watch : undefined;
    if (!is_struct(_w)) return false;
    if (_w.who == "camera") return false;
    if (security_camera_sees_player()) return false;
    return true;
}

/// Opens the slip window (the burglar's box centre _px, _py): the house's slip is used up, the
/// quickest person watching freezes (slip_holds), a sharp sting, a red jolt and a heartbeat at once.
function slip_start(_px, _py) {
    global.house.slip_used = true;
    global.slip_t = map_gentle_run() ? SLIP_WINDOW_GENTLE : SLIP_WINDOW;
    global.slip_clear = 0;
    global.slip_watch = global.bust_watch;   // for the debrief if this ends in BUSTED
    // The watcher: the person who sees the burglar quickest this frame (bust_watch only has text)
    var _best = noone;
    var _rate = 0;
    with (o_npc25) {
        if (see_rate > _rate) {
            _rate = see_rate;
            _best = id;
        }
    }
    global.slip_who = _best;
    global.detect = 1;
    sfx(snd_alert, _px, _py, 1, 1.3);
    juice_hit(0.4, _px, _py, 0, 0.25, STEALTH_RED);   // no hitstop: every frame of the window counts
    global.heart_t = 0;   // a heartbeat at once (audio_heartbeat races while the window is open)
    // Lock picking stops (the pick is lost, as on Q): the burglar must be free to move at once,
    // and the panel would cover the burglar and the frozen watcher.
    with (o_lockpick) instance_destroy();
}

/// True while ANY person saw the burglar climb into the wardrobe they are hiding in now
/// (player_hide sets search_wardrobe on every person who sees the climb-in, not only the frozen
/// watcher). slip_step counts that as still in sight: climbing in under someone's eyes is no slip,
/// since that person (frozen or not) would search the wardrobe and bust them for hiding anyway.
function slip_hide_was_seen() {
    if (!stealth_player_hidden()) return false;
    var _prop = noone;
    with (o_player) _prop = hide_prop;
    if (_prop == noone) return false;
    var _saw = false;
    with (o_npc25) {
        if (search_wardrobe != noone && search_wardrobe == _prop) _saw = true;
    }
    return _saw;
}

/// The burglar broke line of sight in time: the meter drops to SLIP_RESUME, the frozen watcher
/// searches where they lost the burglar (its look_x / look_y: the last place it saw them, with
/// the orange ghost there) and it counts as a close call (nerve_slip).
function slip_escape(_px, _py) {
    global.detect = SLIP_RESUME;
    global.slip_t = 0;
    global.slip_clear = 0;
    var _who = global.slip_who;
    global.slip_who = noone;
    if (instance_exists(_who)) {
        with (_who) {
            if (stealth_npc_awake()) {
                stealth_search_start(look_x, look_y, "sight");
                ghost_x = look_x;
                ghost_y = look_y;
                ghost_a = 1;
            }
        }
    }
    nerve_slip(_px, _py);
}

/// BUSTED by a full eye meter (cause "spotted"). _ended: true when this bust closes a slip window
/// (the burglar stayed in sight), false for a plain full meter. Notes for the debrief
/// (bust_debrief_lines in scr_game) in global.bust_info.slip: "ended", "used" (the house's slip was
/// already gone) or "", and global.bust_info.slip_secs (how long the window was).
function slip_bust(_ended) {
    // the watcher that filled the meter, not whoever happens to look on the window's last frame
    if (_ended && is_struct(global.slip_watch)) global.bust_watch = global.slip_watch;
    var _used = !slip_available() && house_active();
    var _secs = (map_gentle_run() ? SLIP_WINDOW_GENTLE : SLIP_WINDOW) / game_get_speed(gamespeed_fps);
    var _was = global.busted;
    stealth_bust("Spotted!");   // cause "spotted" (the default)
    if (_was || !global.busted) return;
    if (!variable_global_exists("bust_info") || !is_struct(global.bust_info)) return;
    var _slip = "";
    if (_ended) {
        _slip = "ended";
    } else if (_used) {
        _slip = "used";
    }
    global.bust_info.slip = _slip;
    global.bust_info.slip_secs = _secs;
}


// ============================================================== end screens

/// Run by o_game's end screens (escaped and BUSTED): the run's time and the best time, the
/// reputation earned and the houses robbed, and "NEW BEST!" when a won run beat the best time.
/// Lines are centred on _x; the first one is at _y.
/// Notoriety (0.8): at N1+ a red stamp "NOTORIETY 3  x1.45 payout" (the payout only on a won
/// run) next to "NEW BEST!", and after a win that unlocked a level a gold line under them. The
/// space is tight (escaped: "Press R" at _y + 134; BUSTED: the next-unlock bar's text at
/// _y + 110), so with a stamp or an unlock line the rows move up: reputation _y + 40, stamps
/// _y + 76, unlock line _y + 106. Without them the old layout stays (_y + 44, _y + 92).
function end_screen_stats(_x, _y) {
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _n = notoriety();
    var _unlocked = global.run.notoriety_unlocked;
    var _compact = (_n > 0 || _unlocked > 0);
    var _best = "Best  --";
    if (global.save.best_time > 0) _best = "Best  " + score_time_text(global.save.best_time);
    ui_text(_x, _y, "Time  " + score_time_text(score_run_seconds()) + "      " + _best, 28, c_white, 0.85);
    var _rep = global.run.rep_gain + (global.run.won ? _n : 0);   // run_end adds +N REP to a win
    ui_text(_x, _y + (_compact ? 40 : 44), "Reputation  +" + string(_rep) + "      Houses robbed  "
        + string(global.run.houses), 26, c_white, 0.75);

    // The stamps: NEW BEST (or the level's new best) and the notoriety level, side by side
    var _best_text = "";
    if (global.run.new_best) _best_text = "NEW BEST!";
    else if (_n > 0 && global.run.new_best_level) _best_text = "NEW N" + string(_n) + " BEST!";
    var _best_px = (_compact ? 32 : 40) + 4 * sin(current_time / 150);
    var _stamp = "";
    if (_n > 0) {
        _stamp = "NOTORIETY " + string(_n);
        if (global.run.won) _stamp += "  x" + string_format(notoriety_pay(_n), 1, 2) + " payout";
    }
    var _row_y = _y + (_compact ? 76 : 92);
    var _w1 = (_best_text != "") ? ui_text_width(_best_text, _best_px) : 0;
    var _w2 = (_stamp != "") ? ui_text_width(_stamp, 26) : 0;
    var _gap = (_w1 > 0 && _w2 > 0) ? 40 : 0;
    var _lx = _x - (_w1 + _gap + _w2) * 0.5;   // left edge of the centred pair
    if (_best_text != "") ui_text_shadow(_lx + _w1 * 0.5, _row_y, _best_text, _best_px, HUD_GOLD, 1);
    if (_stamp != "") ui_text_shadow(_lx + _w1 + _gap + _w2 * 0.5, _row_y, _stamp, 26, SCORE_RED, 1);

    if (_unlocked > 0) {
        ui_text_shadow(_x, _y + 106, "Notoriety " + string(_unlocked) + " unlocked! Pick it on the planning board",
            22, HUD_GOLD, 1);
    }
}
