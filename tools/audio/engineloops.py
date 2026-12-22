"""Engine loops from recordings: seven loops per engine bank.

    idle                  steady idle
    low / mid / high / top   pulling, at four engine speeds
    off_low / off_high    overrun, at two engine speeds

How a loop is made
  1. enginetrack.py gives the engine's cycle phase over time for each pass of
     enginesources.py (the passes are clips in tools/audio/sources).
  2. The stretches of the passes that lie near the wanted rpm are resampled
     along that phase, so the engine turns at exactly one rpm. Nothing is
     resynthesised: every sample comes from the recording, including the
     rasp, rattle and cycle-to-cycle variation between the harmonics.
  3. The slow level envelope (a pull gets louder) is flattened, and takes from
     several passes are matched to their common spectrum.
  4. The takes are chained, each join placed where the two waveforms agree best
     within one engine cycle (720 degrees), and the loop is closed in the same
     way, so there is no seam in level, pitch or firing order.

Honest labels (`origin`, shown in assets/audio/manifest.json and SOURCES.md):
  recording   the bank's own engine type, resampled by at most 20 %
  stretched   the bank's own engine type, resampled further, with the
              recording's formants put back
  derived     made from recordings of another engine (named in `takes`)
"""

import functools
import os

import numpy as np

import dsp
import enginesources
import enginetrack

SR = dsp.SR
HERE = os.path.dirname(os.path.abspath(__file__))
LAYERS = ("idle", "low", "mid", "high", "top", "off_low", "off_high")


def L(ref, takes, at=None, tol=0.12, **kw):
    """One loop at `ref` rpm from `takes` (pass names), using the parts of the
    passes within `tol` (share) of `at` rpm (default: ref). Options: `voice`
    share of the bank's voice imposed on foreign takes (0..1), `noise` share of
    the non-periodic part kept below / above 250 Hz, `twin` a second engine
    half this share of a cycle later, `origin`, `seconds`."""
    return dict(ref=ref, takes=takes, at=at or ref, tol=tol, **kw)


# bank -> voice passes (the tone the bank must keep) and layers
BANKS = {
    # Crown Victoria, Tahoe, Charger, Mustang, Corvette: naturally aspirated cross-plane V8
    "v8": dict(voice=("mus_on1", "mus_on2"), layers=dict(
        idle=L(714, ["mus_idle85"], tol=0.06, seconds=5.5),
        low=L(1750, ["mus_idle", "mus_on1", "mus_on2"], tol=0.14),
        mid=L(2950, ["mus_on1", "mus_on2"], tol=0.13),
        high=L(4500, ["dyno_on1", "dyno_on2"], tol=0.12, voice=0.55),
        top=L(6350, ["dyno_on1", "dyno_on2"], tol=0.11, voice=0.4),
        off_low=L(2250, ["mus_off1"], tol=0.2),
        off_high=L(4600, ["dyno_off1", "dyno_off2"], tol=0.16, voice=0.55),
    )),
    # Hellcats, GT500, Durango SRT: supercharged V8 with an open exhaust
    "v8_blown": dict(voice=("rod_wot1", "rod_wot2"), layers=dict(
        idle=L(820, ["rod_idle"], at=1210, tol=0.12, seconds=5.5, origin="stretched"),
        low=L(1650, ["rod_idle"], at=1215, tol=0.12, origin="stretched"),
        mid=L(3350, ["dyno_on2", "dyno_on1"], at=3500, tol=0.12, voice=0.5),
        high=L(5000, ["dyno_on1", "dyno_on2"], tol=0.1, voice=0.5),
        top=L(6500, ["rod_wot1", "rod_wot2"], tol=0.06, seconds=3.4),
        off_low=L(2600, ["dyno_off1", "dyno_off2"], at=3500, tol=0.13, voice=0.4, origin="stretched"),
        off_high=L(5400, ["dyno_off1", "dyno_off2"], tol=0.15, voice=0.4),
    )),
    # M5, RS6, AMG GT, 720S, Urus: twin-turbo V8. No usable recording of one under load: a Maserati V8
    # (not stated to be turbocharged) and a 1700 hp supercharged V8 stand in
    "v8_turbo": dict(voice=("s63_on",), layers=dict(
        idle=L(950, ["mas_idle"], at=1300, tol=0.06, seconds=4.5, origin="derived"),
        low=L(1900, ["mas_on1", "mas_on2", "mas_on3"], tol=0.18, voice=0.35, origin="derived"),
        mid=L(3100, ["mas_on1", "mas_on2", "mas_on3"], tol=0.13, voice=0.35, origin="derived"),
        high=L(4700, ["dyno_on2", "dyno_on1"], tol=0.12, voice=0.6, origin="derived"),
        top=L(6500, ["dyno_on2", "dyno_on1"], tol=0.11, voice=0.5, origin="derived"),
        off_low=L(2200, ["mas_off3", "mas_off2", "mas_off4", "mas_off5", "mas_off1"], tol=0.3, voice=0.3, origin="derived"),
        off_high=L(4500, ["dyno_off2", "dyno_off1"], tol=0.16, voice=0.6, origin="derived"),
    )),
    # M4: straight six
    "i6": dict(voice=("m3_on3", "m3_on5"), layers=dict(
        idle=L(706, ["m3_idle"], tol=0.09, seconds=5.0),
        low=L(1500, ["m3_on1"], tol=0.3),
        mid=L(3100, ["m3_on1", "m3_on7", "m3_on2"], tol=0.16),
        high=L(4800, ["m3_on2", "m3_on3", "m3_on8", "m3_on7"], tol=0.1),
        top=L(6700, ["m3_on4", "m3_on5", "m3_on6"], tol=0.09),
        off_low=L(3200, ["m3_off2"], tol=0.16),
        off_high=L(5200, ["m3_off1", "m3_off3", "m3_off4"], tol=0.12),
    )),
    # V6 patrol cars; with a turbo layer Explorer EcoBoost, GT-R
    "v6": dict(voice=("c43_on1", "c43_on3"), layers=dict(
        idle=L(760, ["c43_idle", "c43_idle2"], at=870, tol=0.08, seconds=3.5),
        low=L(1650, ["c43_on1", "c43_on2", "c43_on3"], tol=0.24),
        mid=L(3000, ["c43_on1", "c43_on2", "c43_on3"], tol=0.16),
        high=L(4500, ["f6v_on1", "f6v_on2"], tol=0.16, voice=0.5),
        top=L(6300, ["f6v_on2", "f6v_hold"], at=6500, tol=0.12, voice=0.5),
        off_low=L(2000, ["c43_off1", "c43_off2", "c43_off3"], tol=0.2),
        off_high=L(4000, ["c43_off1", "c43_off2", "c43_off3"], at=3150, tol=0.14, origin="stretched"),
    )),
    # 911 Turbo S: flat six
    "f6": dict(voice=("por_on1", "por_on2"), layers=dict(
        idle=L(980, ["por_idle"], at=1210, tol=0.08, seconds=4.5, origin="stretched"),
        low=L(1850, ["por_on1", "por_on2"], tol=0.2),
        mid=L(3200, ["por_on1", "por_on2"], tol=0.17),
        high=L(4900, ["m3_on2", "m3_on3", "m3_on8"], tol=0.1, voice=0.8, origin="derived"),
        top=L(6700, ["m3_on5", "m3_on6", "m3_on4"], tol=0.09, voice=0.7, origin="derived"),
        off_low=L(2400, ["por_off1"], tol=0.3),
        off_high=L(4900, ["m3_off1", "m3_off3", "m3_off4"], tol=0.13, voice=0.7, origin="derived"),
    )),
    # WRX STI: turbo flat four (unequal headers up to 2300 rpm, then a dynamometer pull of an FR-S)
    "f4": dict(voice=("wrx_on",), layers=dict(
        idle=L(722, ["wrx_idle"], tol=0.05, seconds=5.0),
        low=L(1850, ["wrx_on"], tol=0.16),
        mid=L(3300, ["frs_on"], tol=0.1, voice=0.3),
        high=L(5000, ["frs_on"], tol=0.09, voice=0.2),
        top=L(6800, ["frs_on"], tol=0.08, voice=0.1),
        off_low=L(1750, ["wrx_off1", "wrx_off2"], tol=0.24),
        off_high=L(4900, ["frs_off"], tol=0.25, voice=0.2, noise=(0.35, 0.8)),
    )),
    # R8, Huracan: V10
    "v10": dict(voice=("lam_on1", "lam_on2"), layers=dict(
        idle=L(802, ["r8_idle"], tol=0.05, seconds=2.2),
        low=L(1950, ["r8_low"], tol=0.06, seconds=4.0),
        mid=L(3600, ["lam_on1", "lam_kick", "r8_hold"], tol=0.2),
        high=L(5700, ["lam_on1", "lam_on2"], tol=0.1),
        top=L(7300, ["lam_on2", "lam_on3", "lam_on1"], tol=0.08),
        off_low=L(2700, ["lam_off", "r8_off1", "lam_blipoff"], tol=0.2),
        off_high=L(5600, ["lam_off", "r8_off1"], tol=0.2),
    )),
    # Aventador: V12 (no open recording of a hard pull exists: the top is two straight sixes 60 degrees apart)
    "v12": dict(voice=("mur_on1", "mur_on2"), layers=dict(
        idle=L(1050, ["mur_idle"], tol=0.07, seconds=4.0),
        low=L(1560, ["mur_low"], tol=0.05, seconds=3.6),
        mid=L(2750, ["mur_mid"], tol=0.09, seconds=3.6),
        high=L(4100, ["mur_on1", "mur_on2"], tol=0.09),
        top=L(6900, ["m3_on4", "m3_on6", "m3_on5"], at=6800, tol=0.09, twin=1 / 12, voice=0.35, origin="derived"),
        off_low=L(2900, ["mur_off2", "mur_off1"], at=3800, tol=0.12, origin="stretched"),
        off_high=L(5400, ["m3_off1", "m3_off3", "m3_off4"], tol=0.12, twin=1 / 12, voice=0.4, origin="derived"),
    )),
    # Chiron: W16 = two V8 banks 45 degrees apart; no open recording exists
    "w16": dict(voice=("s63_on",), layers=dict(
        idle=L(900, ["mas_idle"], at=1300, tol=0.06, seconds=4.5, twin=1 / 16, origin="derived"),
        low=L(1850, ["mas_on3", "mas_on1", "mas_on2"], tol=0.18, twin=1 / 16, voice=0.3, origin="derived"),
        mid=L(3000, ["mas_on3", "mas_on2", "mas_on1"], tol=0.14, twin=1 / 16, voice=0.3, origin="derived"),
        high=L(4500, ["dyno_on2", "dyno_on1"], tol=0.12, twin=1 / 16, voice=0.6, origin="derived"),
        top=L(6200, ["dyno_on2", "dyno_on1"], tol=0.11, twin=1 / 16, voice=0.5, origin="derived"),
        off_low=L(2200, ["mas_off3", "mas_off2", "mas_off4", "mas_off5", "mas_off1"], tol=0.3, twin=1 / 16, voice=0.3, origin="derived"),
        off_high=L(4300, ["dyno_off2", "dyno_off1"], tol=0.16, twin=1 / 16, voice=0.6, origin="derived"),
    )),
}

EDGES = 1000 * 2 ** (np.arange(-15, 13.01, 1) / 3)  # third octaves, 31 Hz .. 20 kHz


@functools.lru_cache(maxsize=None)
def take(name):
    """(samples, Track) of a pass."""
    p = enginesources.PASSES[name]
    x = enginetrack.load(os.path.join(HERE, "sources", name + ".ogg"))
    anchors = [(t - p["t0"], r) for t, r in p["anchors"]]
    rates = [r for _, r in anchors]
    kw = {k: p[k] for k in ("slew", "size", "guide") if k in p}
    if kw.get("guide"):
        kw.setdefault("slew", 20000)
    lo, hi = p.get("lo") or min(rates) * 0.8, p.get("hi") or max(rates) * 1.2
    return x, enginetrack.track(x, p["cyl"], lo, hi, anchors, **kw)


# --------------------------------------------------------------------------
# Spectrum helpers
# --------------------------------------------------------------------------


def bands(x):
    """Third-octave levels (dB, relative to the total) smoothed over an octave."""
    size = min(len(x), 8192)
    hop = max(1, size // 2)
    starts = range(0, max(1, len(x) - size + 1), hop)
    w = np.hanning(size)
    psd = np.mean([np.abs(np.fft.rfft(x[s : s + size] * w, 16384)) ** 2 for s in starts], axis=0)
    f = np.fft.rfftfreq(16384, 1 / SR)
    power = np.array([psd[(f >= c * 2 ** (-1 / 2)) & (f < c * 2 ** (1 / 2))].sum() for c in EDGES])
    return 10 * np.log10(power / psd.sum() + 1e-9)


def equalise(x, gain_db, limit=12.0):
    """Zero-phase gain given at the band centres EDGES (dB)."""
    g = np.clip(gain_db, -limit, limit)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    curve = np.interp(np.log(np.maximum(f, 1)), np.log(EDGES), g)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (curve / 20), len(x))


@functools.lru_cache(maxsize=None)
def voice(bank):
    return np.mean([bands(take(n)[0]) for n in BANKS[bank]["voice"]], axis=0)


def denoise(x, cycle, noise):
    """Keep `noise` = (below, above 250 Hz) of what does not repeat with the
    engine cycle (`cycle` samples): a comb around the harmonics of the cycle."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    j = np.arange(-6, 7)
    w = np.exp(-0.5 * (j / 2.5) ** 2)
    w /= w.sum()
    comb = np.sum(w[:, None] * np.cos(2 * np.pi * np.outer(j, f) * cycle / SR), axis=0)
    floor = noise[0] + (noise[1] - noise[0]) * np.clip(np.log2(np.maximum(f, 1) / 180), 0, 1)
    return np.fft.irfft(np.fft.rfft(x) * (floor + (1 - floor) * np.clip(comb, 0, 1)), len(x))


# --------------------------------------------------------------------------
# Loop building
# --------------------------------------------------------------------------


def _upsample(x, factor=4):
    n = 1 << int(np.ceil(np.log2(len(x))))
    spec = np.fft.rfft(x, n)
    big = np.zeros(n * factor // 2 + 1, complex)
    big[: len(spec)] = spec
    return np.fft.irfft(big, n * factor)[: len(x) * factor] * factor


def stretches(name, at, tol, least=0.12):
    """Time ranges (s) of a pass where the engine turns within tol of `at` rpm."""
    x, tr = take(name)
    edge = 0.02
    t = np.arange(edge, len(x) / SR - edge, 0.005)
    ok = np.abs(np.log(tr.rpm(t) / at)) <= np.log(1 + tol)
    out, start = [], None
    for k, good in enumerate(np.append(ok, False)):
        if good and start is None:
            start = t[k]
        elif not good and start is not None:
            if t[k - 1] - start >= least:
                out.append((start, t[k - 1]))
            start = None
    return out


def warp(name, t0, t1, ref):
    """The stretch t0..t1 of a pass with the engine turning at exactly `ref`."""
    x, tr = take(name)
    cycle = SR * 120.0 / ref
    c0, c1 = tr.phase(t0), tr.phase(t1)
    n = int((c1 - c0) * cycle)
    times = tr.time(c0 + np.arange(n) / cycle)
    ratio = ref / (120 * (c1 - c0) / (t1 - t0))
    a, b = max(0, int(t0 * SR) - 2000), min(len(x), int(t1 * SR) + 2000)
    part = x[a:b]
    if ratio > 1:  # speeding up: nothing may fold over Nyquist
        f = np.fft.rfftfreq(len(part), 1 / SR)
        part = np.fft.irfft(np.fft.rfft(part) / (1 + (f / (0.46 * SR / ratio)) ** 16), len(part))
    fine = _upsample(part)
    y = np.interp((times * SR - a) * 4, np.arange(len(fine)), fine)
    if abs(np.log(ratio)) > np.log(1.08):  # keep the formants where they were recorded
        y = equalise(y, bands(x[int(t0 * SR) : int(t1 * SR)]) - bands(y))
    return y


def flatten(x, cycle, amount=0.85):
    """Even out the slow level envelope (slower than about three cycles)."""
    width = int(max(0.18 * SR, 3 * cycle)) | 1
    width = min(width, max(3, (len(x) // 2) | 1))
    k = np.hanning(width + 2)[1:-1]
    k /= k.sum()
    pad = np.pad(x**2, width // 2, mode="reflect") if len(x) > width else None
    if pad is None:
        return x / (np.sqrt(np.mean(x**2)) + 1e-12)
    size = 1 << int(np.ceil(np.log2(len(pad) + width)))
    env = np.fft.irfft(np.fft.rfft(pad, size) * np.fft.rfft(k, size), size)[width - 1 : width - 1 + len(x)]
    level = np.sqrt(np.maximum(env, np.max(env) * 1e-4))
    y = x * (level / np.mean(level)) ** -amount
    return y / (np.sqrt(np.mean(y**2)) + 1e-12)


def _low(x, hz=1200.0):
    """The part of the waveform that carries the firing order."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 6), len(x))


def _best_lag(tail, head, cycle, cycles=2):
    """Offset into `head` (within `cycles` engine cycles) where it continues
    `tail` best, and the correlation there (below 1.2 kHz)."""
    m = len(tail)
    tail, head = _low(tail), _low(head)
    reach = min(int(cycles * cycle) + 1, len(head) - m)
    if reach <= 1:
        return 0, float(np.dot(tail, head[:m]) / (np.linalg.norm(tail) * np.linalg.norm(head[:m]) + 1e-12))
    size = 1 << int(np.ceil(np.log2(m + reach + m)))
    cross = np.fft.irfft(np.fft.rfft(head[: m + reach], size) * np.conj(np.fft.rfft(tail, size)), size)[:reach]
    energy = np.cumsum(np.concatenate([[0.0], head[: m + reach] ** 2]))
    norm = np.sqrt((energy[m : m + reach] - energy[:reach]) * np.dot(tail, tail)) + 1e-12
    score = cross / norm
    k = int(np.argmax(score))
    return k, float(score[k])


def _fade(a, b, r):
    """Cross-fade a -> b that keeps the level when they correlate by r."""
    t = (np.arange(len(a)) + 0.5) / len(a)
    u = 0.5 - 0.5 * np.cos(np.pi * t)
    r = float(np.clip(r, 0, 1))
    gain = 1 / np.sqrt(u**2 + (1 - u) ** 2 + 2 * r * u * (1 - u))
    return (a * (1 - u) + b * u) * gain


def chain(takes, cycle, seconds, rng):
    """Join takes into one loop; returns (loop, worst join correlation)."""
    for share, reach in ((1.5, 2), (1.1, 1), (0.8, 1)):  # short takes get shorter fades
        fade = int(max(share * cycle, 0.045 * SR))
        least = int(2.2 * fade + reach * cycle)
        fitting = [t for t in takes if len(t) > least]
        if sum(len(t) for t in fitting) > 0.5 * sum(len(t) for t in takes):
            break
    if not fitting:
        raise ValueError("no take is long enough")
    takes = fitting
    want = int(seconds * SR)
    order = list(takes)
    have = sum(len(t) - fade - int(cycle) for t in order)
    k = 0
    while have < want and k < 40:  # not enough material: use parts of the takes again, never the same part twice in a row
        t = takes[(k * 7 + 3) % len(takes)]
        length = int(len(t) * (0.55 + 0.4 * rng.random()))
        length = max(length, least + 1)
        start = int((len(t) - length) * rng.random()) if len(t) > length else 0
        order.append(t[start : start + length])
        have += length - fade - int(cycle)
        k += 1
    out = order[0]
    worst = 1.0
    for t in order[1:]:
        tail = out[-fade:]
        lag, r = _best_lag(tail, t[: len(t) - fade], cycle, reach)
        worst = min(worst, r)
        out = np.concatenate([out[:-fade], _fade(tail, t[lag : lag + fade], r), t[lag + fade :]])
        if len(out) > want + fade + cycle * 2 and len(out) > want * 1.25:
            break
    if len(out) > want + 2 * fade + 2 * cycle:
        out = out[: int(want + 2 * fade + 2 * cycle)]
    # close the loop: the end fades into the start
    head = out[:fade]
    search = out[-(fade + int(2 * cycle) + 2) :]
    lag, r = _best_lag(head, search, cycle, 2)
    end = len(out) - len(search) + lag
    worst = min(worst, r)
    loop = np.concatenate([_fade(out[end : end + fade], head, r), out[fade:end]])
    return loop, worst


def build(bank, layer, info=None):
    """The loop (before levelling). `info` (dict) receives facts for reports."""
    spec = BANKS[bank]["layers"][layer]
    ref, cycle = spec["ref"], SR * 120.0 / spec["ref"]
    rng = dsp.rng(f"{bank}/{layer}")
    parts, used = [], []
    for name in spec["takes"]:
        for t0, t1 in stretches(name, spec["at"], spec["tol"], least=max(0.16, 4.4 * 120 / spec["at"])):
            y = warp(name, t0, t1, ref)
            if spec.get("twin"):  # the second half of the engine, some cycles later
                shift = int(round((3 + spec["twin"]) * cycle))
                if len(y) < 3 * shift:
                    shift = int(round((1 + spec["twin"]) * cycle))
                y = y[:-shift] + y[shift:]
            parts.append(flatten(y, cycle))
            used.append((name, round(t0, 2), round(t1, 2)))
    if not parts:
        raise ValueError(f"{bank}/{layer}: no take within reach")
    spectra = [bands(p) for p in parts]
    weights = np.array([len(p) for p in parts], float)
    common = np.average(spectra, axis=0, weights=weights)
    if spec.get("voice"):
        common = common + spec["voice"] * (voice(bank) - common)
        parts = [equalise(p, common - s) for p, s in zip(parts, spectra)]
    elif len(parts) > 1:
        parts = [equalise(p, 0.7 * (common - s), 9) for p, s in zip(parts, spectra)]
    parts = [p / np.sqrt(np.mean(p**2)) for p in parts]
    loop, worst = chain(parts, cycle, spec.get("seconds", 2.6), rng)
    if spec.get("noise"):
        loop = denoise(loop, cycle, spec["noise"])
    f = np.fft.rfftfreq(len(loop), 1 / SR)
    high = 1 / np.sqrt(1 + (28 / np.maximum(f, 0.1)) ** 6)  # rumble below the engine
    loop = np.fft.irfft(np.fft.rfft(loop) * high, len(loop))
    if info is not None:
        info.update(used=used, worstJoin=worst, seconds=len(loop) / SR)
    return loop


def origin(bank, layer):
    return BANKS[bank]["layers"][layer].get("origin", "recording")


def sources(bank, layer):
    """Freesound ids a loop is made of."""
    return sorted({enginesources.PASSES[t]["src"] for t in BANKS[bank]["layers"][layer]["takes"]})
