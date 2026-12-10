"""Makes every sound effect and the music of House Heist, from code (no recordings needed).

    python3 tools/make_sounds.py          # run from the project folder (the one with test1.yyp)

Writes small 16-bit mono WAV files (44.1 kHz) to sounds/<name>/<name>.wav and registers each one
as a GameMaker sound asset (sounds/<name>/<name>.yy, test1.yyp, the 'Sounds' folder) with
tools/gmyy.py's new_sound(). Run it again after changing a sound: it overwrites them all.
GameMaker should be closed (or reload the project afterwards).

Every sound is built from a few simple pieces: sine waves (tones), noise (thuds, clanks, hiss),
envelopes (how the loudness rises and falls) and a simple low-pass filter (makes noise softer).
A random generator with a fixed seed makes the noise, so every run gives the same files.
The scripts/scr_audio GML script plays them (sfx(), music_play()).
"""
import os, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gmyy import new_sound

RATE = 44100
RNG = np.random.default_rng(1234)


# ============================================================== building blocks

def seconds(n):
    """Sample times for n seconds."""
    return np.arange(int(n * RATE)) / RATE


def tone(freq, length, kind='sine'):
    """A tone. freq can be a number or an array (a sweep, one value per sample)."""
    t = seconds(length)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    if kind == 'sine':
        return np.sin(phase)
    if kind == 'tri':
        return 2 / np.pi * np.arcsin(np.sin(phase))
    if kind == 'square':   # soft square: a few odd harmonics only
        return np.sin(phase) + np.sin(3 * phase) / 3 + np.sin(5 * phase) / 5
    raise ValueError(kind)


def noise(length):
    return RNG.uniform(-1, 1, int(length * RATE))


def noise_seeded(length, seed):
    """Noise from its own fixed seed: a sound made with it never changes the noise of the others
    (they all share RNG, in the order of SOUNDS)."""
    return np.random.default_rng(seed).uniform(-1, 1, int(length * RATE))


def lowpass(x, cutoff):
    """One-pole low-pass filter: removes the hiss above `cutoff` Hz (softer, duller sound)."""
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def env(length, attack, decay_rate):
    """Quick rise over `attack` seconds, then an exponential fall (decay_rate per second)."""
    t = seconds(length)
    e = np.exp(-t * decay_rate)
    if attack > 0:
        e *= np.clip(t / attack, 0, 1)
    return e


def fade_out(x, length):
    n = min(len(x), int(length * RATE))
    x = x.copy()
    x[len(x) - n:] *= np.linspace(1, 0, n)
    return x


def place(buf, x, at):
    """Adds sound x into buf starting at `at` seconds (cut at the end of buf)."""
    i = int(at * RATE)
    n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i:i + n] += x[:n]
    return buf


def pad_to(x, length):
    out = np.zeros(int(length * RATE))
    return place(out, x, 0)


def bell(freq, length, decay=6.0, bright=0.5):
    """A soft chime: a sine with a quieter overtone, fast attack, ringing decay."""
    e = env(length, 0.004, decay)
    return e * (tone(freq, length) + bright * 0.4 * tone(freq * 2.01, length) * env(length, 0, decay * 1.8)
                + bright * 0.15 * tone(freq * 3.0, length) * env(length, 0, decay * 3))


def note(name):
    """'A4' -> frequency in Hz."""
    names = {'C': -9, 'C#': -8, 'D': -7, 'D#': -6, 'E': -5, 'F': -4, 'F#': -3, 'G': -2, 'G#': -1, 'A': 0, 'A#': 1, 'B': 2}
    octave = int(name[-1])
    return 440.0 * 2 ** ((names[name[:-1]] + 12 * (octave - 4)) / 12)


def normalise(x, peak):
    m = np.max(np.abs(x))
    return x if m == 0 else x * (peak / m)


def write_wav(path, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype('<i2').tobytes()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


# ============================================================== the sounds

def snd_step():
    """Footstep: a soft, low thud on a wooden floor."""
    L = 0.14
    body = lowpass(noise(L), 500) * env(L, 0.003, 38) * 4
    knock = tone(np.linspace(140, 80, int(L * RATE)), L) * env(L, 0.002, 45) * 0.6
    return normalise(body + knock, 0.55)


def snd_sneak_step():
    """Sneaking step: the same, much quieter and duller (only you can hear it)."""
    L = 0.12
    x = lowpass(noise(L), 280) * env(L, 0.01, 40) * 4
    return normalise(x, 0.22)


def snd_door_creak():
    """A door creaking open: a wobbly, rising squeak with some wood noise."""
    L = 0.75
    t = seconds(L)
    f = 380 + 160 * t / L + 30 * np.sin(2 * np.pi * 7 * t) + 15 * np.sin(2 * np.pi * 23 * t)
    sq = tone(f, L, 'tri') * 0.6 + tone(f * 2, L) * 0.2
    grain = (RNG.uniform(0, 1, len(t)) < 0.02) * RNG.uniform(-1, 1, len(t))   # little cracks in the wood
    shape = np.clip(t / 0.08, 0, 1) * np.clip((L - t) / 0.25, 0, 1)
    x = lowpass(sq * shape + lowpass(grain, 2000) * 2 * shape, 3000)
    return normalise(x, 0.45)


def snd_pin_click():
    """A lock pin setting: a tiny bright click."""
    L = 0.06
    x = highpass(noise(L), 2500) * env(L, 0.0005, 160) + tone(3200, L) * env(L, 0, 120) * 0.4
    return normalise(x, 0.5)


def snd_pin_fail():
    """A pick snapping: a metallic clank."""
    L = 0.3
    partials = [620, 1340, 2210, 3170]
    x = sum(tone(f, L) * env(L, 0.001, 14 + 6 * i) / (i + 1) for i, f in enumerate(partials))
    x += highpass(noise(L), 1500) * env(L, 0.0005, 60) * 0.8
    return normalise(x, 0.6)


def snd_lock_open():
    """A lock giving way: two clicks and a low clunk."""
    L = 0.4
    buf = np.zeros(int(L * RATE))
    place(buf, snd_pin_click(), 0.0)
    place(buf, snd_pin_click() * 0.8, 0.07)
    clunk = lowpass(noise(0.25), 700) * env(0.25, 0.002, 22) * 3 + tone(110, 0.25) * env(0.25, 0.002, 18)
    place(buf, clunk, 0.13)
    return normalise(buf, 0.6)


def snd_kick():
    """A door kicked in: a big bang with a crack of wood."""
    L = 0.7
    boom = tone(np.linspace(110, 45, int(L * RATE)), L) * env(L, 0.002, 7)
    crack = highpass(noise(L), 900) * env(L, 0.0005, 25)
    thud = lowpass(noise(L), 400) * env(L, 0.001, 12) * 3
    return normalise(boom + crack * 0.8 + thud, 0.9)


def snd_pickup():
    """Stealing something: a quick two-note coin chime."""
    L = 0.5
    buf = np.zeros(int(L * RATE))
    place(buf, bell(note('E6'), 0.4, 9), 0)
    place(buf, bell(note('B6'), 0.42, 8), 0.07)
    return normalise(buf, 0.5)


def snd_safe_open():
    """The safe door swinging open: a heavy clunk and a low metal groan."""
    L = 1.0
    t = seconds(L)
    clunk = lowpass(noise(L), 600) * env(L, 0.001, 20) * 3 + tone(70, L) * env(L, 0.002, 10)
    groan = tone(140 + 30 * t, L, 'tri') * np.clip((t - 0.1) / 0.2, 0, 1) * np.clip((L - t) / 0.4, 0, 1) * 0.35
    shine = bell(note('A5'), L, 3, 0.8) * 0.25
    return normalise(clunk + lowpass(groan, 900) + place(np.zeros(len(t)), shine, 0.25), 0.7)


def snd_alert():
    """'!' - someone spotted you: a short, sharp rising sting."""
    L = 0.45
    buf = np.zeros(int(L * RATE))
    for i, n in enumerate(['E5', 'B5']):
        x = tone(note(n), 0.3, 'square') * env(0.3, 0.003, 10)
        place(buf, lowpass(x, 4000), i * 0.07)
    return normalise(buf, 0.55)


def snd_hmm():
    """'?' - someone heard something: a soft questioning two-note 'hmm?' going up."""
    L = 0.55
    t = seconds(L)
    f = np.where(t < 0.22, note('D4'), note('A4')) * (1 + 0.01 * np.sin(2 * np.pi * 5 * t))
    x = tone(f, L, 'tri') * np.clip(t / 0.03, 0, 1) * np.exp(-t * 3.5)
    x = fade_out(lowpass(x, 1200), 0.1)
    return normalise(x, 0.4)


def snd_alarm_loop():
    """The alarm: a two-second siren that loops without a click (a whole number of cycles)."""
    L = 2.0
    # Made three times over and the middle copy kept, so the filter has settled at both ends.
    t = seconds(3 * L)
    f = 760 + 260 * np.sin(2 * np.pi * t / 1.0 - np.pi / 2)   # up and down once per second
    x = lowpass(tone(f, 3 * L, 'square'), 3500)
    n = int(L * RATE)
    return normalise(x[n:2 * n], 0.45)


def snd_busted():
    """BUSTED: a falling, sad brass-like sting."""
    L = 1.6
    buf = np.zeros(int(L * RATE))
    for i, n in enumerate(['G4', 'F#4', 'F4']):
        ln = 0.35 if i < 2 else 1.0
        x = lowpass(tone(note(n), ln, 'square'), 1800) * env(ln, 0.02, 2.5 if i == 2 else 5)
        place(buf, x, i * 0.3)
    return normalise(fade_out(buf, 0.3), 0.6)


def snd_results():
    """The results panel opens: a short cash-drawer "ching" (about 0.4 s), over before the first
    badge stamp lands. A quick metal rattle (its own noise, so the other sounds stay the same)
    and two bright bell notes."""
    L = 0.4
    buf = np.zeros(int(L * RATE))
    rattle = highpass(noise_seeded(0.08, 71), 3000) * env(0.08, 0.001, 50) * 0.5
    place(buf, rattle, 0)
    place(buf, bell(note('E6'), 0.36, 9, 0.9), 0.03)
    place(buf, bell(note('A6'), 0.33, 10, 0.9) * 0.9, 0.07)
    return normalise(fade_out(buf, 0.06), 0.55)


def snd_fuse_cut():
    """Cutting the power: an electric zap that dies down."""
    L = 0.6
    t = seconds(L)
    buzz = tone(np.linspace(240, 60, len(t)), L, 'square') * env(L, 0.001, 6)
    crackle = highpass(noise(L), 2000) * (RNG.uniform(0, 1, len(t)) < 0.3) * env(L, 0.001, 9)
    return normalise(buzz * 0.6 + crackle, 0.6)


def snd_coin_throw():
    """Throwing a coin: a quick flick and a whoosh."""
    L = 0.25
    t = seconds(L)
    whoosh = lowpass(noise(L), 1200) * np.sin(np.pi * t / L) ** 2
    flick = bell(note('A6'), L, 30) * 0.3
    return normalise(whoosh + flick, 0.35)


def snd_coin_land():
    """A coin landing on the floor: a few bright bounces."""
    L = 0.8
    buf = np.zeros(int(L * RATE))
    for i, (at, loud) in enumerate([(0, 1), (0.16, 0.6), (0.27, 0.4), (0.34, 0.25), (0.39, 0.15)]):
        place(buf, bell(note('E7') * (1 + 0.01 * i), 0.3, 14) * loud, at)
    return normalise(buf, 0.6)


def snd_wardrobe_open():
    """Opening a wardrobe: a short wooden creak and a soft knock."""
    L = 0.4
    t = seconds(L)
    f = 520 + 120 * t / L + 20 * np.sin(2 * np.pi * 11 * t)
    creak = lowpass(tone(f, L, 'tri'), 2000) * np.clip(t / 0.04, 0, 1) * np.clip((L - t) / 0.15, 0, 1) * 0.4
    knock = lowpass(noise(L), 600) * env(L, 0.001, 40) * 2
    return normalise(creak + knock, 0.35)


def snd_wardrobe_close():
    """Closing a wardrobe: a soft wooden thump."""
    L = 0.25
    x = lowpass(noise(L), 500) * env(L, 0.002, 30) * 3 + tone(150, L) * env(L, 0.002, 30) * 0.4
    return normalise(x, 0.35)


def mus_night():
    """Cozy night music: soft pads and light chimes, 48 s, looping without a seam.
    Everything that rings on past the end of the loop is folded back onto its start."""
    beat = 0.75                      # 80 beats per minute
    bar = 8 * beat                   # one chord every 6 s
    chords = [['A3', 'C4', 'E4', 'G4'], ['F3', 'A3', 'C4', 'E4'], ['C3', 'E4', 'G4', 'B4'], ['G3', 'B3', 'D4', 'E4'],
              ['A3', 'C4', 'E4', 'G4'], ['D3', 'F3', 'A3', 'C4'], ['F3', 'A3', 'C4', 'E4'], ['E3', 'G#3', 'B3', 'D4']]
    L = bar * len(chords)            # 48 s
    tail = 4.0
    buf = np.zeros(int((L + tail) * RATE))
    # Pads: each chord swells in and out, slightly detuned for warmth, under a soft filter.
    for i, ch in enumerate(chords):
        ln = bar + 2.0
        t = seconds(ln)
        shape = np.clip(t / 1.8, 0, 1) * np.clip((ln - t) / 2.2, 0, 1)
        pad = np.zeros(len(t))
        for n in ch:
            f = note(n)
            pad += tone(f, ln) + 0.5 * tone(f * 1.003, ln, 'tri') + 0.3 * tone(f * 0.997, ln)
        place(buf, lowpass(pad * shape, 900) * 0.18, i * bar)
        # A deep bass note under each chord
        b = note(ch[0][:-1] + '2')
        place(buf, tone(b, ln) * shape * 0.25, i * bar)
    # Chimes: a slow pentatonic melody, the same pattern every two bars, soft and sparse.
    scale = ['A5', 'C6', 'D6', 'E6', 'G6', 'A6']
    pattern = [(0, 3), (2, 1), (3.5, 4), (5, 2), (8, 0), (10, 3), (11, 5), (13.5, 2)]   # (beat, note)
    for rep in range(len(chords) // 2):
        for k, (b, n) in enumerate(pattern):
            if (rep + k) % 3 == 2:
                continue   # leave some notes out, so it never sounds like a strict loop
            place(buf, bell(note(scale[(n + rep) % len(scale)]), 2.5, 1.6, 0.4) * 0.12, rep * 2 * bar + b * beat)
    # Fold the tail back onto the start: the loop is seamless.
    n = int(L * RATE)
    out = buf[:n].copy()
    out[:len(buf) - n] += buf[n:]
    return normalise(out, 0.6)


def mus_tense():
    """The tension layer: played together with mus_night (scr_audio mixes it in as the eye meter
    fills or someone searches). The same 48 s loop - the same beat, bars and chords - so the two
    stay in step. A muted low bass pulse on every beat, a soft ticking hat on the off-beats and a
    held high string tone (the chord's 3rd and 5th an octave up) that slowly swells."""
    beat = 0.75                      # the same as mus_night
    bar = 8 * beat
    chords = [['A3', 'C4', 'E4', 'G4'], ['F3', 'A3', 'C4', 'E4'], ['C3', 'E4', 'G4', 'B4'], ['G3', 'B3', 'D4', 'E4'],
              ['A3', 'C4', 'E4', 'G4'], ['D3', 'F3', 'A3', 'C4'], ['F3', 'A3', 'C4', 'E4'], ['E3', 'G#3', 'B3', 'D4']]
    L = bar * len(chords)            # 48 s
    tail = 4.0
    buf = np.zeros(int((L + tail) * RATE))
    # One muted bass pulse, filtered once and reused (only its pitch changes per chord).
    pulse_len = 0.4
    for i, ch in enumerate(chords):
        root = ch[0][:-1]
        f = note(root + '1') if note(root + '1') >= 40 else note(root + '2')   # octave 1, or 2 if too low
        p = tone(f, pulse_len) * 0.7 + tone(f, pulse_len, 'tri') * 0.4
        p = lowpass(p * env(pulse_len, 0.004, 14), 300)
        for k in range(8):
            loud = 1.0 if k % 2 == 0 else 0.75   # a heavier pulse on the strong beats
            place(buf, p * 0.55 * loud, i * bar + k * beat)
        # The held string tone: the 3rd and 5th of the chord, an octave up, swelling in and out.
        ln = bar + 2.0
        t = seconds(ln)
        shape = np.clip(t / 3.0, 0, 1) * np.clip((ln - t) / 2.5, 0, 1)
        strings = np.zeros(len(t))
        for n in ch[1:3]:
            fs = note(n) * 2
            vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
            strings += tone(fs * vib, ln, 'tri') + 0.4 * tone(fs * 1.004 * vib, ln)
        place(buf, lowpass(strings * shape, 2500) * 0.10, i * bar)
    # A soft closed hat on every off-beat (30 ms of high noise).
    hat_len = 0.03
    for k in range(int(L / beat)):
        h = highpass(noise(hat_len), 6000) * env(hat_len, 0.001, 120)
        place(buf, h * 0.12, k * beat + beat / 2)
    # Fold the tail back onto the start: the loop is seamless.
    n = int(L * RATE)
    out = buf[:n].copy()
    out[:len(buf) - n] += buf[n:]
    return normalise(out, 0.6)


def snd_heartbeat():
    """A heartbeat: two low thumps (55 Hz, then 48 Hz 0.12 s later), each a short sine whose pitch
    drops, with a little muffled click on top. About 0.4 s long."""
    L = 0.4
    buf = np.zeros(int(L * RATE))
    for at, f, loud in [(0.0, 55, 1.0), (0.12, 48, 0.8)]:
        ln = 0.09
        n = int(ln * RATE)
        thump = tone(np.linspace(f * 1.5, f, n), ln) * env(ln, 0.003, 30)
        click = lowpass(noise(ln), 400) * env(ln, 0.001, 90) * 0.6
        place(buf, (thump + click) * loud, at)
    return normalise(fade_out(buf, 0.05), 0.8)


# ------------------------------------------------------------ the results panel (0.7)
# Each uses noise_seeded, so adding them changed none of the sounds above.

def snd_tally_tick():
    """One tick of the results tally: a very short bright click (about 30 ms). The game plays it
    at rising pitches (sfx's _pitch), 12 times in 0.6 s."""
    L = 0.03
    x = highpass(noise_seeded(L, 11), 3000) * env(L, 0.0005, 220) * 0.6 + tone(2600, L) * env(L, 0.0005, 160)
    return normalise(fade_out(x, 0.005), 0.45)


def snd_stamp_good():
    """A badge you got stamps down: a wooden thump with a bright click on top (about 0.18 s)."""
    L = 0.18
    thump = lowpass(noise_seeded(L, 12), 450) * env(L, 0.002, 30) * 4 + tone(np.linspace(170, 95, int(L * RATE)), L) * env(L, 0.002, 28) * 0.8
    click = highpass(noise_seeded(L, 13), 2500) * env(L, 0.0005, 120) * 0.6 + tone(1900, L) * env(L, 0.0005, 70) * 0.35
    return normalise(fade_out(thump + click, 0.03), 0.7)


def snd_stamp_bad():
    """A missed badge: a dull, low thud (about 0.15 s), no click."""
    L = 0.15
    x = lowpass(noise_seeded(L, 14), 250) * env(L, 0.003, 32) * 4 + tone(np.linspace(110, 70, int(L * RATE)), L) * env(L, 0.003, 30) * 0.7
    return normalise(fade_out(x, 0.03), 0.55)


def snd_rank_slam():
    """The rank letter slams onto the panel: a low boom and a crash of noise (about 0.5 s)."""
    L = 0.5
    boom = tone(np.linspace(90, 38, int(L * RATE)), L) * env(L, 0.002, 7)
    crash = lowpass(highpass(noise_seeded(L, 15), 1200), 7000) * env(L, 0.001, 11) * 0.6
    thud = lowpass(noise_seeded(L, 16), 300) * env(L, 0.001, 18) * 2.5
    return normalise(fade_out(boom + crash + thud, 0.08), 0.9)


def snd_rank_s():
    """Rank S: a quick rising four-note arpeggio, bright and happy (about 0.6 s)."""
    L = 0.6
    buf = np.zeros(int(L * RATE))
    for i, n in enumerate(['G5', 'C6', 'E6', 'G6']):
        place(buf, bell(note(n), 0.6 - i * 0.07, 7, 0.8), i * 0.07)
    return normalise(fade_out(buf, 0.1), 0.6)


def snd_rank_d():
    """Rank D: a sad trombone - two falling square-wave notes, the second one wobbling down
    (about 0.7 s)."""
    L = 0.7
    buf = np.zeros(int(L * RATE))
    a = lowpass(tone(note('D4'), 0.25, 'square'), 1400) * env(0.25, 0.02, 4)
    place(buf, a, 0)
    ln = 0.45
    t = seconds(ln)
    f = note('C#4') * (1 - 0.06 * t / ln) * (1 + 0.012 * np.sin(2 * np.pi * 6 * t))
    b = lowpass(tone(f, ln, 'square'), 1200) * np.clip(t / 0.02, 0, 1) * np.clip((ln - t) / 0.2, 0, 1)
    place(buf, b, 0.25)
    return normalise(fade_out(buf, 0.05), 0.5)


# ------------------------------------------------------------ the knuckle knock (0.8)
# noise_seeded again, so adding them changed none of the sounds above.

def snd_knock():
    """The knuckle knock (Q): two dull taps on wood, 0.11 s apart (0.25 s in all). Each tap is
    low-passed noise (about 900 Hz) with a 180 Hz thump under it, both dying away fast."""
    L = 0.25
    buf = np.zeros(int(L * RATE))
    ln = 0.12
    for i, at in enumerate((0.0, 0.11)):
        tap = lowpass(noise_seeded(ln, 21 + i), 900) * env(ln, 0.001, 45) * 3
        thump = tone(180, ln) * env(ln, 0.001, 38) * 0.8
        loud = 1.0 if i == 0 else 0.85
        place(buf, (tap + thump) * loud, at)
    return normalise(fade_out(buf, 0.02), 0.6)


def snd_exhale():
    """A slow breath out (0.45 s): band-passed noise (400 - 2500 Hz) that swells for 0.08 s
    and then dies away."""
    L = 0.45
    t = seconds(L)
    shape = np.where(t < 0.08, t / 0.08, np.clip((L - t) / (L - 0.08), 0, 1) ** 1.5)
    x = lowpass(highpass(noise_seeded(L, 23), 400), 2500) * shape
    return normalise(fade_out(x, 0.03), 0.5)


# ------------------------------------------------------------ the getaway and the big score (0.9)
# noise_seeded again, so adding them changed none of the sounds above.

def snd_door_slam():
    """The getaway's door slam (0.35 s): a dull low-passed thump of noise with a 120 Hz body that
    starts at full loudness (no attack) and dies in about 60 ms, then a short metallic latch
    click at 0.18 s (bright noise and a 3.2 kHz ping, a few ms)."""
    L = 0.35
    buf = np.zeros(int(L * RATE))
    ln = 0.2
    body = tone(np.linspace(140, 110, int(ln * RATE)), ln) * env(ln, 0, 45)
    thump = lowpass(noise_seeded(ln, 31), 300) * env(ln, 0, 50) * 4
    place(buf, body + thump, 0.0)
    cl = 0.05
    click = highpass(noise_seeded(cl, 32), 3000) * env(cl, 0.0005, 180) * 0.5 + tone(3200, cl) * env(cl, 0.0005, 140) * 0.3
    place(buf, click, 0.18)
    return normalise(fade_out(buf, 0.03), 0.85)


def snd_big_score():
    """A big item in the bag (0.6 s): six bell tones falling (G6 E6 D6 B5 A5 G5), 70 ms apart,
    each a sine with its 2nd harmonic and an exponential decay."""
    L = 0.6
    buf = np.zeros(int(L * RATE))
    for i, f in enumerate([1568, 1319, 1175, 988, 880, 784]):
        ln = L - i * 0.07
        ring = (tone(f, ln) + 0.35 * tone(f * 2, ln)) * env(ln, 0.002, 9)
        place(buf, ring * (1 - 0.06 * i), i * 0.07)
    return normalise(fade_out(buf, 0.08), 0.6)


# ------------------------------------------------------------ floor talk (1.0)
# noise_seeded again, so adding it changed none of the sounds above.

def snd_board_creak():
    """A loose floorboard under a foot (0.25 s): a short, dry, LOW groan (190 -> 150 Hz, a
    rough triangle with a fast 31 Hz wobble) over a few sharp wood cracks, gone in a quarter
    second. Lower, shorter and drier than snd_door_creak (a rising 380 Hz squeak, 0.75 s)."""
    L = 0.25
    t = seconds(L)
    f = 190 - 40 * t / L + 12 * np.sin(2 * np.pi * 31 * t)
    groan = tone(f, L, 'tri') * 0.7 + tone(f * 3, L) * 0.15
    shape = np.clip(t / 0.015, 0, 1) * np.clip((L - t) / 0.12, 0, 1) ** 1.5
    cracks = (noise_seeded(L, 41) > 0.985) * noise_seeded(L, 42)   # little dry snaps in the wood
    x = lowpass(groan * shape, 1600) + highpass(lowpass(cracks, 4000), 600) * 1.5 * shape
    return normalise(fade_out(x, 0.02), 0.5)


SOUNDS = [
    # (name, maker, compression: 0 = uncompressed, 1 = compressed (Ogg); music is compressed)
    ('snd_step', snd_step, 0),
    ('snd_sneak_step', snd_sneak_step, 0),
    ('snd_door_creak', snd_door_creak, 0),
    ('snd_pin_click', snd_pin_click, 0),
    ('snd_pin_fail', snd_pin_fail, 0),
    ('snd_lock_open', snd_lock_open, 0),
    ('snd_kick', snd_kick, 0),
    ('snd_pickup', snd_pickup, 0),
    ('snd_safe_open', snd_safe_open, 0),
    ('snd_alert', snd_alert, 0),
    ('snd_hmm', snd_hmm, 0),
    ('snd_alarm_loop', snd_alarm_loop, 0),
    ('snd_busted', snd_busted, 0),
    ('snd_results', snd_results, 0),
    ('snd_fuse_cut', snd_fuse_cut, 0),
    ('snd_coin_throw', snd_coin_throw, 0),
    ('snd_coin_land', snd_coin_land, 0),
    ('snd_wardrobe_open', snd_wardrobe_open, 0),
    ('snd_wardrobe_close', snd_wardrobe_close, 0),
    ('mus_night', mus_night, 1),
    # Added in 0.5 (after the others, so the random noise of the earlier sounds stays the same)
    ('mus_tense', mus_tense, 1),
    ('snd_heartbeat', snd_heartbeat, 0),
    # Added in 0.7 (the results drama; they use noise_seeded, so the order above does not matter)
    ('snd_tally_tick', snd_tally_tick, 0),
    ('snd_stamp_good', snd_stamp_good, 0),
    ('snd_stamp_bad', snd_stamp_bad, 0),
    ('snd_rank_slam', snd_rank_slam, 0),
    ('snd_rank_s', snd_rank_s, 0),
    ('snd_rank_d', snd_rank_d, 0),
    # Added in 0.8 (the knuckle knock; snd_exhale is played by another feature via asset_get_index)
    ('snd_knock', snd_knock, 0),
    ('snd_exhale', snd_exhale, 0),
    # Added in 0.9 (the getaway beat and the big-score pickup)
    ('snd_door_slam', snd_door_slam, 0),
    ('snd_big_score', snd_big_score, 0),
    # Added in 1.0 (floor talk: a creaky board)
    ('snd_board_creak', snd_board_creak, 0),
]


if __name__ == '__main__':
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    lengths = {}
    for name, maker, comp in SOUNDS:
        x = maker()
        lengths[name] = len(x)
        path = f'{P}/sounds/{name}/{name}.wav'
        write_wav(path, x)
        new_sound(P, name, path, compression=comp)
        print(f'{name:20s} {len(x) / RATE:6.2f} s')
    # The tension layer must be exactly as long as the night music, or the two drift apart.
    assert lengths['mus_tense'] == lengths['mus_night'], 'mus_tense and mus_night differ in length'
    print('done:', len(SOUNDS), 'sounds')
