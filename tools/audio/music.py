"""Menu music, loading bed and headquarters ambience: original synthesis.

Every note and event is placed with wrap-around (dsp.place), so tails that
run past the end continue at the start and the loops are seamless.

  music_menu     150 BPM in A minor, 16 bars of 1.6 s (25.6 s): four-to-the-
                 floor-ish kick with a push on the "and" of 3, clap on 2 / 4,
                 eighth hats, eighth-note saw bass pumping under the kick, a
                 detuned saw pad (i - VI - III - VII, then i - VI - iv - V),
                 and a sixteenth arpeggio in the second half. Energy sits at
                 the bass (~110-330 Hz) and the pad (500-900 Hz), like the
                 reference's menu track, without copying it.
  music_loading  the same harmony as a slow, filtered pad drone, no drums.
  amb_hq         police headquarters room tone: ventilation air, mains hum,
                 a narrow 800-1100 Hz fluorescent / duct whistle that slowly
                 breathes, distant muffled radio chatter, keyboard bursts, a
                 far door and a phone ringing in another office.
"""

import numpy as np

import dsp

SR = dsp.SR

BPM = 150
BEAT = 60 / BPM  # 0.4 s
BAR = 4 * BEAT  # 1.6 s


def midi(note: float) -> float:
    return 440.0 * 2 ** ((note - 69) / 12)


A2, C3, D3, E3, F3, G3, GS3, A3, B3, C4, D4, E4, F4, G4, A4, B4, C5, D5, E5 = (
    45, 48, 50, 52, 53, 55, 56, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72, 74, 76,
)
# (bass root, pad chord) per bar
PROGRESSION = [
    (A2, (A3, C4, E4)),
    (F3 - 12, (F3, A3, C4)),
    (C3, (G3, C4, E4)),
    (G3 - 12, (G3, B3, D4)),
    (A2, (A3, C4, E4)),
    (F3 - 12, (F3, A3, C4)),
    (D3, (F3, A3, D4)),
    (E3, (GS3, B3, E4)),
]


def saw(f: float, n: int, partials: int = 12, detune: float = 0.0) -> np.ndarray:
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, partials + 1):
        if f * k > 9000:
            break
        out += np.sin(2 * np.pi * f * (1 + detune) * k * t) / k
    return out


def adsr(n: int, attack: float, decay: float, sustain: float, release: float, hold: float) -> np.ndarray:
    t = np.arange(n) / SR
    env = np.where(t < attack, t / max(attack, 1e-4), 1.0)
    after = t - attack
    env = np.where(t >= attack, sustain + (1 - sustain) * np.exp(-after / max(decay, 1e-4)), env)
    rel = t > hold
    env[rel] *= np.exp(-(t[rel] - hold) / max(release, 1e-4))
    return env


def kick(r) -> np.ndarray:
    n = int(SR * 0.32)
    t = np.arange(n) / SR
    f = 45 + 85 * np.exp(-t / 0.035)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.13)
    click = dsp.shape(r.standard_normal(n), dsp.bandpass(1500, 6000, 2)) * np.exp(-t / 0.004)
    return dsp.fade(body + 0.25 * click / (np.std(click[:200]) + 1e-9) * 0.2, 1, 30)


def clap(r) -> np.ndarray:
    n = int(SR * 0.25)
    t = np.arange(n) / SR
    noise = dsp.shape(r.standard_normal(n), dsp.chain(dsp.bandpass(900, 6000, 2), dsp.peak(1800, 0.6, 5)))
    noise /= np.std(noise)
    env = np.zeros(n)
    for k, at in enumerate((0.0, 0.011, 0.022)):
        env += (0.6 if k < 2 else 1.0) * np.where(t >= at, np.exp(-(t - at) / (0.006 if k < 2 else 0.07)), 0)
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.04)
    return dsp.fade(noise * env + 0.5 * body, 0, 20)


def hat(r, open_: bool = False) -> np.ndarray:
    n = int(SR * (0.18 if open_ else 0.05))
    t = np.arange(n) / SR
    x = dsp.shape(r.standard_normal(n), dsp.chain(dsp.highpass(6500, 2), dsp.peak(9500, 0.7, 3)))
    x /= np.std(x)
    return dsp.fade(x * np.exp(-t / (0.06 if open_ else 0.012)), 0, 5)


def music_menu(name: str) -> np.ndarray:
    r = dsp.rng(name)
    bars = 16
    n = int(round(bars * BAR * SR))
    beat = n / (bars * 4)  # samples per beat (exact share of the loop)
    drums = np.zeros(n)
    bass = np.zeros(n)
    pad = np.zeros(n)
    arp = np.zeros(n)
    k, c, hc, ho = kick(r), clap(r), hat(r), hat(r, True)
    pump = np.ones(n)
    duck_shape = 1 - 0.55 * np.exp(-np.arange(int(0.3 * SR)) / (0.09 * SR))
    for bar in range(bars):
        root, chord = PROGRESSION[bar % 8]
        if bar >= 8 and bar % 8 == 6:
            root, chord = D3, (F3, A3, D4)
        start = bar * 4 * beat
        for b in range(4):
            at = int(start + b * beat)
            if b in (0, 2) or (b == 1 and bar % 2 == 1):
                dsp.place(drums, k, at, 1.0)
                idx = (at + np.arange(len(duck_shape))) % n
                pump[idx] = np.minimum(pump[idx], duck_shape)
            if b in (1, 3):
                dsp.place(drums, c, at, 0.55)
            dsp.place(drums, hc, int(at + beat / 2), 0.22 if b % 2 else 0.18)
            dsp.place(drums, hc, at, 0.08)
        if bar % 4 == 3:
            dsp.place(drums, ho, int(start + 3.5 * beat), 0.2)
        # push: kick on the "and" of 3
        if bar % 2 == 0:
            at = int(start + 2.5 * beat)
            dsp.place(drums, k, at, 0.7)
        # bass: eighth notes on the root, octave jump on the last eighth
        f = midi(root)
        note_n = int(beat / 2) - 40
        for e in range(8):
            at = int(start + e * beat / 2)
            freq = f * (2 if e == 7 else 1)
            x = saw(freq, note_n, 10) * adsr(note_n, 0.004, 0.08, 0.6, 0.02, note_n / SR - 0.02)
            x = dsp.shape(x, dsp.lowpass(520 + 380 * (e % 2), 2))
            dsp.place(bass, x, at, 1.0)
        # pad: whole bar, detuned pair per chord tone, slow attack, release into the next bar
        pad_n = int(4 * beat + 0.5 * SR)
        hold = 4 * beat / SR - 0.05
        env = adsr(pad_n, 0.18, 0.6, 0.8, 0.35, hold)
        voice = np.zeros(pad_n)
        for note in chord:
            fr = midi(note)
            voice += saw(fr, pad_n, 8, -0.004) + saw(fr, pad_n, 8, 0.005)
        voice = dsp.shape(voice * env, dsp.chain(dsp.lowpass(1600, 2), dsp.peak(700, 1.0, 3)))
        dsp.place(pad, voice, int(start), 1.0)
        # arpeggio (second half): sixteenths through the chord, an octave up
        if bar >= 8:
            tones = [chord[0] + 12, chord[1] + 12, chord[2] + 12, chord[1] + 12]
            step_n = int(beat / 4)
            for s16 in range(16):
                fr = midi(tones[s16 % 4])
                m = step_n * 2
                t = np.arange(m) / SR
                x = (np.sign(np.sin(2 * np.pi * fr * t)) * 0.6 + np.sin(2 * np.pi * fr * t)) * np.exp(-t / 0.07)
                x = dsp.shape(x, dsp.lowpass(3200, 2))
                dsp.place(arp, dsp.fade(x, 1, 10), int(start + s16 * beat / 4), 0.9 if s16 % 4 == 0 else 0.6)
    norm = lambda x: x / (np.std(x) + 1e-12)  # noqa: E731
    mix = 0.75 * norm(drums) + 0.8 * norm(bass) * pump + 0.6 * norm(pad) * (0.5 + 0.5 * pump) + 0.35 * norm(arp)
    return dsp.shape(mix, dsp.chain(dsp.highpass(30, 2), dsp.lowpass(14000, 2)))


def music_loading(name: str) -> np.ndarray:
    """A slow pad on the menu's harmony: two chords per 6.4 s, filter breathing."""
    r = dsp.rng(name)
    bars = 8
    n = int(round(bars * BAR * SR))
    out = np.zeros(n)
    chords = [(A3, C4, E4, B4), (F3, A3, C4, G4), (C4, E4, G4, D5), (G3, B3, D4, A4)]
    span = n // 4
    for i, chord in enumerate(chords):
        m = span + int(1.5 * SR)
        env = adsr(m, 1.2, 2.0, 0.85, 1.2, span / SR)
        voice = np.zeros(m)
        for note in chord:
            fr = midi(note)
            voice += saw(fr, m, 6, -0.003) + saw(fr, m, 6, 0.004)
        dsp.place(out, voice * env, i * span, 1.0)
    breath = 0.5 + 0.5 * dsp.slow_mod(n, r, 0.15)
    dark = dsp.shape(out, dsp.lowpass(900, 2))
    bright = dsp.shape(out, dsp.lowpass(2200, 2))
    air = dsp.shape(dsp.noise(n, r), dsp.bandpass(2000, 7000, 2))
    return dark * (1 - breath) + bright * breath + 0.02 * air / np.std(air) * np.std(dark)


def amb_hq(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 20.0)
    t = np.arange(n) / SR
    air = dsp.shape(dsp.pink(n, r), dsp.chain(dsp.highpass(45, 2), dsp.lowpass(650, 2), dsp.peak(180, 1.0, 3)))
    air /= np.std(air)
    hum = dsp.tone(120, n, ((1, 1.0), (2, 0.35), (3, 0.2), (5, 0.08)))
    hum /= np.std(hum)
    whistle = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(800, 1100, 4), dsp.peak(950, 0.2, 6)))
    whistle /= np.std(whistle)
    whistle *= 0.6 + 0.4 * dsp.slow_mod(n, r, 0.25)
    x = 0.8 * air + 0.12 * hum + 0.6 * whistle
    # distant radio chatter behind a wall: band-limited noise with syllable-rate bursts
    for _ in range(4):
        at = r.uniform(0, 20.0)
        length = r.uniform(1.2, 2.6)
        m = int(length * SR)
        tt = np.arange(m) / SR
        syll = np.clip(dsp.shape(r.standard_normal(m), dsp.bandpass(3, 7, 2)) * 3, 0, None)
        voice = dsp.shape(r.standard_normal(m), dsp.chain(dsp.bandpass(400, 1800, 2), dsp.peak(900, 0.8, 5)))
        voice = voice / np.std(voice) * syll * np.minimum(1, np.minimum(tt / 0.05, (length - tt) / 0.05))
        dsp.place(x, dsp.shape(voice, dsp.lowpass(1400, 2)), int(at * SR), 0.12)
    # keyboard bursts
    for _ in range(6):
        at = r.uniform(0, 20.0)
        for _k in range(int(r.integers(6, 18))):
            at += r.uniform(0.07, 0.2)
            m = 300
            tick = dsp.shape(r.standard_normal(m), dsp.bandpass(1500, 6000, 2)) * np.exp(-np.arange(m) / 25)
            dsp.place(x, tick, int(at * SR) % n, r.uniform(0.04, 0.09))
    # a door somewhere down the hall
    at = int(r.uniform(2, 18) * SR)
    m = int(0.5 * SR)
    tt = np.arange(m) / SR
    door = np.sin(2 * np.pi * 70 * tt) * np.exp(-tt / 0.08) + 0.3 * dsp.shape(r.standard_normal(m), dsp.lowpass(900, 2)) * np.exp(-tt / 0.03)
    dsp.place(x, door, at, 0.5)
    # a phone ringing in another office (440 + 480 Hz, 2 s on, muffled), twice
    ring_at = r.uniform(4, 12)
    for k in range(2):
        start = ring_at + k * 6.0
        m = int(2.0 * SR)
        tt = np.arange(m) / SR
        ring = (np.sin(2 * np.pi * 440 * tt) + np.sin(2 * np.pi * 480 * tt)) * np.minimum(1, np.minimum(tt / 0.02, (2.0 - tt) / 0.02))
        dsp.place(x, dsp.shape(ring, dsp.lowpass(1200, 2)), int(start * SR), 0.035)
    return x
