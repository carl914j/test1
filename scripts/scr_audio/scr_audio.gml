/// scr_audio - sound effects and music.
///
/// The sounds are made by tools/make_sounds.py (run it from the project folder to rebuild them):
/// snd_step, snd_sneak_step, snd_door_creak, snd_pin_click, snd_pin_fail, snd_lock_open, snd_kick,
/// snd_pickup, snd_safe_open, snd_alert ("!"), snd_hmm ("?"), snd_alarm_loop, snd_busted,
/// snd_results, snd_fuse_cut, snd_coin_throw, snd_coin_land, snd_wardrobe_open,
/// snd_wardrobe_close, snd_heartbeat, snd_board_creak (a creaky floorboard, 1.0), and the music
/// mus_night with its tension layer mus_tense.
///
/// How to use:
///   sfx(snd_kick, x, y)    - plays a sound that happens at (x, y) in the room: the further it is
///                            from the burglar, the quieter. Leave out x, y for a sound that is not
///                            in the room (a menu click, the BUSTED sting). Each play gets a tiny
///                            random pitch (0.95 - 1.05), so repeated sounds do not sound robotic.
///   music_play(channel, sound, gain, fade_ms) / music_stop(channel, fade_ms)
///                          - looping music on a named channel ("night" or "siren"), fading in/out.
///   audio_step()           - run by o_game every Step: decides which music should play now
///                            (night music in the 2.5D rooms and route screens, the siren while
///                            the alarm rings with the music turned down, nothing once you are
///                            busted, have escaped, or the results panel is up).
///                            In a house it also mixes in the tension layer (mus_tense, a
///                            second loop in step with the night music) as global.tension
///                            rises (audio_tension), and a heartbeat once the eye meter
///                            passes HEART_START (audio_heartbeat).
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
#macro MUSIC_TENSE_GAIN    0.4    // the tension layer at full tension
#macro TENSION_SMOOTH      0.03   // how quickly global.tension follows what is going on (share per step)
#macro HEART_START         0.55   // the heartbeat starts once the eye meter is fuller than this
#macro HEART_SLOW          50     // frames between beats just above HEART_START
#macro HEART_FAST          22     // frames between beats with the eye meter (nearly) full
#macro HEART_GAIN_MIN      0.5    // heartbeat volume just above HEART_START
#macro HEART_GAIN_MAX      0.9    // heartbeat volume with the eye meter (nearly) full
#macro HEART_PULSE         8      // frames the alarm's red screen edge stays full after a beat (global.heart_pulse)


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
/// _pitch: a fixed pitch (1 = normal, e.g. 1.3 a bit higher); leave it out for the usual tiny
/// random pitch (0.95 - 1.05). The results panel's rising tally ticks use it (scr_score).
/// Returns the playing sound (or -1 if the sound does not exist).
function sfx(_snd, _x = undefined, _y = undefined, _gain = 1, _pitch = undefined) {
    if (is_string(_snd)) _snd = asset_get_index(_snd);
    if (!audio_exists(_snd)) return -1;
    var _vol = _gain * audio_sfx_volume();
    if (!is_undefined(_x) && !is_undefined(_y)) _vol *= audio_distance_gain(_x, _y);
    if (_vol <= 0.01) return -1;
    if (is_undefined(_pitch)) _pitch = random_range(0.95, 1.05);
    return audio_play_sound(_snd, 10, false, _vol, 0, _pitch);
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

/// The music channels: { night: { inst, snd, target }, tense: {...}, siren: {...} (the alarm loop) }. inst is the playing
/// sound (or -1), snd the sound asset it plays, target the volume it is fading towards.
function audio_channels() {
    if (!variable_global_exists("music") || !is_struct(global.music)) {
        global.music = {
            night: { inst: -1, snd: -1, target: 0 },
            tense: { inst: -1, snd: -1, target: 0 },
            siren: { inst: -1, snd: -1, target: 0 },   // the alarm loop (not `alarm`: a GameMaker built-in name)
        };
    }
    return global.music;
}

/// Plays the looping sound _snd on _channel ("night" or "siren"), fading to volume _gain over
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
/// event); no in the friend's flat rooms, once you are busted or have escaped, during the
/// getaway beat (silence, then a door slam) and while a house's results panel is up (its jingle
/// plays instead).
function audio_music_wanted() {
    if (!variable_global_exists("busted")) return false;
    if (global.busted || global.escaped) return false;
    if (results_open()) return false;
    if (getaway_active()) return false;   // the getaway beat: the music fades out (scr_run)
    if (style25_active()) return true;
    return !house_is_room(room);   // the route screens
}

/// Can the tension layer and the heartbeat play right now? Only in a 2.5D house (not the hideout)
/// while people can still catch you (not busted, escaped, or with the results panel up).
function audio_tension_allowed() {
    if (!house_active()) return false;
    if (!style25_active()) return false;
    if (room == hideout) return false;
    return !stealth_paused();
}

/// How tense it is right now, 0..1 (global.tension), smoothed so the music swells and settles
/// slowly. It aims at the biggest of: the eye meter x 1.4, 0.55 while anyone searches, 0.35 while
/// anyone's "?" is more than half full, 1 while the alarm rings or the HEY! slip window is open
/// (slip_open in scr_score). 0 outside a house.
/// Right after a close call (nerve_close_call in scr_score) the aim dips by up to NERVE_RELIEF,
/// fading over NERVE_RELIEF_TIME frames (global.nerve_relief counts them down).
function audio_tension() {
    if (!variable_global_exists("tension")) global.tension = 0;
    if (!variable_global_exists("nerve_relief")) global.nerve_relief = 0;
    if (!audio_tension_allowed()) {
        global.tension = 0;
        global.nerve_relief = 0;
        return 0;
    }
    var _target = global.detect * 1.4;
    var _searching = false;
    var _hearing = false;
    with (o_npc25) {
        if (search != "") _searching = true;
        if (heard > 0.5) _hearing = true;
    }
    if (_searching) _target = max(_target, 0.55);
    if (_hearing) _target = max(_target, 0.35);
    if (slip_open()) _target = 1;   // the HEY! slip window: everything on edge (slip_step, scr_score)
    if (global.alarm_on) {
        _target = 1;
        global.nerve_relief = 0;   // the alarm cancels a close call's breath out still in progress
    }
    // a close call: a short breath out (never during the alarm: nerve_step skips it, and the
    // alarm line above cancels a dip that was still fading when the alarm started)
    if (global.nerve_relief > 0) {
        _target -= NERVE_RELIEF * (global.nerve_relief / NERVE_RELIEF_TIME);
        global.nerve_relief -= 1;
    }
    _target = clamp(_target, 0, 1);
    global.tension += (_target - global.tension) * TENSION_SMOOTH;
    return global.tension;
}

/// Run by audio_step: a heartbeat once the eye meter passes HEART_START, quicker and louder the
/// fuller it gets (HEART_SLOW -> HEART_FAST frames between beats). global.heart_t counts down to
/// the next beat; below the threshold it stays 0, so the first beat comes at once.
/// After a close call, global.heart_skip (set to NERVE_RELIEF_TIME by nerve_close_call in
/// scr_score) counts down to 0 and never lingers longer than that:
///   - while the heart beats, its next beat is skipped once (the heart misses a beat);
///   - while it does not beat (the eye meter is low, e.g. after a shake-off), one soft beat
///     plays on the frame the close call lands, then silence: "ba-dum ... nothing".
/// While the HEY! slip window is open (slip_open in scr_score) it races at HEART_FAST, HEART_GAIN_MAX.
/// The final seconds (1.0): a "force" also makes it beat, whatever the eye meter says - 1 while
/// the alarm rings (racing at HEART_FAST, HEART_GAIN_MAX), or global.breath_heart (0..1, written
/// by the wardrobe hiding feature while someone listens at your wardrobe; only read here).
/// Every beat that plays sets global.heart_pulse to HEART_PULSE; it counts down every step
/// (the alarm's red screen edge pulses with it: security_draw_alarm_tint in scr_security).
function audio_heartbeat() {
    if (!variable_global_exists("heart_t")) global.heart_t = 0;
    if (!variable_global_exists("heart_skip")) global.heart_skip = 0;
    if (!variable_global_exists("heart_pulse")) global.heart_pulse = 0;
    global.heart_pulse = max(0, global.heart_pulse - 1);
    if (is_bool(global.heart_skip)) {
        // an old true / false flag: treat it like the countdown
        if (global.heart_skip) global.heart_skip = NERVE_RELIEF_TIME; else global.heart_skip = 0;
    }
    if (!audio_tension_allowed()) {
        global.heart_t = 0;
        global.heart_skip = 0;
        return;
    }
    // The force: the alarm ringing (the same test as _alarm in audio_step: audio_tension_allowed
    // above already rules out busted, escaped, the results panel, the getaway beat and the
    // flat rooms), or someone listening at the wardrobe you hide in.
    var _force = 0;
    if (global.alarm_on) _force = 1;
    // (read by name: the hiding feature writes it, and it may not exist yet in this build)
    if (variable_global_exists("breath_heart")) _force = max(_force, variable_global_get("breath_heart"));
    if (global.detect <= HEART_START && _force <= 0) {
        global.heart_t = 0;
        // not beating: one soft beat on the frame the close call lands, then silence
        if (global.heart_skip >= NERVE_RELIEF_TIME) {
            sfx(snd_heartbeat, undefined, undefined, HEART_GAIN_MIN * 0.6);
            global.heart_pulse = HEART_PULSE;
        }
        global.heart_skip = max(0, global.heart_skip - 1);
        return;
    }
    var _k = clamp((global.detect - HEART_START) / 0.4, 0, 1);
    _k = max(_k, _force);
    if (slip_open()) _k = 1;   // the HEY! slip window: HEART_FAST at HEART_GAIN_MAX (slip_step, scr_score)
    global.heart_t -= 1;
    if (global.heart_t <= 0) {
        if (global.heart_skip > 0) {
            global.heart_skip = 0;   // this beat is missed; the next one comes on time
        } else {
            sfx(snd_heartbeat, undefined, undefined, lerp(HEART_GAIN_MIN, HEART_GAIN_MAX, _k));
            global.heart_pulse = HEART_PULSE;
        }
        global.heart_t = round(lerp(HEART_SLOW, HEART_FAST, _k));
    } else {
        global.heart_skip = max(0, global.heart_skip - 1);
    }
}

/// Run by o_game every Step: the night music (with its tension layer), the alarm siren and the
/// heartbeat follow what is going on.
function audio_step() {
    // (Not during the getaway beat: heist_getaway_begin cut the siren dead, it must not start again.)
    var _alarm = variable_global_exists("alarm_on") && global.alarm_on && !global.busted && !global.escaped
        && !results_open() && !getaway_active() && style25_active();
    var _music = audio_music_volume();
    var _tension = audio_tension();
    if (audio_music_wanted()) {
        var _gain = MUSIC_NIGHT_GAIN * _music * (1 - 0.4 * _tension);
        var _tense_gain = MUSIC_TENSE_GAIN * _tension * _music;
        if (_alarm) {
            _gain *= MUSIC_DUCK;   // the siren takes over the night music...
            _tense_gain = MUSIC_TENSE_GAIN * _music;          // ...while the tension layer plays in full
        }
        // Volumes in steps of 0.005, so the fades are not restarted every single step.
        music_play("night", mus_night, round(_gain * 200) / 200);
        var _channels = audio_channels();
        var _tense_new = (_channels.tense.inst == -1 || !audio_is_playing(_channels.tense.inst));
        music_play("tense", mus_tense, round(_tense_gain * 200) / 200);
        // Started just now: jump to where the night music is, so the two loops stay in step.
        var _night_on = (_channels.night.inst != -1 && audio_is_playing(_channels.night.inst));
        if (_tense_new && _channels.tense.inst != -1 && _night_on) {
            audio_sound_set_track_position(_channels.tense.inst, audio_sound_get_track_position(_channels.night.inst));
        }
    } else {
        music_stop("night");
        music_stop("tense");
        music_stop_when_silent("tense");   // only here: while wanted it plays on silently (in step)
    }
    var _siren = audio_channels().siren;
    var _siren_on = false;
    if (_alarm) {
        music_play("siren", snd_alarm_loop, MUSIC_ALARM_GAIN * audio_sfx_volume(), 300);
        // The final seconds: the siren climbs from pitch 1 at ALARM_SIREN_RAMP s left to
        // ALARM_SIREN_PITCH at 0 (scr_security). Set every step, so a restarted siren never
        // keeps an old pitch.
        _siren_on = (_siren.inst != -1 && audio_is_playing(_siren.inst));
        if (_siren_on) {
            var _ramp = clamp((ALARM_SIREN_RAMP - global.alarm_timer) / ALARM_SIREN_RAMP, 0, 1);
            audio_sound_pitch(_siren.inst, lerp(1, ALARM_SIREN_PITCH, _ramp));
        }
    } else {
        // Not ringing: back to the normal pitch while it fades out
        _siren_on = (_siren.inst != -1 && audio_is_playing(_siren.inst));
        if (_siren_on) audio_sound_pitch(_siren.inst, 1);
        music_stop("siren", 400);
    }
    music_stop_when_silent("night");
    music_stop_when_silent("siren");
    audio_heartbeat();
}
