"""DSP primitives for PATROLRIDER's offline audio synthesis (numpy only).

Every loop is built to be *exactly periodic* over its length: tones use whole
numbers of cycles, noise is shaped in the frequency domain (circular), and
pulse trains wrap around the buffer. A periodic buffer has no seam when it
loops, which verify.py then measures on the decoded OGG.
"""

import zlib

import numpy as np

SR = 44100


def rng(name: str) -> np.random.Generator:
    """Deterministic generator per sound id."""
    return np.random.default_rng(zlib.crc32(name.encode("utf-8")))


def freqs(n: int) -> np.ndarray:
    return np.fft.rfftfreq(n, 1.0 / SR)


def shape(x: np.ndarray, gain) -> np.ndarray:
    """Circular (loop-safe) filtering: multiply the spectrum by gain(f)."""
    spectrum = np.fft.rfft(x)
    f = freqs(len(x))
    f[0] = 1e-3
    spectrum *= gain(f)
    return np.fft.irfft(spectrum, len(x))


def lowpass(fc: float, order: int = 2):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def highpass(fc: float, order: int = 2):
    return lambda f: 1.0 / np.sqrt(1.0 + (fc / f) ** (2 * order))


def bandpass(lo: float, hi: float, order: int = 2):
    hp, lp = highpass(lo, order), lowpass(hi, order)
    return lambda f: hp(f) * lp(f)


def peak(fc: float, octaves: float, gain_db: float):
    g = 10 ** (gain_db / 20)
    return lambda f: 1.0 + (g - 1.0) * np.exp(-(np.log2(f / fc) ** 2) / (2 * octaves**2))


def chain(*gains):
    def combined(f):
        out = np.ones_like(f)
        for gain in gains:
            out = out * gain(f)
        return out

    return combined


def noise(n: int, r: np.random.Generator) -> np.ndarray:
    return r.standard_normal(n)


def pink(n: int, r: np.random.Generator) -> np.ndarray:
    return shape(noise(n, r), lambda f: 1.0 / np.sqrt(np.maximum(f, 20.0)))


def brown(n: int, r: np.random.Generator) -> np.ndarray:
    return shape(noise(n, r), lambda f: 1.0 / np.maximum(f, 15.0))


def slow_mod(n: int, r: np.random.Generator, max_hz: float) -> np.ndarray:
    """Periodic smooth random modulation in [-1, 1] with content below max_hz."""
    m = shape(noise(n, r), lowpass(max_hz, 4))
    return m / (np.max(np.abs(m)) + 1e-12)


def periodic_phase(freq: np.ndarray) -> np.ndarray:
    """Phase (radians) of a periodic frequency curve, nudged so the buffer
    holds a whole number of cycles (the wrap is then continuous)."""
    cycles = np.sum(freq) / SR
    target = max(1.0, round(cycles))
    freq = freq * (target / cycles)
    return 2 * np.pi * (np.cumsum(freq) - freq[0]) / SR


def whole_cycles_freq(f: float, n: int) -> float:
    """The closest frequency to f with a whole number of cycles in n samples."""
    k = max(1, round(f * n / SR))
    return k * SR / n


def tone(f: float, n: int, harmonics=((1, 1.0),), phase0: float = 0.0) -> np.ndarray:
    f = whole_cycles_freq(f, n)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for h, a in harmonics:
        out += a * np.sin(2 * np.pi * f * h * t + phase0 * h)
    return out


def env_exp(n: int, tau: float, attack: float = 0.002) -> np.ndarray:
    t = np.arange(n) / SR
    att = np.clip(t / max(attack, 1e-4), 0, 1)
    return att * np.exp(-t / tau)


def fade(x: np.ndarray, ms_in: float, ms_out: float) -> np.ndarray:
    x = x.copy()
    a, b = int(SR * ms_in / 1000), int(SR * ms_out / 1000)
    if a > 0:
        x[:a] *= np.linspace(0, 1, a) ** 2
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def place(buffer: np.ndarray, pulse: np.ndarray, at: int, gain: float, wrap: bool = True):
    """Add `pulse` into `buffer` at sample `at`, wrapping around (loops)."""
    n = len(buffer)
    m = len(pulse)
    idx = (at + np.arange(m)) % n if wrap else at + np.arange(m)
    if not wrap:
        keep = idx < n
        idx, pulse = idx[keep], pulse[keep]
    np.add.at(buffer, idx, gain * pulse)


def rms_db(x: np.ndarray) -> float:
    return 20 * np.log10(np.sqrt(np.mean(x**2)) + 1e-12)


def peak_db(x: np.ndarray) -> float:
    return 20 * np.log10(np.max(np.abs(x)) + 1e-12)


def soft_limit(x: np.ndarray, ceiling_db: float) -> np.ndarray:
    """Smooth limiter: identity below 70 % of the ceiling, tanh knee above."""
    c = 10 ** (ceiling_db / 20)
    knee = 0.7 * c
    out = x.copy()
    over = np.abs(x) > knee
    s = np.sign(x[over])
    excess = np.abs(x[over]) - knee
    out[over] = s * (knee + (c - knee) * np.tanh(excess / (c - knee)))
    return out


def level(x: np.ndarray, rms_target_db=None, peak_target_db=-1.5) -> np.ndarray:
    """Scale to an RMS target (loops) or a peak target (one-shots), then make
    sure no sample exceeds the peak ceiling."""
    x = x - np.mean(x)
    if rms_target_db is not None:
        x = x * 10 ** ((rms_target_db - rms_db(x)) / 20)
        # limiting lowers RMS a little; iterate twice to land on target
        for _ in range(3):
            x = soft_limit(x, peak_target_db)
            x = x * 10 ** ((rms_target_db - rms_db(x)) / 20)
        return soft_limit(x, peak_target_db)
    return x * 10 ** ((peak_target_db - peak_db(x)) / 20)


def drive(x: np.ndarray, amount: float) -> np.ndarray:
    """tanh saturation normalised to keep the input peak."""
    p = np.max(np.abs(x)) + 1e-12
    return np.tanh(amount * x / p) / np.tanh(amount) * p
