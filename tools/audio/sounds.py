"""Sound recipes. Each function returns a mono float array at dsp.SR.

Loops (sirens, road, wind, ambience, static, lock tone,
horns) are exactly periodic; one-shots end in silence. Everything here is
original synthesis: oscillators, shaped noise and damped resonances (engines,
backfires and tyre squeal are recordings: engineloops.py, recorded.py).
"""

import numpy as np

import dsp
from dsp import SR

# --------------------------------------------------------------------------
# Sirens (electronic siren driver into a horn speaker)
# --------------------------------------------------------------------------

SPEAKER = dsp.chain(dsp.bandpass(380, 7500, 2), dsp.peak(1500, 0.8, 4), dsp.peak(3200, 0.7, 6))


def _siren_wave(phase: np.ndarray, hardness: float) -> np.ndarray:
    """Siren amplifier driven into its horn speaker: clipped harder on one side,
    which gives the even harmonics (2nd, 4th, 6th) that five recordings of US
    police sirens show and a symmetric clipper lacks. Levels are set for a
    speaker close by; the recordings are of passing cars (2nd -18 to -28 dB, 3rd
    -21 to -29 dB, 4th -28 to -50 dB below the fundamental)."""
    w = np.tanh(hardness * (np.sin(phase) + 0.22))
    return w - np.mean(w)


def _sweep_curve(n: int, period_s: float, lo: float, hi: float, rise: float, curve: float) -> np.ndarray:
    """Periodic up/down sweep: `rise` = fraction of a period spent rising."""
    periods = max(1, round(n / (SR * period_s)))
    u = (np.arange(n) * periods / n) % 1.0
    up = np.clip(u / rise, 0, 1)
    down = np.clip((1 - u) / (1 - rise), 0, 1)
    shape = np.where(u < rise, up, down) ** curve
    return lo * (hi / lo) ** shape


# Tone patterns checked against typical published electronic-siren figures
# (ranges and cycles per minute as commonly specified for police sirens;
# no recording was used): wail ~650-1475 Hz at ~11-12 cycles/min, yelp the
# same range at ~185-190 cycles/min, phaser / piercer a fast ~12 Hz sweep a
# little higher, hi-lo two tones about a fourth apart at ~55 cycles/min.
SIREN_PATTERNS = {
    # kind: (period s, low Hz, high Hz, share of the period rising, curve, periods per loop)
    "wail": (5.2, 650, 1475, 0.55, 0.85, 1),
    "yelp": (0.32, 650, 1475, 0.5, 0.9, 12),
    "phaser": (0.08, 800, 1650, 0.5, 1.0, 40),
}
HILO = (725, 975, 1.1, 3)  # low Hz, high Hz, cycle s, cycles per loop


def siren(name: str, kind: str) -> np.ndarray:
    x = _siren(name, kind)
    # start the loop where the waveform is flattest: codec error at the seam is then harmless
    return np.roll(x, -int(np.argmin(np.abs(x - np.roll(x, 1)) + np.abs(np.roll(x, -1) - x))))


def _siren(name: str, kind: str) -> np.ndarray:
    r = dsp.rng(name)
    if kind in SIREN_PATTERNS:
        period, lo, hi, rise, curve, count = SIREN_PATTERNS[kind]
        n = int(round(SR * period * count))
        f = _sweep_curve(n, period, lo, hi, rise, curve)
        hardness = {"wail": 2.6, "yelp": 2.9, "phaser": 3.2}[kind]
        x = _siren_wave(dsp.periodic_phase(f), hardness)
    elif kind == "hilo":
        lo, hi, cycle, count = HILO
        n = int(round(SR * cycle * count))
        u = (np.arange(n) * count / n) % 1.0
        # two tones with short glides so the step does not click
        step = np.clip((np.abs(u - 0.5) - 0.24) / 0.02, -1, 1) * 0.5 + 0.5
        f = lo + (hi - lo) * step
        x = _siren_wave(dsp.periodic_phase(f), 2.0)
    elif kind == "mechanical":
        # rotary siren: slow rise, rough harmonics, rotor whoosh
        n = int(SR * 6.0)
        f = _sweep_curve(n, 6.0, 260, 980, 0.6, 0.7)
        ph = dsp.periodic_phase(f)
        x = np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(5 * ph)
        whoosh = dsp.shape(dsp.noise(n, r), dsp.bandpass(500, 3000, 2)) * (0.15 + 0.1 * dsp.slow_mod(n, r, 3))
        x = dsp.drive(x, 1.6) + whoosh * np.max(np.abs(x)) * 0.4
    elif kind == "rumbler":
        # low-frequency woofer tone following a slow wail
        n = int(SR * 4.4)
        f = _sweep_curve(n, 4.4, 150, 360, 0.55, 0.85)
        x = _siren_wave(dsp.periodic_phase(f), 1.6)
        return dsp.shape(x, dsp.chain(dsp.bandpass(60, 900, 2), dsp.peak(220, 1.0, 4)))
    else:
        raise ValueError(kind)
    return dsp.shape(x, SPEAKER)


def air_horn(name: str) -> np.ndarray:
    """Truck-style air horn chord, loopable while held."""
    r = dsp.rng(name)
    n = int(SR * 1.2)
    x = np.zeros(n)
    for f, a in ((262, 1.0), (330, 0.8), (392, 0.65)):
        x += a * dsp.tone(f, n, [(h, 1.0 / h**0.9) for h in range(1, 14)])
    x = dsp.drive(x, 2.0)
    rough = 1 + 0.05 * dsp.slow_mod(n, r, 12)
    return dsp.shape(x * rough, dsp.chain(dsp.bandpass(150, 4500, 2), dsp.peak(900, 1.0, 3)))


def horn(name: str, notes, bright: float, length: float) -> np.ndarray:
    """Car horn (two disc horns), loopable while held unless `length` is short."""
    r = dsp.rng(name)
    n = int(SR * length)
    x = np.zeros(n)
    for f in notes:
        x += dsp.tone(f, n, [(h, (1.0 / h) ** (1.2 - bright * 0.5)) for h in range(1, 18)])
    x = dsp.drive(x, 1.8) * (1 + 0.02 * dsp.slow_mod(n, r, 8))
    return dsp.shape(x, dsp.chain(dsp.bandpass(250, 6000, 2), dsp.peak(2400, 0.7, 4 * bright)))


# --------------------------------------------------------------------------
# Tyres, road, wind, suspension, impacts
# --------------------------------------------------------------------------


def road(name: str) -> np.ndarray:
    """Tyre roar on dry asphalt: road-texture rumble (40-300 Hz, rough,
    slowly varying with the surface), the tread's air-pumping band around
    800-1000 Hz (the "roar" that grows with speed) and a faint hiss.
    Runtime: volume and pitch follow speed (Config/AudioMix.ROAD)."""
    r = dsp.rng(name)
    n = int(SR * 6.0)
    rumble = dsp.shape(dsp.brown(n, r), dsp.chain(dsp.highpass(38, 2), dsp.lowpass(300, 2), dsp.peak(95, 1.0, 4)))
    rumble /= np.std(rumble)
    texture = 1 + 0.25 * dsp.slow_mod(n, r, 6) + 0.12 * dsp.slow_mod(n, r, 30)
    roar = dsp.shape(dsp.pink(n, r), dsp.chain(dsp.bandpass(350, 2400, 2), dsp.peak(900, 0.8, 7), dsp.peak(1900, 0.5, 2)))
    roar /= np.std(roar)
    hiss = dsp.shape(dsp.noise(n, r), dsp.bandpass(2500, 8000, 2))
    hiss /= np.std(hiss)
    return rumble * texture + 0.75 * roar * (1 + 0.1 * dsp.slow_mod(n, r, 2)) + 0.12 * hiss


def road_wet(name: str) -> np.ndarray:
    """Wet road: tyres cutting through standing water. A bright spray hiss
    (1.5-9 kHz), a dense fizz of tiny droplet ticks, and a low swish that
    surges as the tread clears water. Runtime: volume = speed x Wetness."""
    r = dsp.rng(name)
    n = int(SR * 5.0)
    spray = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(1500, 9000, 2), dsp.peak(4200, 1.0, 4)))
    spray /= np.std(spray)
    fizz = np.zeros(n)
    count = int(5.0 * 900)
    ticks = r.integers(0, n, count)
    fizz[ticks] = r.uniform(-1, 1, count)
    fizz = dsp.shape(fizz, dsp.bandpass(2500, 11000, 2))
    fizz /= np.std(fizz) + 1e-12
    swish = dsp.shape(dsp.pink(n, r), dsp.chain(dsp.bandpass(250, 1600, 2), dsp.peak(600, 1.0, 3)))
    swish /= np.std(swish)
    surge = 1 + 0.45 * dsp.slow_mod(n, r, 1.5)
    return spray * (0.9 + 0.15 * dsp.slow_mod(n, r, 4)) + 0.5 * fizz + 0.6 * swish * surge


def wind(name: str) -> np.ndarray:
    """Air over the car at speed: a broad roar around the pillars and mirrors, a
    low buffeting that beats irregularly 6 to 14 times a second, and a tearing
    hiss on the gusts. Runtime: volume and pitch follow speed."""
    r = dsp.rng(name)
    n = int(SR * 8.0)
    roar = dsp.shape(dsp.pink(n, r), dsp.chain(dsp.bandpass(160, 3200, 2), dsp.peak(620, 1.0, 4)))
    roar /= np.std(roar)
    buffet = dsp.shape(dsp.brown(n, r), dsp.chain(dsp.highpass(35, 2), dsp.lowpass(170, 2)))
    buffet /= np.std(buffet)
    beat = np.clip(0.5 + 0.9 * dsp.slow_mod(n, r, 14), 0, 1.6)
    hiss = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(2200, 8500, 2), dsp.peak(3600, 0.7, 4)))
    hiss /= np.std(hiss)
    gust = 1 + 0.4 * dsp.slow_mod(n, r, 0.8) + 0.15 * dsp.slow_mod(n, r, 9)
    return roar * gust + 0.55 * buffet * beat + 0.22 * hiss * np.maximum(gust, 0.3) ** 2


def suspension_thump(name: str, f: float) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 0.4)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * f * t * (1 - 0.25 * t)) * dsp.env_exp(n, 0.06, 0.002)
    knock = dsp.shape(r.standard_normal(n), dsp.bandpass(200, 2500, 2)) * dsp.env_exp(n, 0.008, 0.0005)
    return dsp.fade(body + 0.4 * knock, 0, 40)


def impact(name: str, size: float) -> np.ndarray:
    """Collision, size 0..1: a hard crack, sheet metal folding (a few crunches
    in quick succession), panel resonances, a body thump and debris."""
    r = dsp.rng(name)
    n = int(SR * (0.55 + 1.1 * size))
    t = np.arange(n) / SR
    crack = dsp.shape(r.standard_normal(n), dsp.bandpass(900, 9000, 2)) * dsp.env_exp(n, 0.006 + 0.006 * size, 0.0003)
    crunch = np.zeros(n)
    at = 0.0
    for k in range(int(2 + 6 * size)):  # folds follow each other faster than the ear counts them
        m = int(SR * (0.05 + 0.09 * size))
        fold = dsp.shape(r.standard_normal(m), dsp.bandpass(250, 5000, 2)) * dsp.env_exp(m, 0.018 + 0.03 * size, 0.001)
        dsp.place(crunch, fold, int(at * SR), 0.85**k * r.uniform(0.6, 1.0), wrap=False)
        at += r.uniform(0.012, 0.045)
    metal = np.zeros(n)
    for _ in range(9):
        f = r.uniform(320, 3400)
        metal += r.uniform(0.2, 0.6) * np.sin(2 * np.pi * f * t + r.uniform(0, 6)) * np.exp(-t / r.uniform(0.04, 0.16 + 0.25 * size))
    thump = np.sin(2 * np.pi * (48 + 34 * (1 - size)) * t * (1 - 0.15 * t)) * dsp.env_exp(n, 0.1 + 0.14 * size, 0.002)
    debris = np.zeros(n)
    for _ in range(int(3 + 26 * size)):
        when = int(r.uniform(0.05, 0.4 + 0.7 * size) * SR)
        bit = r.standard_normal(260) * np.exp(-np.arange(260) / r.uniform(12, 45))
        dsp.place(debris, bit, when, r.uniform(0.04, 0.24), wrap=False)
    x = 1.1 * crack + 1.2 * crunch + 0.4 * metal + (0.8 + 0.9 * size) * thump + debris
    return dsp.fade(dsp.drive(x, 2.0 + 1.6 * size), 0, 60)


# --------------------------------------------------------------------------
# Radio and radar
# --------------------------------------------------------------------------

RADIO = dsp.bandpass(300, 3200, 3)


def radio_static(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 4.0)
    x = dsp.shape(dsp.noise(n, r), RADIO) * (1 + 0.3 * dsp.slow_mod(n, r, 3))
    crackle = np.zeros(n)
    for _ in range(40):
        at = int(r.uniform(0, n))
        bit = r.standard_normal(120) * np.exp(-np.arange(120) / 15)
        dsp.place(crackle, bit, at, r.uniform(0.5, 2.0))
    return x / np.std(x) + dsp.shape(crackle, RADIO)


def squelch(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 0.22)
    x = dsp.shape(r.standard_normal(n), RADIO) * dsp.env_exp(n, 0.05, 0.001)
    return dsp.fade(x, 0, 25)


def click(name: str, f: float = 2200, ms: float = 25) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * ms / 1000)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * f * t) * dsp.env_exp(n, 0.004, 0.0003) + 0.3 * r.standard_normal(n) * dsp.env_exp(n, 0.0015, 0.0001)
    return dsp.fade(x, 0, 5)


def relay(name: str, pitch: float = 1.0) -> np.ndarray:
    """Small relay behind the dash: a dry contact click, then the plastic housing ringing for a moment."""
    r = dsp.rng(name)
    n = int(SR * 0.07)
    t = np.arange(n) / SR
    x = 0.55 * r.standard_normal(n) * dsp.env_exp(n, 0.0009, 0.0001)
    for f, gain, decay in ((3150, 0.8, 0.0035), (1870, 0.7, 0.006), (940, 0.55, 0.010), (430, 0.35, 0.014)):
        x += gain * np.sin(2 * np.pi * f * pitch * t + r.uniform(0, 6.28)) * dsp.env_exp(n, decay, 0.0003)
    k = int(SR * 0.0065)   # the contact bounces once
    x[k:] += 0.3 * x[:-k]
    return dsp.fade(x, 0, 8)


def beeps(name: str, notes, gap: float = 0.03, harmonics=((1, 1.0), (3, 0.08)), filt=None) -> np.ndarray:
    """Sequence of (freq, seconds) beeps with soft edges; freq 0 = rest."""
    parts = []
    for f, sec in notes:
        n = int(SR * sec)
        t = np.arange(n) / SR
        if f > 0:
            b = sum(a * np.sin(2 * np.pi * f * h * t) for h, a in harmonics)
            parts.append(dsp.fade(b, 4, 12))
        else:
            parts.append(np.zeros(n))
        parts.append(np.zeros(int(SR * gap)))
    x = np.concatenate(parts)
    if filt is not None:
        x = dsp.shape(np.concatenate([x, np.zeros(2048)]), filt)[: len(x)]
    return dsp.fade(x, 0, 10)


def radar_lock_tone(name: str) -> np.ndarray:
    n = int(SR * 1.0)
    x = dsp.tone(2100, n, [(1, 1.0), (2, 0.1)])
    pulse = 0.75 + 0.25 * np.sin(2 * np.pi * dsp.whole_cycles_freq(8, n) * np.arange(n) / SR)
    return x * pulse


# --------------------------------------------------------------------------
# Ambience
# --------------------------------------------------------------------------


def rain(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 8.0)
    bed = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.highpass(400, 2), dsp.lowpass(9000, 2)))
    bed /= np.std(bed)
    drops = np.zeros(n)
    for _ in range(900):
        at = int(r.uniform(0, n))
        m = 160
        d = np.sin(2 * np.pi * r.uniform(2500, 6000) * np.arange(m) / SR) * np.exp(-np.arange(m) / r.uniform(10, 30))
        dsp.place(drops, d, at, r.uniform(0.2, 1.0))
    return bed * (1 + 0.15 * dsp.slow_mod(n, r, 0.5)) + 0.6 * drops


def wiper(name: str) -> np.ndarray:
    """One wiper stroke there and back: rubber on wet glass, a soft knock at each end."""
    r = dsp.rng(name)
    n = int(SR * 1.0)
    t = np.arange(n) / SR
    rub = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(500, 3200, 2), dsp.peak(1100, 0.8, 7)))
    rub /= np.std(rub)
    stroke = np.sin(np.pi * np.clip(t / 0.44, 0, 1)) ** 1.5 + 0.8 * np.sin(np.pi * np.clip((t - 0.5) / 0.44, 0, 1)) ** 1.5
    x = 0.35 * rub * stroke
    for at, gain in ((0.45, 0.8), (0.95, 1.0)):
        m = int(SR * 0.05)
        knock = np.sin(2 * np.pi * 135 * np.arange(m) / SR) * dsp.env_exp(m, 0.012)
        dsp.place(x, knock, int(at * SR), gain, wrap=False)
    return dsp.fade(x, 5, 30)


def thunder(name: str, near: float) -> np.ndarray:
    """A crack that breaks into a long rolling rumble; `near` 1 overhead, 0 far off."""
    r = dsp.rng(name)
    n = int(SR * 7.0)
    t = np.arange(n) / SR
    rumble = dsp.shape(dsp.brown(n, r), dsp.chain(dsp.highpass(28, 2), dsp.lowpass(110 + 190 * near, 2)))
    rumble /= np.std(rumble)
    # rolls: several swells, later ones weaker
    envelope = np.zeros(n)
    for k in range(9):
        at = 0.05 + (0.1 if near > 0.5 else 0.5) + k * r.uniform(0.35, 0.65)
        rise = 0.05 + 0.18 * (1 - near) + 0.05 * k
        w = np.where(t < at, np.exp(-((t - at) ** 2) / (2 * rise**2)), np.exp(-(t - at) / r.uniform(0.5, 1.1)))
        envelope += w * r.uniform(0.5, 1.0) * np.exp(-0.28 * k)
    x = rumble * envelope
    if near > 0.5:
        crack = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.highpass(220, 2), dsp.lowpass(2600, 3)))
        crack /= np.std(crack)
        burst = np.zeros(n)
        for _ in range(26):
            at = r.exponential(0.09)
            burst += np.where(t >= at, np.exp(-np.maximum(t - at, 0) / r.uniform(0.008, 0.05)), 0) * r.uniform(0.2, 1.0)
        x += 0.5 * crack * burst * np.exp(-t / 0.5)
    return dsp.fade(np.tanh(0.45 * x), 6, 900)


def city(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 12.0)
    hum = dsp.shape(dsp.brown(n, r), dsp.chain(dsp.highpass(25, 2), dsp.lowpass(500, 2)))
    hum /= np.std(hum)
    traffic = dsp.shape(dsp.pink(n, r), dsp.bandpass(200, 2500, 2))
    traffic = traffic / np.std(traffic) * (0.6 + 0.4 * dsp.slow_mod(n, r, 0.3))
    x = hum + 0.6 * traffic
    # distant horns and a far-off siren swell, very low
    t = np.arange(n) / SR
    for _ in range(3):
        at = r.uniform(0.5, 11.0)
        f = r.uniform(330, 520)
        w = np.exp(-((t - at) ** 2) / (2 * 0.12**2))
        x += 0.15 * w * np.sin(2 * np.pi * f * t)
    return x


# UI cues live in ui_sounds.py.


def fade_short(x: np.ndarray) -> np.ndarray:
    """Soft edges for a short one-shot cut from a loop recipe."""
    return dsp.fade(x, 3, 40)
