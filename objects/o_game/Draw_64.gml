/// HUD: loot total, bag, level, controls (the timer and the results panel: Draw GUI End).
/// End screen once the exit of the last level is reached, or BUSTED once someone caught you
/// (both played as a short show, the Run Finale: end_show_draw in scr_score).
/// First Night tips just above the control bar (tip_draw in scr_game).
/// The getaway stamp in the middle of the screen while the burglar slips out (getaway_draw, scr_run),
/// with the loot bar stamp kept up, frozen, during it (loot_stamp_draw, scr_juice).
/// Everything here is in HUD pixels: the HUD is always 1920 x 1080.
var _gw = display_get_gui_width();
var _gh = display_get_gui_height();
var _count = array_length(global.inventory);

// Dark corners pull the eye towards the middle of the screen.
draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, _gw, _gh, c_white, 0.5);

draw_set_valign(fa_middle);
draw_set_halign(fa_left);

// --- Loot total and bag (top left). Not in the hideout: o_hideout shows the stash there.
var _in_hideout = (room == hideout);
var _money = money_string(shown_loot);
var _loot_x2 = 106 + ui_text_width(_money, 46) + 26;
if (!_in_hideout) {
    draw_panel(24, 20, _loot_x2, 92, 20, HUD_DARK, 0.82);
    draw_sprite_ext(spr_loot, 2, 68, 56, 0.875, 0.875, 0, c_white, 1);
    ui_text(106, 57, _money, 46 * (1 + 0.18 * pop), HUD_GOLD, 1);
}

// --- Bag: one slot per stolen item, next to the total (always empty in the hideout: run_start empties it)
var _slot = 56;
var _gap = 8;
var _bag_x = _loot_x2 + 16;
// (0.6) while the shadow gem can show (o_stealth25 Draw_64, panel from _cx - 266) stop 12 px short of it
var _bag_lim = (instance_exists(o_stealth25) && room != hideout) ? 278 : 190;
var _max_slots = max(1, floor((_gw * 0.5 - _bag_lim - _bag_x) / (_slot + _gap)));
var _shown = _count;
if (_count > _max_slots) _shown = _max_slots - 1;   // keep one slot for "+3"
for (var _i = 0; _i < _shown; _i++) {
    var _sx = _bag_x + _i * (_slot + _gap);
    draw_panel(_sx, 28, _sx + _slot, 84, 14, HUD_DARK, 0.82);
    draw_sprite_ext(spr_loot, global.inventory[_i].item_icon, _sx + 28, 56, 0.7, 0.7, 0, c_white, 1);
}
if (_shown < _count) {
    var _more_x = _bag_x + _shown * (_slot + _gap);
    draw_panel(_more_x, 28, _more_x + _slot, 84, 14, HUD_DARK, 0.82);
    draw_set_halign(fa_center);
    ui_text(_more_x + 28, 57, "+" + string(_count - _shown), 26, c_white, 0.9);
    draw_set_halign(fa_left);
}

// --- Level (top middle)
var _level = "HEIST " + string(global.run.heists + 1) + "   " + money_string(global.run.cash);


// --- Timer (top right): drawn in Draw GUI End, so it stays on top (see score_draw_timer in scr_score)

// --- Controls (bottom middle): a key cap and what it does for each key
var _keys = ["WASD", "E", "R", "ESC"];
var _acts = ["Move", "Steal", "Restart", "Quit"];
if (style25_active()) {
    // 2.5D rooms: Shift sneaks (see scr_stealth), E also opens doors and hides in wardrobes,
    // F kicks doors in (scr_doors), C throws a coin, Q knocks on a wall (scr_stealth)
    _keys = ["WASD", "SHIFT", "E", "F", "C", "Q", "R", "ESC"];
    _acts = ["Move", "Sneak", "Steal / Open / Hide", "Kick", "Coin", "Knock", "Restart", "Quit"];
}
if (_in_hideout) {
    // The hideout: E uses the planning board (scr_hideout), the front door starts the run
    _keys = ["WASD", "E", "ESC"];
    _acts = ["Move", "Use", "Quit"];
}
var _key_count = array_length(_keys);
var _hint_px = 20;
var _total_w = 0;
for (var _k = 0; _k < _key_count; _k++) {
    _total_w += ui_text_width(_keys[_k], _hint_px) + 20 + 8 + ui_text_width(_acts[_k], _hint_px);
    if (_k < _key_count - 1) _total_w += 34;
}
var _hx = _gw * 0.5 - _total_w * 0.5;
var _hy = _gh - 46;
draw_panel(_hx - 22, _hy - 24, _hx + _total_w + 22, _hy + 24, 16, HUD_DARK, 0.7);
for (var _k = 0; _k < _key_count; _k++) {
    var _cap_w = ui_text_width(_keys[_k], _hint_px) + 20;
    draw_panel(_hx, _hy - 15, _hx + _cap_w, _hy + 15, 7, c_white, 0.92);
    draw_set_halign(fa_center);
    ui_text(_hx + _cap_w * 0.5, _hy + 1, _keys[_k], _hint_px, HUD_DARK, 1);
    draw_set_halign(fa_left);
    ui_text(_hx + _cap_w + 8, _hy + 1, _acts[_k], _hint_px, c_white, 0.85);
    _hx += _cap_w + 8 + ui_text_width(_acts[_k], _hint_px) + 34;
}

// --- Room name, shown for a moment when a level starts ("THE COTTAGE", see house_title in scr_score)
// (Not while the alarm rings: the ALARM panel is drawn in the same place.)
var _alarm_on = variable_global_exists("alarm_on") && global.alarm_on;
if (banner_t > 0 && !global.escaped && !global.busted && !results_open() && !_alarm_on && !getaway_active()) {
    draw_set_halign(fa_center);
    ui_text_shadow(_gw * 0.5, 170, string_upper(house_title(room)), 64, c_white, clamp(banner_t / 40, 0, 1));
    // The house's twists from the route map, under its name, one line each ("Power cut", see
    // scr_map): a bane in red, a boon in gold.
    if (variable_global_exists("house_mods") && house_is_room(room)) {
        for (var _m = 0; _m < array_length(global.house_mods); _m++) {
            var _mod = global.house_mods[_m];
            var _mod_col = map_mod_is_bane(_mod) ? TWIST_BANE_COLOUR : HUD_GOLD;
            ui_text_shadow(_gw * 0.5, 232 + _m * 40, map_mod_title(_mod) + ": " + map_mod_text(_mod),
                30, _mod_col, clamp(banner_t / 40, 0, 1));
        }
    }
}

// --- First Night tip (only in the first runs, in a 2.5D house that is going on: tip_draw in scr_game)
tip_draw();
draw_set_valign(fa_middle);

// --- The getaway stamp ("CLEAN GETAWAY", "BY A HAIR  0.8 s" ...) while the burglar slips out
//     of the exit (getaway_draw in scr_run)
getaway_draw();
// ... and a loot-bar stamp that was up at the touch (HOUSE CLEARED / BIG SCORE - GET OUT) stays
// on screen, frozen, while the rest of the stealth HUD is hidden (stealth_paused, o_stealth25)
if (getaway_active() && variable_global_exists("loot_bar") && is_struct(global.loot_bar)) {
    loot_stamp_draw(global.loot_bar, 1);
}
draw_set_valign(fa_middle);

// --- End screen: the Run Finale (1.1) plays the ESCAPED screen as a show (end_show_draw in
//     scr_score): the loot rows slide in, the trophy trail stamps down, TOTAL (and BANKED at
//     N1+) counts up, NEW BEST! falls last.
if (global.escaped) {
    end_show_draw("escaped");
}

// --- BUSTED screen: someone caught you (scr_stealth). The run is over.
// Under the reason: the trophy trail, the money you keep counting down to 25%, then what
// caught you and what would have worked better (bust_debrief_lines) and how close the next
// upgrade in the hideout is (bust_draw_unlock), fading in (end_show_draw in scr_score).
if (global.busted) {
    end_show_draw("busted");
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
draw_set_alpha(1);
draw_set_font(-1);
