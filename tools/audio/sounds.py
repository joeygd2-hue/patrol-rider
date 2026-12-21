"""Sound recipes. Each function returns a mono float array at dsp.SR.

Loops (sirens, engines, tyres, road, wind, ambience, static, lock tone,
horns) are exactly periodic; one-shots end in silence. Everything is
original synthesis: oscillators, shaped noise and damped resonances.
"""

import numpy as np

import dsp
from dsp import SR

# --------------------------------------------------------------------------
# Sirens (electronic siren driver into a horn speaker)
# --------------------------------------------------------------------------

SPEAKER = dsp.chain(dsp.bandpass(380, 5200, 2), dsp.peak(1500, 0.8, 5), dsp.peak(3100, 0.5, 2))


def _siren_wave(phase: np.ndarray, hardness: float) -> np.ndarray:
    """Square-ish siren driver: saturated sine plus a little 2nd harmonic."""
    w = np.tanh(hardness * np.sin(phase)) / np.tanh(hardness)
    return w + 0.12 * np.sin(2 * phase + 0.4)


def _sweep_curve(n: int, period_s: float, lo: float, hi: float, rise: float, curve: float) -> np.ndarray:
    """Periodic up/down sweep: `rise` = fraction of a period spent rising."""
    periods = max(1, round(n / (SR * period_s)))
    u = (np.arange(n) * periods / n) % 1.0
    up = np.clip(u / rise, 0, 1)
    down = np.clip((1 - u) / (1 - rise), 0, 1)
    shape = np.where(u < rise, up, down) ** curve
    return lo * (hi / lo) ** shape


def siren(name: str, kind: str) -> np.ndarray:
    r = dsp.rng(name)
    if kind == "wail":
        n = int(SR * 4.4)
        f = _sweep_curve(n, 4.4, 620, 1420, 0.55, 0.85)
        x = _siren_wave(dsp.periodic_phase(f), 2.2)
    elif kind == "yelp":
        n = int(SR * 0.33 * 12)
        f = _sweep_curve(n, 0.33, 680, 1520, 0.5, 0.9)
        x = _siren_wave(dsp.periodic_phase(f), 2.4)
    elif kind == "phaser":
        n = int(SR * 0.105 * 30)
        f = _sweep_curve(n, 0.105, 820, 1720, 0.5, 1.0)
        x = _siren_wave(dsp.periodic_phase(f), 2.8)
    elif kind == "hilo":
        n = int(SR * 1.3 * 2)
        u = (np.arange(n) * 2 / n) % 1.0
        # two tones with short glides so the step does not click
        step = np.clip((np.abs(u - 0.5) - 0.24) / 0.02, -1, 1) * 0.5 + 0.5
        f = 760 + (980 - 760) * step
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
# Engines: exhaust pulses placed at firing times, convolved with a pipe response
# --------------------------------------------------------------------------

PROFILES = {
    # cylinders, pipe resonances (Hz, decay s, gain), timing spread, amplitude spread,
    # drive, tone lowpass (Hz), turbo whistle level, intake noise level
    "i4_compact": dict(cyl=4, res=[(140, 0.012, 1.0), (420, 0.006, 0.5), (1100, 0.003, 0.25)], spread=0.01, amp=0.08, drive=1.8, lp=5200, turbo=0.0, intake=0.10),
    "v6_sedan": dict(cyl=6, res=[(110, 0.016, 1.0), (330, 0.008, 0.45), (900, 0.004, 0.2)], spread=0.012, amp=0.07, drive=1.6, lp=4600, turbo=0.0, intake=0.08),
    "v8_sedan": dict(cyl=8, res=[(85, 0.022, 1.0), (260, 0.01, 0.4), (700, 0.004, 0.18)], spread=0.035, amp=0.16, drive=1.7, lp=4000, turbo=0.0, intake=0.07),
    "v8_muscle": dict(cyl=8, res=[(70, 0.028, 1.0), (210, 0.012, 0.5), (560, 0.005, 0.25)], spread=0.05, amp=0.22, drive=2.3, lp=3600, turbo=0.0, intake=0.06),
    "v6_turbo": dict(cyl=6, res=[(120, 0.014, 1.0), (380, 0.007, 0.45), (1000, 0.004, 0.22)], spread=0.012, amp=0.06, drive=1.5, lp=5000, turbo=0.05, intake=0.12),
    "v12_exotic": dict(cyl=12, res=[(160, 0.01, 1.0), (520, 0.006, 0.55), (1400, 0.003, 0.3)], spread=0.006, amp=0.04, drive=1.9, lp=7000, turbo=0.0, intake=0.09),
}

# reference RPM of the low / mid / high loops per profile
ENGINE_BANDS = {
    "i4_compact": (1500, 3800, 6200),
    "v6_sedan": (1400, 3500, 5800),
    "v8_sedan": (1200, 3200, 5600),
    "v8_muscle": (1100, 3000, 5500),
    "v6_turbo": (1500, 4000, 6500),
    "v12_exotic": (2000, 5000, 8000),
}


def engine_loop_length(rpm: float, seconds: float = 2.0):
    """Samples and exact rpm for a loop holding whole engine cycles."""
    cycle_hz = rpm / 120.0  # four-stroke: one cycle every two revolutions
    cycles = max(4, round(seconds * cycle_hz))
    n = round(cycles * SR / cycle_hz)
    exact_rpm = cycles * SR / n * 120.0
    return n, cycles, exact_rpm


def engine(name: str, profile: str, band: int) -> np.ndarray:
    p = PROFILES[profile]
    r = dsp.rng(name)
    rpm = ENGINE_BANDS[profile][band]
    n, cycles, _ = engine_loop_length(rpm)
    load = (0.55, 0.8, 1.0)[band]

    # one exhaust pulse response: damped resonances plus a short noise burst
    m = int(SR * 0.06)
    t = np.arange(m) / SR
    pulse = np.zeros(m)
    for f, tau, g in p["res"]:
        pulse += g * np.sin(2 * np.pi * f * t) * np.exp(-t / tau)
    burst = r.standard_normal(m) * np.exp(-t / 0.0025) * 0.35
    pulse += burst
    pulse *= np.clip(t / 0.0008, 0, 1)

    # fixed per-cylinder character (same every cycle) + cycle-to-cycle jitter
    cyl = p["cyl"]
    base = np.arange(cyl) / cyl
    offsets = r.uniform(-p["spread"], p["spread"], cyl)
    amps = 1 + r.uniform(-p["amp"], p["amp"], cyl)
    buf = np.zeros(n)
    period = n / cycles
    for c in range(cycles):
        jitter = r.normal(0, 0.03, cyl)
        for j in range(cyl):
            at = int(round((c + base[j] + offsets[j]) * period)) % n
            dsp.place(buf, pulse, at, amps[j] * (1 + jitter[j]))

    # intake / mechanical noise riding on the firing rhythm
    fire = np.abs(buf)
    fire = dsp.shape(fire, dsp.lowpass(rpm / 60 * cyl / 2 * 1.5, 2))
    fire = fire / (np.max(fire) + 1e-12)
    hiss = dsp.shape(dsp.noise(n, r), dsp.bandpass(900, 7000, 2))
    buf = buf / (np.max(np.abs(buf)) + 1e-12)
    x = buf + p["intake"] * (0.4 + load) * hiss * (0.3 + fire)

    x = dsp.drive(x, p["drive"] * (0.8 + 0.4 * load))
    if p["turbo"] > 0:
        whistle_f = dsp.whole_cycles_freq(2500 + 4500 * rpm / 6500, n)
        tt = np.arange(n) / SR
        x += p["turbo"] * (0.5 + load) * np.sin(2 * np.pi * whistle_f * tt) * (1 + 0.1 * dsp.slow_mod(n, r, 5))
        x += p["turbo"] * 0.6 * dsp.shape(dsp.noise(n, r), dsp.bandpass(3000, 9000, 2))
    lp = p["lp"] * (0.75 + 0.35 * band / 2)
    return dsp.shape(x, dsp.chain(dsp.highpass(35, 2), dsp.lowpass(lp, 2)))


def exhaust_pop(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 0.35)
    t = np.arange(n) / SR
    bang = dsp.shape(r.standard_normal(n), dsp.bandpass(120, 3500, 2)) * dsp.env_exp(n, 0.018, 0.0005)
    thump = np.sin(2 * np.pi * r.uniform(70, 110) * t) * dsp.env_exp(n, 0.04, 0.001)
    crackle = np.zeros(n)
    for _ in range(r.integers(2, 5)):
        at = int(r.uniform(0.02, 0.18) * SR)
        click = r.standard_normal(200) * np.exp(-np.arange(200) / 30)
        dsp.place(crackle, click, at, r.uniform(0.3, 0.7), wrap=False)
    return dsp.fade(dsp.drive(bang + 0.8 * thump + crackle, 2.0), 0, 30)


def trans_whine(name: str) -> np.ndarray:
    """Straight-cut gear whine at 4000 rpm (pitch with rpm at runtime)."""
    r = dsp.rng(name)
    n = int(SR * 2.0)
    x = dsp.tone(920, n, [(1, 1.0), (2, 0.35), (3, 0.12)]) * (1 + 0.15 * dsp.slow_mod(n, r, 6))
    x += 0.15 * dsp.shape(dsp.noise(n, r), dsp.bandpass(700, 2600, 2))
    return x


# --------------------------------------------------------------------------
# Tyres, road, wind, suspension, impacts
# --------------------------------------------------------------------------


def tire_squeal(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 3.0)
    x = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(700, 4200, 3), dsp.peak(1500, 0.25, 14), dsp.peak(2300, 0.2, 10)))
    tonal = np.zeros(n)
    f = 1450 * (1 + 0.05 * dsp.slow_mod(n, r, 4))
    ph = dsp.periodic_phase(f)
    tonal = np.sin(ph) + 0.4 * np.sin(2 * ph)
    return x / np.std(x) + 0.8 * tonal * (0.7 + 0.3 * dsp.slow_mod(n, r, 7))


def tire_skid(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 3.0)
    x = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(160, 1400, 2), dsp.peak(420, 0.6, 6)))
    return x * (1 + 0.35 * dsp.slow_mod(n, r, 18))


def road(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 6.0)
    rumble = dsp.shape(dsp.brown(n, r), dsp.chain(dsp.highpass(30, 2), dsp.lowpass(320, 2)))
    hiss = dsp.shape(dsp.noise(n, r), dsp.bandpass(1800, 7000, 2))
    rumble /= np.std(rumble)
    hiss /= np.std(hiss)
    return rumble + 0.25 * hiss


def wind(name: str) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 8.0)
    x = dsp.shape(dsp.pink(n, r), dsp.chain(dsp.bandpass(180, 2600, 2), dsp.peak(700, 1.0, 3)))
    x /= np.std(x)
    gust = 1 + 0.35 * dsp.slow_mod(n, r, 0.8)
    whistle = 0.06 * dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(1800, 2600, 4)))
    return x * gust + whistle / (np.std(whistle) + 1e-12) * 0.2


def suspension_thump(name: str, f: float) -> np.ndarray:
    r = dsp.rng(name)
    n = int(SR * 0.4)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * f * t * (1 - 0.25 * t)) * dsp.env_exp(n, 0.06, 0.002)
    knock = dsp.shape(r.standard_normal(n), dsp.bandpass(200, 2500, 2)) * dsp.env_exp(n, 0.008, 0.0005)
    return dsp.fade(body + 0.4 * knock, 0, 40)


def impact(name: str, size: float) -> np.ndarray:
    """Collision: crunch noise, metal resonances, low body thump. size 0..1."""
    r = dsp.rng(name)
    n = int(SR * (0.5 + 0.9 * size))
    t = np.arange(n) / SR
    crunch = dsp.shape(r.standard_normal(n), dsp.bandpass(300, 6000, 2)) * dsp.env_exp(n, 0.03 + 0.08 * size, 0.0005)
    metal = np.zeros(n)
    for _ in range(6):
        f = r.uniform(400, 2600)
        metal += r.uniform(0.2, 0.6) * np.sin(2 * np.pi * f * t + r.uniform(0, 6)) * np.exp(-t / r.uniform(0.04, 0.2 + 0.3 * size))
    thump = np.sin(2 * np.pi * (55 + 30 * (1 - size)) * t) * dsp.env_exp(n, 0.08 + 0.1 * size, 0.002)
    debris = np.zeros(n)
    for _ in range(int(3 + 10 * size)):
        at = int(r.uniform(0.04, 0.4 + 0.4 * size) * SR)
        bit = r.standard_normal(300) * np.exp(-np.arange(300) / 40)
        dsp.place(debris, bit, at, r.uniform(0.05, 0.25), wrap=False)
    x = crunch + 0.5 * metal + (0.6 + 0.6 * size) * thump + debris
    return dsp.fade(dsp.drive(x, 1.5 + size), 0, 60)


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


# --------------------------------------------------------------------------
# UI cues
# --------------------------------------------------------------------------

SOFT = ((1, 1.0), (2, 0.15), (3, 0.05))


def ui(name: str, kind: str) -> np.ndarray:
    if kind == "click":
        return click(name, 2600, 30)
    if kind == "hover":
        return click(name, 3400, 18)
    if kind == "confirm":
        return beeps(name, [(880, 0.07), (1320, 0.12)], 0.015, SOFT)
    if kind == "error":
        return beeps(name, [(220, 0.11), (185, 0.16)], 0.02, ((1, 1.0), (3, 0.3), (5, 0.15)))
    if kind == "toast":
        return beeps(name, [(1046, 0.09), (1568, 0.18)], 0.0, SOFT)
    if kind == "reward":
        return beeps(name, [(784, 0.07), (988, 0.07), (1175, 0.07), (1568, 0.22)], 0.01, SOFT)
    if kind == "rankup":
        return beeps(name, [(523, 0.1), (659, 0.1), (784, 0.1), (1046, 0.35)], 0.02, ((1, 1.0), (2, 0.3), (3, 0.12)))
    if kind == "purchase":
        return beeps(name, [(1318, 0.05), (1760, 0.05), (2637, 0.16)], 0.005, SOFT)
    if kind == "countdown":
        return beeps(name, [(880, 0.16)], 0.0, SOFT)
    if kind == "go":
        return beeps(name, [(1760, 0.38)], 0.0, SOFT)
    raise ValueError(kind)


def fade_short(x: np.ndarray) -> np.ndarray:
    """Soft edges for a short one-shot cut from a loop recipe."""
    return dsp.fade(x, 3, 40)
