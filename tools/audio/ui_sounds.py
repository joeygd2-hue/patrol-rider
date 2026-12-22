"""UI cues: one consistent family, original synthesis.

Every tonal cue uses the same voice: a sine body with a soft 2nd harmonic,
a short FM "glass" overtone (modulator 3.5 x, index decaying in ~40 ms), a
tiny noise transient for the attack and a short two-tap room (55 / 105 ms,
-14 / -20 dB). Notes come from A major / A minor pentatonic so the cues sit
with the menu music (A minor, 150 BPM). Positive cues rise, negative cues
fall or clash, neutral cues are short ticks and whooshes.

    click      2.6 kHz tick with a tiny tonal body       (neutral, quiet)
    hover      lighter, higher tick                      (neutral, quieter)
    tab        soft double tick                          (neutral)
    open       rising filtered air + a soft A5            (neutral)
    close      falling filtered air + a soft E5           (neutral)
    confirm    E5 -> A5                                   (positive)
    cancel     A5 -> E5, softer                           (negative, mild)
    error      A3 + D#4 buzz, twice, falling             (negative)
    warning    two C#5 pulses with a slight beat          (attention)
    toast      E6 -> A6 chime                             (notification)
    offer      A5 E6 C#6, an open question                (incoming job offer)
    reward     A5 C#6 E6 A6 arpeggio                      (positive)
    coins      bright B6 / E7 sparkle pair                 (positive)
    purchase   E6 -> B6 with a coin sparkle               (positive)
    combo      quick rising triplet C#6 E6 A6             (positive)
    rankup     A4 C#5 E5 then A5 chord swell (level-up)   (positive, big)
    achievement rankup's chord over a rising arpeggio     (positive, biggest)
    countdown  A5 beep                                    (timing)
    go         A6 + E6 chord                              (timing)
"""

import numpy as np

import dsp

SR = dsp.SR


def note(name: str) -> float:
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + 12 * (octave + 1) - 69) / 12)


def voice(f: float, seconds: float, r, decay: float = 0.18, glass: float = 0.6, buzz: float = 0.0) -> np.ndarray:
    """The shared UI voice: body + FM glass + transient (+ optional buzz)."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    env = np.minimum(1, t / 0.003) * np.exp(-t / decay)
    body = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(4 * np.pi * f * t)
    index = 2.2 * np.exp(-t / 0.04)
    fm = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * 3.5 * f * t))
    x = (body + glass * 0.5 * fm) * env
    if buzz > 0:
        x += buzz * np.tanh(4 * np.sin(2 * np.pi * f * t)) * env
    tick = dsp.shape(r.standard_normal(n), dsp.bandpass(2000, 9000, 2)) * np.exp(-t / 0.0015)
    return x + 0.08 * tick / (np.max(np.abs(tick)) + 1e-12)


def room(x: np.ndarray) -> np.ndarray:
    """Short two-tap room so every cue shares the same space."""
    pad = np.concatenate([x, np.zeros(int(0.3 * SR))])
    out = pad.copy()
    for delay, gain in ((0.055, 10 ** (-14 / 20)), (0.105, 10 ** (-20 / 20))):
        d = int(delay * SR)
        out[d:] += gain * dsp.shape(pad, dsp.lowpass(4500, 2))[: len(pad) - d]
    return out


def sequence(r, notes, step: float, decay: float = 0.18, glass: float = 0.6, buzz: float = 0.0, gains=None) -> np.ndarray:
    """Notes (names or Hz, or tuples for chords) every `step` seconds."""
    tail = decay * 6
    n = int(SR * (step * len(notes) + tail))
    x = np.zeros(n)
    for i, item in enumerate(notes):
        chord = item if isinstance(item, tuple) else (item,)
        g = gains[i] if gains else 1.0
        for nm in chord:
            f = note(nm) if isinstance(nm, str) else nm
            v = voice(f, tail, r, decay, glass, buzz) / len(chord) ** 0.5
            dsp.place(x, v, int(i * step * SR), g, wrap=False)
    return x


def whoosh(r, up: bool, seconds: float = 0.22) -> np.ndarray:
    n = int(SR * seconds)
    t = np.arange(n) / SR
    u = t / seconds
    centre = 900 * (4 ** (u if up else 1 - u))
    noise = r.standard_normal(n)
    # sweep a band by mixing three fixed bands with moving weights
    out = np.zeros(n)
    for fc in (700, 1600, 3600):
        band = dsp.shape(noise, dsp.bandpass(fc / 1.6, fc * 1.6, 2))
        w = np.exp(-(np.log(centre / fc) ** 2) / 0.5)
        out += band * w
    env = np.sin(np.pi * np.clip(u, 0, 1)) ** 1.5
    return out / (np.std(out) + 1e-12) * env * 0.5


def finish(x: np.ndarray) -> np.ndarray:
    x = room(x)
    # trim trailing silence below -60 dB, then a soft tail
    level = np.abs(x) / (np.max(np.abs(x)) + 1e-12)
    last = int(np.max(np.nonzero(level > 1e-3)[0])) + int(0.02 * SR)
    return dsp.fade(x[: min(len(x), last)], 0, 30)


def cue(name: str, kind: str) -> np.ndarray:
    r = dsp.rng(name)
    if kind == "click":
        x = voice(2600, 0.06, r, decay=0.006, glass=0.3)
        return dsp.fade(x, 0, 8)
    if kind == "hover":
        return dsp.fade(voice(3400, 0.04, r, decay=0.004, glass=0.2) * 0.7, 0, 6)
    if kind == "tab":
        x = np.zeros(int(0.09 * SR))
        dsp.place(x, voice(2200, 0.03, r, decay=0.005, glass=0.3), 0, 0.8, wrap=False)
        dsp.place(x, voice(2900, 0.03, r, decay=0.005, glass=0.3), int(0.035 * SR), 0.6, wrap=False)
        return dsp.fade(x, 0, 8)
    if kind == "open":
        w = whoosh(r, True)
        x = np.concatenate([w, np.zeros(int(0.3 * SR))])
        dsp.place(x, voice(note("A5"), 0.4, r, decay=0.09, glass=0.4), int(0.15 * SR), 0.35, wrap=False)
        return finish(x)
    if kind == "close":
        w = whoosh(r, False)
        x = np.concatenate([w, np.zeros(int(0.3 * SR))])
        dsp.place(x, voice(note("E5"), 0.4, r, decay=0.08, glass=0.4), int(0.12 * SR), 0.3, wrap=False)
        return finish(x)
    if kind == "confirm":
        return finish(sequence(r, ["E5", "A5"], 0.075, decay=0.12))
    if kind == "cancel":
        return finish(sequence(r, ["A5", "E5"], 0.075, decay=0.1, glass=0.3, gains=[0.8, 0.7]))
    if kind == "error":
        return finish(sequence(r, [("A3", "D#4"), ("G#3", "D4")], 0.12, decay=0.09, glass=0.2, buzz=0.5))
    if kind == "warning":
        return finish(sequence(r, [("C#5", 556.0), ("C#5", 556.0)], 0.16, decay=0.08, glass=0.4, buzz=0.15))
    if kind == "toast":
        return finish(sequence(r, ["E6", "A6"], 0.09, decay=0.22, glass=0.8))
    if kind == "offer":
        return finish(sequence(r, ["A5", "E6", "C#6"], 0.08, decay=0.16, glass=0.7, gains=[0.8, 1.0, 0.85]))
    if kind == "reward":
        return finish(sequence(r, ["A5", "C#6", "E6", "A6"], 0.065, decay=0.2, glass=0.7, gains=[0.8, 0.85, 0.9, 1.0]))
    if kind == "coins":
        return finish(sequence(r, ["B6", "E7"], 0.05, decay=0.14, glass=1.0))
    if kind == "purchase":
        x = sequence(r, ["E6", "B6"], 0.06, decay=0.16, glass=0.9)
        sparkle = sequence(r, ["E7", "G#7", "B7"], 0.035, decay=0.05, glass=1.0, gains=[0.3, 0.25, 0.2])
        dsp.place(x, sparkle, int(0.12 * SR), 1.0, wrap=False)
        return finish(x)
    if kind == "combo":
        return finish(sequence(r, ["C#6", "E6", "A6"], 0.045, decay=0.1, glass=0.7, gains=[0.75, 0.85, 1.0]))
    if kind == "rankup":
        x = sequence(r, ["A4", "C#5", "E5"], 0.09, decay=0.15, glass=0.6, gains=[0.7, 0.8, 0.9])
        chord = sequence(r, [("A5", "C#6", "E6", "A4")], 0.0, decay=0.55, glass=0.6)
        dsp.place(x, chord, int(0.27 * SR), 1.1, wrap=False)
        return finish(x)
    if kind == "achievement":
        x = sequence(r, ["A4", "C#5", "E5", "A5", "C#6"], 0.07, decay=0.14, glass=0.6, gains=[0.6, 0.7, 0.8, 0.9, 0.95])
        chord = sequence(r, [("A5", "C#6", "E6", "A6", "A4")], 0.0, decay=0.7, glass=0.7)
        dsp.place(x, chord, int(0.35 * SR), 1.15, wrap=False)
        return finish(x)
    if kind == "countdown":
        return finish(sequence(r, ["A5"], 0.1, decay=0.09, glass=0.4))
    if kind == "go":
        return finish(sequence(r, [("A6", "E6")], 0.1, decay=0.3, glass=0.6))
    raise ValueError(kind)


# id -> (kind, baseVolume) - volumes balance the family by short-term loudness
# (tools/audio/test_audio.py checks the spread)
CUES = {
    "click": 0.58,
    "hover": 0.44,
    "tab": 0.48,
    "open": 0.56,
    "close": 0.61,
    "confirm": 0.54,
    "cancel": 0.47,
    "error": 0.55,
    "warning": 0.53,
    "toast": 0.41,
    "offer": 0.45,
    "reward": 0.51,
    "coins": 0.41,
    "purchase": 0.54,
    "combo": 0.59,
    "rankup": 0.61,
    "achievement": 0.64,
    "countdown": 0.61,
    "go": 0.43,
}

# Cues the UI needs to feel complete with the first upload batch.
ESSENTIAL = ("click", "confirm", "error", "toast", "reward", "rankup")
