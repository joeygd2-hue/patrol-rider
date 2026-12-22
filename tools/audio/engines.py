"""Synthetic engine extras: turbo whistle, blow-off valve, supercharger whine.

The engine loops, pops and bangs come from recordings (engineloops.py,
recorded.py); no openly licensed recording of these three on their own was
found, so they stay synthesis and are labelled `synthetic` in the manifest.
"""

import numpy as np

import dsp
from dsp import SR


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
