/// scr_audio - sound effects and music.
///
/// The sounds are made by tools/make_sounds.py (run it from the project folder to rebuild them):
/// snd_step, snd_sneak_step, snd_door_creak, snd_pin_click, snd_pin_fail, snd_lock_open, snd_kick,
/// snd_pickup, snd_safe_open, snd_alert ("!"), snd_hmm ("?"), snd_alarm_loop, snd_busted,
/// snd_results, snd_fuse_cut, snd_coin_throw, snd_coin_land, snd_wardrobe_open,
/// snd_wardrobe_close, and the music mus_night.
///
/// How to use:
///   sfx(snd_kick, x, y)    - plays a sound that happens at (x, y) in the room: the further it is
///                            from the burglar, the quieter. Leave out x, y for a sound that is not
///                            in the room (a menu click, the BUSTED sting). Each play gets a tiny
///                            random pitch (0.95 - 1.05), so repeated sounds do not sound robotic.
///   music_play(channel, sound, gain, fade_ms) / music_stop(channel, fade_ms)
///                          - looping music on a named channel ("night" or "alarm"), fading in/out.
///   audio_step()           - run by o_game every Step: decides which music should play now
///                            (night music in the 2.5D rooms and route screens, the siren while
///                            the alarm rings with the music turned down, nothing once you are
///                            busted, have escaped, or the results panel is up).
///
/// Volumes live in the save file (global.save.vol_master, vol_music, vol_sfx, 0..1), so they
/// can be changed later from a menu. The friend's flat rooms play no music.

#macro AUDIO_NEAR          120    // room pixels: closer than this a sound plays at full volume
#macro AUDIO_FAR           700    // room pixels: from here on a sound is as quiet as it gets
#macro AUDIO_FAR_GAIN      0.12   // how loud a far-away sound still is (0..1)
#macro MUSIC_NIGHT_GAIN    0.35   // the night music is quiet background
#macro MUSIC_DUCK          0.3    // while the alarm rings the music drops to this share
#macro MUSIC_ALARM_GAIN    0.45   // the siren
#macro MUSIC_FADE_MS       1200   // default fade in / out time of the music


// ============================================================== volumes

/// The volume setting _name ("vol_master", "vol_music" or "vol_sfx") from the save file,
/// or _default if there is no save loaded yet (or an old save without it).
function audio_volume(_name, _default) {
    if (!variable_global_exists("save")) return _default;
    if (!variable_struct_exists(global.save, _name)) return _default;
    return clamp(variable_struct_get(global.save, _name), 0, 1);
}

/// How loud sound effects play overall (master x sfx volume).
function audio_sfx_volume() {
    return audio_volume("vol_master", 1) * audio_volume("vol_sfx", 1);
}

/// How loud music plays overall (master x music volume).
function audio_music_volume() {
    return audio_volume("vol_master", 1) * audio_volume("vol_music", 0.8);
}


// ============================================================== sound effects

/// Plays the sound effect _snd (a sound asset, or its name as a string, e.g. "snd_kick").
/// _x, _y: where it happens in the room. Its volume falls off with the distance from the burglar
/// (or the middle of the camera when there is no burglar). Leave them out for a sound that is
/// not in the room: full volume. _gain: an extra volume factor (0..1).
/// Returns the playing sound (or -1 if the sound does not exist).
function sfx(_snd, _x = undefined, _y = undefined, _gain = 1) {
    if (is_string(_snd)) _snd = asset_get_index(_snd);
    if (!audio_exists(_snd)) return -1;
    var _vol = _gain * audio_sfx_volume();
    if (!is_undefined(_x) && !is_undefined(_y)) _vol *= audio_distance_gain(_x, _y);
    if (_vol <= 0.01) return -1;
    return audio_play_sound(_snd, 10, false, _vol, 0, random_range(0.95, 1.05));
}

/// 1 for a sound right next to the burglar, falling to AUDIO_FAR_GAIN at AUDIO_FAR room pixels.
function audio_distance_gain(_x, _y) {
    var _lx = 0;
    var _ly = 0;
    if (instance_exists(o_player)) {
        with (o_player) {
            _lx = box_cx();
            _ly = box_cy();
        }
    } else {
        var _cam = view_camera[0];
        _lx = camera_get_view_x(_cam) + camera_get_view_width(_cam) / 2;
        _ly = camera_get_view_y(_cam) + camera_get_view_height(_cam) / 2;
    }
    var _dist = point_distance(_x, _y, _lx, _ly);
    var _part = clamp((_dist - AUDIO_NEAR) / (AUDIO_FAR - AUDIO_NEAR), 0, 1);
    return lerp(1, AUDIO_FAR_GAIN, _part);
}


// ============================================================== music

/// The music channels: { night: { inst, snd, target }, alarm: {...} }. inst is the playing
/// sound (or -1), snd the sound asset it plays, target the volume it is fading towards.
function audio_channels() {
    if (!variable_global_exists("music") || !is_struct(global.music)) {
        global.music = {
            night: { inst: -1, snd: -1, target: 0 },
            alarm: { inst: -1, snd: -1, target: 0 },
        };
    }
    return global.music;
}

/// Plays the looping sound _snd on _channel ("night" or "alarm"), fading to volume _gain over
/// _fade_ms milliseconds. If it is already playing there, only the volume changes.
function music_play(_channel, _snd, _gain, _fade_ms = MUSIC_FADE_MS) {
    if (!audio_exists(_snd)) return;
    var _ch = variable_struct_get(audio_channels(), _channel);
    var _playing = (_ch.inst != -1 && audio_is_playing(_ch.inst));
    if (_playing && _ch.snd != _snd) {
        audio_stop_sound(_ch.inst);   // a different tune on this channel: swap it
        _playing = false;
    }
    if (!_playing) {
        _ch.inst = audio_play_sound(_snd, 5, true, 0);   // starts silent and fades in
        _ch.snd = _snd;
        _ch.target = -1;   // forces the fade below
    }
    if (_ch.target != _gain) {
        audio_sound_gain(_ch.inst, _gain, _fade_ms);
        _ch.target = _gain;
    }
}

/// Fades _channel out over _fade_ms milliseconds; audio_step stops it once it is silent.
function music_stop(_channel, _fade_ms = MUSIC_FADE_MS) {
    var _ch = variable_struct_get(audio_channels(), _channel);
    if (_ch.inst == -1) return;
    if (!audio_is_playing(_ch.inst)) {
        _ch.inst = -1;
        return;
    }
    if (_ch.target != 0) {
        audio_sound_gain(_ch.inst, 0, _fade_ms);
        _ch.target = 0;
    }
}

/// Stops a channel at once once its fade-out has reached silence.
function music_stop_when_silent(_channel) {
    var _ch = variable_struct_get(audio_channels(), _channel);
    if (_ch.inst == -1 || _ch.target != 0) return;
    if (!audio_is_playing(_ch.inst) || audio_sound_get_gain(_ch.inst) <= 0.001) {
        audio_stop_sound(_ch.inst);
        _ch.inst = -1;
    }
}

/// Should the night music play in this room right now?
/// Yes in the 2.5D rooms (houses and the hideout) and on the route screens (map, shop, den,
/// event); no in the friend's flat rooms, once you are busted or have escaped, and while a
/// house's results panel is up (its jingle plays instead).
function audio_music_wanted() {
    if (!variable_global_exists("busted")) return false;
    if (global.busted || global.escaped) return false;
    if (results_open()) return false;
    if (style25_active()) return true;
    return !house_is_room(room);   // the route screens
}

/// Run by o_game every Step: the night music and the alarm siren follow what is going on.
function audio_step() {
    var _alarm = variable_global_exists("alarm") && global.alarm && !global.busted && !global.escaped
        && !results_open() && style25_active();
    var _music = audio_music_volume();
    if (audio_music_wanted()) {
        var _gain = MUSIC_NIGHT_GAIN * _music;
        if (_alarm) _gain *= MUSIC_DUCK;   // the siren takes over
        music_play("night", mus_night, _gain);
    } else {
        music_stop("night");
    }
    if (_alarm) {
        music_play("alarm", snd_alarm_loop, MUSIC_ALARM_GAIN * audio_sfx_volume(), 300);
    } else {
        music_stop("alarm", 400);
    }
    music_stop_when_silent("night");
    music_stop_when_silent("alarm");
}
