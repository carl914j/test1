/// scr_save - what survives between runs, stored in a small JSON file.
/// The file lives in %LOCALAPPDATA%\test1\ on Windows. Delete it to start over.
#macro SAVE_FILE "save.json"

function save_load() {
    // Defaults. Add a new field here when you add a new upgrade.
    // best_time: the quickest won run in seconds (0 = none yet, see scr_score).
    // vol_master, vol_music, vol_sfx: volumes 0..1 (scr_audio).
    // runs: runs finished so far (run_end); tips_seen: the First Night tips already shown,
    // { tip id: true } (tip_step in scr_game). Tips only show while runs < TIP_RUNS (scr_game).
    // screen_shake: 0..1, how hard the screen shakes in the houses (0 = off, scr_juice). A setting,
    // not progress: it does not count in the old-save rule below.
    // Notoriety (0.8, scr_run): notoriety_max is the highest level unlocked (one per win at your
    // top level), notoriety_pick the level chosen on the planning board, best_by_notoriety the
    // best won time per level, { "2": seconds }. Progress, but new: an old save never has them,
    // so they are not part of the old-save rule below either.
    global.save = { stash: 0, rep: 0, up_picks: 0, up_zone: 0, up_cut: 0, best_time: 0,
        vol_master: 1, vol_music: 0.8, vol_sfx: 1, runs: 0, tips_seen: {}, screen_shake: 1,
        notoriety_max: 0, notoriety_pick: 0, best_by_notoriety: {} };
    if (!file_exists(SAVE_FILE)) return;
    try {
        // Read and close the file first: if json_parse fails on a broken file, the file is
        // already closed (an open file could stay locked and stop save_write).
        var _file = file_text_open_read(SAVE_FILE);
        var _text = file_text_read_string(_file);
        file_text_close(_file);
        var _data = json_parse(_text);
        // Copy over what the file has, so an old save still gets new default fields.
        var _names = variable_struct_get_names(_data);
        for (var _i = 0; _i < array_length(_names); _i++) {
            variable_struct_set(global.save, _names[_i], variable_struct_get(_data, _names[_i]));
        }
        // A save from before 'runs' existed: a player with progress is not new, so skip the
        // First Night (cottage-only first route, tips, 'Goal:' footer).
        if (!variable_struct_exists(_data, "runs")
            && (global.save.stash > 0 || global.save.rep > 0 || global.save.best_time > 0
                || global.save.up_picks > 0 || global.save.up_zone > 0 || global.save.up_cut > 0)) {
            global.save.runs = TIP_RUNS;
        }
    } catch (_error) {
        show_debug_message("Save file unreadable, starting fresh: " + string(_error));
    }
}

function save_write() {
    var _file = file_text_open_write(SAVE_FILE);
    file_text_write_string(_file, json_stringify(global.save));
    file_text_close(_file);
}