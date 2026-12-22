"""Engine loops: a small physical model, rendered offline (numpy only).

Each loop is one engine at one fixed RPM and load, exactly periodic so it loops
without a seam. The runtime (src/shared/Audio/EngineModel.luau) cross-fades
six loops per profile and pitches them by rpm / refRpm:

    idle      no load at idle rpm, with the cam "lope" (slow rhythmic pulse)
    low/mid/high      on throttle (full load) at three rpms
    off_low/off_high  off throttle (overrun) at two rpms: weak combustion,
                      closed-throttle intake hiss, afterfire pops

How a loop is made
  1. Firing times. The crank angle of every cylinder comes from the firing
     order of the layout (cross-plane V8: banks fire L R R L R L L R, so each
     bank sees uneven 90/180/270 degree gaps = the V8 burble; flat-plane V8,
     V10, V12 alternate banks evenly = rasp / shriek / silk). The engine
     phase is integrated from an rpm curve (steady, or wobbling with the lope
     at idle) and nudged to a whole number of cycles in the loop.
  2. Combustion. Each event is a blowdown pulse (gamma shape, width ~1/rpm)
     with cycle-to-cycle timing and amplitude jitter, a fixed per-cylinder
     character, the lope envelope at idle (strong and weak cycles, a stumble
     once per lope period) and afterfire pops off throttle.
  3. Exhaust. Each bank's pulse train goes through its own pipe: a causal
     comb (wave reflected in the pipe; resonances every 1 / delay), resonant
     peaks (headers, resonator, muffler chambers), the muffler low-pass
     (opens with load) and the tailpipe radiation high-pass. Banks mix through
     an X/H-pipe crossover. Turbocharged profiles damp the pulses (turbine).
  4. Intake. A noise burst per intake stroke through the airbox resonances
     (induction roar, grows with load); off throttle a steady narrow-band
     hiss from the closed throttle plate.
  5. Mechanical. Valve-train ticks at every valve closing (3-8 kHz ringing)
     and a faint timing-chain whine at a high crank order.
  6. Saturation (tanh, more with load), a gentle tilt and band limits.

Filtering is done on the spectrum of the whole periodic buffer, so every
response wraps around the loop end: the buffer stays exactly periodic.
"""

import numpy as np

import dsp
from dsp import SR

# --------------------------------------------------------------------------
# Firing patterns: (crank angle in degrees of the 720 degree cycle, bank)
# --------------------------------------------------------------------------


def firing(layout: str):
    if layout == "inline4":
        return [(a, 0) for a in (0, 180, 360, 540)]
    if layout == "v6":
        return [(i * 120, i % 2) for i in range(6)]
    if layout == "v8_cross":
        # firing order 1-8-4-3-6-5-7-2 with odd cylinders on the left bank
        banks = (0, 1, 1, 0, 1, 0, 0, 1)
        return [(i * 90, banks[i]) for i in range(8)]
    if layout == "v8_flat":
        return [(i * 90, i % 2) for i in range(8)]
    if layout == "v10":
        return [(i * 72, i % 2) for i in range(10)]
    if layout == "v12":
        return [(i * 60, i % 2) for i in range(12)]
    raise ValueError(layout)


# --------------------------------------------------------------------------
# Profiles
# --------------------------------------------------------------------------
# pipes: per bank (delay ms, reflection, [(Hz, Q, gain dB)]) ; muffler: low-pass
# Hz at full load ; radiate: tailpipe high-pass Hz ; pulse: blowdown time
# constant in ms at 1000 rpm ; edge: pulse front in ms ; intake: (level, [(Hz, Q, dB)]) ; mech: valve
# tick level ; jitter: (timing as a share of the firing gap, amplitude) ;
# lope: idle lope depth (0 = smooth idle, 1 = big cam) ; drive: saturation ;
# crackle: afterfire pops per second in the off-throttle loops ; turbo: how
# much a turbine damps the exhaust pulses (0..1) ; tilt: dB/octave above 1 kHz.

PROFILES = {
    # Compact four (Dart): thin, buzzy, intake-heavy, small pipe
    "i4_compact": dict(
        layout="inline4", idle=850, redline=6900,
        pipes=[(4.6, 0.35, [(170, 2.0, 6), (520, 2.5, 4), (1300, 2.0, 2)])],
        crossover=0.0, muffler=3000, radiate=110, pulse=2.4, edge=0.22,
        intake=(0.30, [(380, 2.5, 8), (1150, 3.0, 5)]), mech=0.05,
        jitter=(0.010, 0.05), lope=0.08, drive=1.9, crackle=0.3, turbo=0.0, tilt=0.5,
    ),
    # Full-size V6 sedan (Sentinel): smooth, muted, refined
    "v6_sedan": dict(
        layout="v6", idle=800, redline=6300,
        pipes=[(5.6, 0.30, [(120, 2.0, 6), (360, 2.5, 3), (950, 2.0, 1)]),
               (5.9, 0.30, [(128, 2.0, 6), (380, 2.5, 3), (990, 2.0, 1)])],
        crossover=0.5, muffler=1900, radiate=90, pulse=2.8, edge=0.30,
        intake=(0.18, [(300, 2.5, 7), (880, 3.0, 3)]), mech=0.04,
        jitter=(0.008, 0.04), lope=0.10, drive=1.5, crackle=0.2, turbo=0.0, tilt=-0.5,
    ),
    # Turbo V6 sport sedan (Vantage, Stratos): damped pulses, whooshy intake
    "v6_turbo": dict(
        layout="v6", idle=800, redline=6900,
        pipes=[(5.0, 0.30, [(140, 2.0, 6), (420, 2.5, 4), (1100, 2.0, 2)]),
               (5.3, 0.30, [(148, 2.0, 6), (440, 2.5, 4), (1150, 2.0, 2)])],
        crossover=0.6, muffler=2600, radiate=100, pulse=2.4, edge=0.28,
        intake=(0.28, [(420, 2.0, 7), (1600, 2.5, 5)]), mech=0.04,
        jitter=(0.008, 0.04), lope=0.10, drive=1.6, crackle=1.0, turbo=0.5, tilt=0.0,
    ),
    # Utility / highway SUV (Outrider): big V8, low muffler, cabin drone, intake roar
    "v8_suv": dict(
        layout="v8_cross", idle=750, redline=6200,
        pipes=[(7.0, 0.40, [(78, 1.8, 7), (112, 3.5, 4), (240, 2.5, 3)]),
               (7.4, 0.40, [(82, 1.8, 7), (118, 3.5, 4), (252, 2.5, 3)])],
        crossover=0.35, muffler=1500, radiate=70, pulse=3.6, edge=0.34,
        intake=(0.32, [(220, 2.0, 8), (700, 2.5, 4)]), mech=0.05,
        jitter=(0.010, 0.06), lope=0.22, drive=1.6, crackle=0.4, turbo=0.3, tilt=-1.0,
    ),
    # V8 pursuit sedan (Sentinel PI, Warden): the police V8 burble
    "v8_sedan": dict(
        layout="v8_cross", idle=800, redline=6600,
        pipes=[(6.2, 0.45, [(95, 2.0, 6), (300, 3.0, 3), (780, 2.5, 1)]),
               (6.7, 0.45, [(103, 2.0, 6), (322, 3.0, 3), (820, 2.5, 1)])],
        crossover=0.2, muffler=2600, radiate=85, pulse=3.2, edge=0.24,
        intake=(0.20, [(260, 2.5, 7), (900, 3.0, 3)]), mech=0.05,
        jitter=(0.012, 0.07), lope=0.35, drive=1.7, crackle=1.2, turbo=0.0, tilt=0.0,
    ),
    # Muscle V8 (Fury, Warden SRX, Fury Interceptor): big cam, true duals, crackle
    "v8_muscle": dict(
        layout="v8_cross", idle=780, redline=7000,
        pipes=[(7.6, 0.55, [(70, 1.8, 7), (225, 2.5, 4), (600, 2.5, 2)]),
               (8.3, 0.55, [(76, 1.8, 7), (240, 2.5, 4), (640, 2.5, 2)])],
        crossover=0.0, muffler=3300, radiate=70, pulse=3.6, edge=0.20,
        intake=(0.22, [(230, 2.5, 7), (820, 3.0, 4)]), mech=0.06,
        jitter=(0.016, 0.10), lope=0.85, drive=2.3, crackle=4.0, turbo=0.0, tilt=0.5,
    ),
    # Mid-engine V10 supercar (Vantor): light flywheel, high-order shriek
    "v10_super": dict(
        layout="v10", idle=1000, redline=8600,
        pipes=[(3.4, 0.45, [(230, 2.0, 6), (680, 2.5, 5), (1550, 2.5, 3)]),
               (3.6, 0.45, [(242, 2.0, 6), (710, 2.5, 5), (1620, 2.5, 3)])],
        crossover=0.4, muffler=6500, radiate=120, pulse=1.7, edge=0.12,
        intake=(0.30, [(600, 2.0, 6), (1250, 3.0, 7)]), mech=0.06,
        jitter=(0.008, 0.05), lope=0.25, drive=2.0, crackle=5.0, turbo=0.0, tilt=2.5,
    ),
    # Front-engine V12 grand tourer (Kestrel): silk, rich upper harmonics
    "v12_exotic": dict(
        layout="v12", idle=900, redline=7600,
        pipes=[(4.0, 0.40, [(180, 2.0, 6), (560, 2.5, 4), (1400, 2.5, 3)]),
               (4.2, 0.40, [(188, 2.0, 6), (585, 2.5, 4), (1460, 2.5, 3)])],
        crossover=0.5, muffler=5500, radiate=110, pulse=1.9, edge=0.14,
        intake=(0.24, [(480, 2.0, 6), (1500, 3.0, 4)]), mech=0.04,
        jitter=(0.006, 0.04), lope=0.12, drive=1.9, crackle=2.0, turbo=0.0, tilt=1.5,
    ),
    # AWD hypercar (Apex): flat-plane twin-turbo V8, raspy and dense
    "v8_hyper": dict(
        layout="v8_flat", idle=900, redline=8000,
        pipes=[(3.8, 0.40, [(160, 2.0, 6), (480, 2.5, 5), (1250, 2.5, 3)]),
               (4.0, 0.40, [(168, 2.0, 6), (500, 2.5, 5), (1300, 2.5, 3)])],
        crossover=0.3, muffler=4600, radiate=110, pulse=2.0, edge=0.15,
        intake=(0.30, [(520, 2.0, 6), (1800, 2.5, 6)]), mech=0.05,
        jitter=(0.008, 0.05), lope=0.30, drive=2.1, crackle=3.5, turbo=0.4, tilt=1.5,
    ),
}

LAYERS = ("idle", "low", "mid", "high", "off_low", "off_high")
LOPE_PERIOD = 1.4  # seconds: the reference idle pulses about every 1.4 s
LOOP_SECONDS = 3.0  # on/off loops; idle holds three lope periods (4.2 s)


def layer_rpms(profile: str) -> dict:
    """Reference rpm of every layer: idle at idle; low/mid/high spaced
    geometrically from 2.1 x idle to 0.8 x redline; the two overrun loops
    between them. Runtime pitch = rpm / ref stays within about 0.7..1.4."""
    p = PROFILES[profile]
    idle, redline = p["idle"], p["redline"]
    low = 2.1 * idle
    high = 0.8 * redline
    mid = (low * high) ** 0.5
    return {
        "idle": idle,
        "low": low,
        "mid": mid,
        "high": high,
        "off_low": low * 1.15,
        "off_high": (mid * high) ** 0.5 * 1.05,
    }


def loop_length(rpm: float, seconds: float):
    """(samples, cycles, exact rpm) for a loop of whole four-stroke cycles."""
    cycle_hz = rpm / 120.0
    cycles = max(4, round(seconds * cycle_hz))
    n = round(cycles * SR / cycle_hz)
    return n, cycles, cycles * SR / n * 120.0


def exact_rpm(profile: str, layer: str) -> float:
    rpm = layer_rpms(profile)[layer]
    seconds = 3 * LOPE_PERIOD if layer == "idle" else LOOP_SECONDS
    return loop_length(rpm, seconds)[2]


# --------------------------------------------------------------------------
# Causal frequency responses evaluated on the FFT grid (s = j 2 pi f)
# --------------------------------------------------------------------------


def _s(f):
    return 2j * np.pi * f


def resonator(f, f0, q, gain_db):
    """Peaking resonance: 1 + (G - 1) * bandpass, causal second order."""
    g = 10 ** (gain_db / 20)
    w0 = 2 * np.pi * f0
    s = _s(f)
    bp = (s / (q * w0)) / (1 + s / (q * w0) + (s / w0) ** 2)
    return 1 + (g - 1) * bp


def lowpass2(f, fc, q=0.707):
    w0 = 2 * np.pi * fc
    s = _s(f)
    return 1 / (1 + s / (q * w0) + (s / w0) ** 2)


def highpass1(f, fc):
    s = _s(f) / (2 * np.pi * fc)
    return s / (1 + s)


def comb(f, delay_ms, refl):
    """A wave bouncing in a pipe: resonances every 1000 / delay_ms Hz.
    Normalised so the peaks have unit gain."""
    return (1 - refl) / (1 - refl * np.exp(-_s(f) * delay_ms / 1000))


def tilt(f, db_per_octave):
    return np.where(f > 1000, (f / 1000) ** (db_per_octave / 6.02), 1.0)


def apply(x, response):
    spectrum = np.fft.rfft(x)
    f = dsp.freqs(len(x))
    f[0] = 1e-3
    return np.fft.irfft(spectrum * response(f), len(x))


# --------------------------------------------------------------------------
# Rendering
# --------------------------------------------------------------------------


def _pulse(tau_s: float, frac: float, rise_s: float = 0.00015):
    """Blowdown pressure pulse starting `frac` samples late: a steep front
    (the exhaust valve cracking open, `rise_s`) and an exponential decay
    (`tau_s`). The steep front is what puts harmonics up to a few kHz."""
    m = int(tau_s * SR * 7) + 4
    t = np.maximum((np.arange(m) - frac) / SR, 0)
    wave = (1 - np.exp(-t / rise_s)) * np.exp(-t / tau_s)
    return wave / (np.max(wave) + 1e-12)


def _place(buf, wave, at: float, gain: float):
    start = int(np.floor(at))
    dsp.place(buf, wave, start, gain)


def render(name: str, profile: str, layer: str) -> np.ndarray:
    p = PROFILES[profile]
    r = dsp.rng(name)
    idle = layer == "idle"
    off = layer.startswith("off")
    rpm = layer_rpms(profile)[layer]
    seconds = 3 * LOPE_PERIOD if idle else LOOP_SECONDS
    n, cycles, rpm_exact = loop_length(rpm, seconds)
    load = 0.15 if idle else (0.0 if off else 1.0)

    # 1. engine phase (cycles) with the lope wobble at idle ------------------
    t = np.arange(n) / SR
    lope = p["lope"] if idle else 0.0
    lope_hz = dsp.whole_cycles_freq(1 / LOPE_PERIOD, n)
    phi1, phi2 = r.uniform(0, 2 * np.pi, 2)
    lope_wave = 0.65 * np.sin(2 * np.pi * lope_hz * t + phi1) + 0.35 * np.sin(4 * np.pi * lope_hz * t + phi2)
    cycle_hz = rpm_exact / 120.0 * (1 + 0.045 * lope * np.sin(2 * np.pi * lope_hz * t + phi1 - 0.7))
    phase = dsp.periodic_phase(cycle_hz) / (2 * np.pi)  # cycles, whole number over the loop
    total = phase[-1] + (phase[-1] - phase[-2])
    cycles = int(round(total))

    # 2. combustion events ---------------------------------------------------
    pattern = firing(p["layout"])
    cyl = len(pattern)
    banks = 1 + max(b for _, b in pattern)
    gap = n / cycles / cyl  # samples between firings
    jt, ja = p["jitter"]
    jt *= 2.2 if idle else (1.6 if off else 1.0)
    ja *= 2.0 if idle else (2.5 if off else 1.0)
    cyl_offset = r.uniform(-1, 1, cyl) * jt * 0.8
    cyl_amp = 1 + r.uniform(-1, 1, cyl) * ja * 0.8
    targets = []
    for c in range(cycles):
        for j, (angle, bank) in enumerate(pattern):
            targets.append((c + angle / 720.0, j, bank))
    marks = np.array([x[0] for x in targets])
    sample_of = np.interp(marks, np.concatenate([phase, [total]]), np.arange(n + 1))
    rpm_now = np.interp(sample_of % n, np.arange(n), cycle_hz) * 120.0
    tau_base = p["pulse"] / 1000 * (1000.0 / rpm_exact) ** 0.75 * (1.35 if off else 1.0)
    rise = p["edge"] / 1000 * (1.0 if not off else 1.8) * (1.3 if idle else 1.0)

    trains = [np.zeros(n) for _ in range(banks)]
    intake = np.zeros(n)
    ticks = np.zeros(n)
    tick_wave = np.sin(2 * np.pi * 5200 * np.arange(40) / SR) * np.exp(-np.arange(40) / 7.0)
    stumble_cycle = set(int(round(k * cycles / 3 + r.uniform(0, 0.3) * cycles / 3)) % cycles for k in range(3))
    strength = (0.55 + 0.45 * load) if not off else 0.22
    for (mark, j, bank), at, rn in zip(targets, sample_of, rpm_now):
        cyc = int(mark)
        a = strength * cyl_amp[j] * (1 + r.normal(0, ja))
        if idle:
            env = 1 + lope * lope_wave[int(at) % n]
            if cyc in stumble_cycle and j in (1, 5 % cyl):
                env *= 1 - 0.55 * lope
            a *= max(env, 0.25)
        when = at + (cyl_offset[j] + r.normal(0, jt)) * gap
        tau = tau_base * (rpm_exact / rn) ** 0.75
        frac = when - np.floor(when)
        _place(trains[bank], _pulse(tau, frac, rise), when % n, max(a, 0.02))
        # intake stroke half a cycle earlier: a turbulent burst through the airbox
        burst_len = int(min(0.25 * n / cycles, 0.006 * SR)) + 8
        burst = r.standard_normal(burst_len) * np.exp(-np.arange(burst_len) / (burst_len / 4))
        dsp.place(intake, burst, int(when - 0.5 * n / cycles) % n, (0.2 + load) * (0.7 + 0.3 * r.random()))
        # valve closings: two light ticks per cylinder per cycle
        for k in (0.31, 0.62):
            dsp.place(ticks, tick_wave, int(when + k * n / cycles / 2) % n, 0.5 + 0.5 * r.random())

    # afterfire pops off throttle: strong, late, irregular
    if off and p["crackle"] > 0:
        count = r.poisson(p["crackle"] * seconds)
        for _ in range(count):
            # (kept off the loop boundary so the seam window is a typical one)
            at = r.uniform(0.15 * SR, n - 0.25 * SR)
            bank = int(r.integers(0, banks))
            _place(trains[bank], _pulse(tau_base * 0.8, at - np.floor(at)), at, r.uniform(1.2, 2.6))
            crack = r.standard_normal(220) * np.exp(-np.arange(220) / 30.0)
            dsp.place(trains[bank], crack, int(at), r.uniform(0.15, 0.45))

    # 3. exhaust: each bank through its pipe --------------------------------
    muffler_fc = p["muffler"] * (0.55 + 0.45 * load) * (1.1 if off else 1.0)

    def primary(f, bank):
        delay, refl, peaks = p["pipes"][min(bank, len(p["pipes"]) - 1)]
        h = comb(f, delay, refl * (1 - 0.5 * p["turbo"]))
        for f0, q, g in peaks:
            h = h * resonator(f, f0, q, g)
        return h

    def tail(f):
        h = lowpass2(f, muffler_fc, 0.8) * highpass1(f, p["radiate"])
        if p["turbo"] > 0:
            h = h * (1 - p["turbo"] + p["turbo"] * lowpass2(f, 1400, 0.7))
        return h

    # Each bank keeps its own pipe (the asymmetry is the V8 burble); an X/H
    # crossover blends the two responses and evens the sound out.
    x_over = p["crossover"] if banks == 2 else 0.0
    exhaust_sig = np.zeros(n)
    for b in range(banks):
        other = (b + 1) % banks

        def exhaust(f, b=b, other=other):
            return ((1 - x_over) * primary(f, b) + x_over * primary(f, other)) * tail(f)

        exhaust_sig += apply(trains[b], exhaust)
    exhaust_sig /= np.std(exhaust_sig) + 1e-12

    # 4. intake: roar on throttle, closed-plate hiss off throttle -----------
    level, peaks = p["intake"]

    def airbox(f, peaks=peaks):
        # turbulent air is dark: a 1/f slope above the airbox resonances
        h = highpass1(f, 120) * lowpass2(f, 1100, 0.6) * lowpass2(f, 4500, 0.7)
        for f0, q, g in peaks:
            h = h * resonator(f, f0, q, g)
        return h

    intake_sig = apply(intake, airbox)
    intake_sig /= np.std(intake_sig) + 1e-12
    if off:
        hiss = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(1500, 3600, 3), dsp.peak(2300, 0.3, 6)))
        intake_sig = 0.35 * intake_sig + 0.9 * hiss / (np.std(hiss) + 1e-12)
    intake_gain = level * ((0.35 + 0.9 * load) if not off else 0.6) * (1 + 0.6 * p["turbo"])

    # 5. mechanical: valve ticks and a faint chain whine ---------------------
    ticks_sig = apply(ticks, lambda f: resonator(f, 6500, 3.0, 6) * highpass1(f, 2500))
    ticks_sig /= np.std(ticks_sig) + 1e-12
    whine_f = dsp.whole_cycles_freq(rpm_exact / 60 * 23, n)
    whine = np.sin(2 * np.pi * whine_f * t)
    mech_gain = 0.45 * p["mech"] * (1.4 if idle else 1.0)

    x = exhaust_sig + intake_gain * intake_sig + mech_gain * ticks_sig + 0.008 * whine

    # 6. saturation, tilt, band limits ---------------------------------------
    x = dsp.drive(x, p["drive"] * (0.75 + 0.45 * load))
    lp = min(16000, 7000 + 4 * p["muffler"])
    x = apply(x, lambda f: highpass1(f, 28) * highpass1(f, 28) * lowpass2(f, lp, 0.7) * tilt(f, p["tilt"]))
    return x


def turbo_whistle(name: str) -> np.ndarray:
    """Compressor whistle at full boost (runtime pitch follows boost): blade-pass
    tone with a breathy band of air noise and slow flutter."""
    r = dsp.rng(name)
    n = int(SR * 2.0)
    t = np.arange(n) / SR
    f0 = dsp.whole_cycles_freq(3700, n)
    tone = np.sin(2 * np.pi * f0 * t) + 0.35 * np.sin(2 * np.pi * 2 * f0 * t + 0.6)
    tone *= 1 + 0.08 * dsp.slow_mod(n, r, 7)
    air = dsp.shape(dsp.noise(n, r), dsp.chain(dsp.bandpass(1800, 7000, 2), dsp.peak(f0, 0.15, 10)))
    air /= np.std(air) + 1e-12
    return 0.8 * tone + 0.45 * air


def turbo_blowoff(name: str) -> np.ndarray:
    """Blow-off valve on lift-off: a fast hiss with a short flutter."""
    r = dsp.rng(name)
    n = int(SR * 0.65)
    t = np.arange(n) / SR
    hiss = dsp.shape(r.standard_normal(n), dsp.chain(dsp.bandpass(900, 9000, 2), dsp.peak(3200, 0.6, 6)))
    env = np.clip(t / 0.008, 0, 1) * np.exp(-t / 0.16)
    flutter = 1 - 0.45 * (0.5 + 0.5 * np.sin(2 * np.pi * (34 - 20 * t) * t)) * np.exp(-t / 0.12)
    whoosh = dsp.shape(r.standard_normal(n), dsp.bandpass(200, 1200, 2)) * np.exp(-t / 0.08) * 0.4
    return dsp.fade(hiss * env * flutter + whoosh, 0, 40)


def supercharger_whine(name: str) -> np.ndarray:
    """Roots-type blower at 4000 crank rpm (runtime pitch = rpm / 4000): lobe-pass
    whine with harmonics, rotor beat and a little air noise."""
    r = dsp.rng(name)
    n = int(SR * 2.0)
    t = np.arange(n) / SR
    f0 = dsp.whole_cycles_freq(4000 / 60 * 2.3 * 6, n)  # pulley 2.3:1, three-lobe rotors x2
    beat = dsp.whole_cycles_freq(4000 / 60 * 2.3, n)
    x = (np.sin(2 * np.pi * f0 * t) + 0.45 * np.sin(4 * np.pi * f0 * t + 0.3) + 0.15 * np.sin(6 * np.pi * f0 * t))
    x *= 1 + 0.12 * np.sin(2 * np.pi * beat * t)
    air = dsp.shape(dsp.noise(n, r), dsp.bandpass(1500, 6000, 2))
    return x + 0.25 * air / (np.std(air) + 1e-12)


def exhaust_pop(name: str) -> np.ndarray:
    """One afterfire pop / shift bark: a sharp pressure pulse through a short
    pipe, a low thump and a few crackles."""
    r = dsp.rng(name)
    n = int(SR * 0.4)
    t = np.arange(n) / SR
    pulse = np.zeros(n)
    dsp.place(pulse, _pulse(0.0012, 0.0), 0, 1.0, wrap=False)
    for _ in range(int(r.integers(2, 6))):
        at = int(r.uniform(0.008, 0.09) * SR)
        dsp.place(pulse, _pulse(r.uniform(0.0004, 0.0009), 0.0), at, r.uniform(0.2, 0.6), wrap=False)
    pipe = lambda f: comb(f, r.uniform(3.0, 5.5), 0.5) * resonator(f, r.uniform(90, 140), 2.0, 8) * highpass1(f, 60) * lowpass2(f, 5000)
    x = apply(np.concatenate([pulse, np.zeros(4096)]), pipe)[:n]
    crackle = dsp.shape(r.standard_normal(n), dsp.bandpass(1500, 8000, 2)) * np.exp(-t / 0.012) * 0.25
    return dsp.fade(dsp.drive(x / (np.max(np.abs(x)) + 1e-12) + crackle, 1.8), 0, 30)
