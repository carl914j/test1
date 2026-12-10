/// scr_save - what survives between runs, stored in a small JSON file.
/// The file lives in %LOCALAPPDATA%\test1\ on Windows. Delete it to start over.
#macro SAVE_FILE "save.json"

function save_load() {
    // Defaults. Add a new field here when you add a new upgrade.
    // best_time: the quickest won run in seconds (0 = none yet, see scr_score).
    // vol_master, vol_music, vol_sfx: volumes 0..1 (scr_audio).
    // runs: runs finished so far (run_end); tips_seen: the First Night tips already shown,
    // { tip id: true } (tip_try in scr_game). Tips only show while runs < 3.
    global.save = { stash: 0, rep: 0, up_picks: 0, up_zone: 0, up_cut: 0, best_time: 0,
        vol_master: 1, vol_music: 0.8, vol_sfx: 1, runs: 0, tips_seen: {} };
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
    } catch (_error) {
        show_debug_message("Save file unreadable, starting fresh: " + string(_error));
    }
}

function save_write() {
    var _file = file_text_open_write(SAVE_FILE);
    file_text_write_string(_file, json_stringify(global.save));
    file_text_close(_file);
}