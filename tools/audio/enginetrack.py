"""Follow an engine's speed through a recording (numpy only).

A four-stroke engine repeats every two crank turns (one *cycle*, 720 degrees),
so every line in its spectrum sits at a whole multiple of the cycle rate
fc = rpm / 120. The firing rate is `cyl` x fc.

  1. coarse   whitened short-time spectra, scored for every candidate rpm by a
              comb on multiples of fc (firing multiples count most, positions
              half-way between lines count against), best path by Viterbi
  2. refine   the strongest firing orders are demodulated along the path; their
              phase drift corrects the cycle phase, so consecutive cycles line
              up to a few degrees of crank angle

`Track.phase(t)` counts cycles; `Track.rpm(t)` is its slope x 120.
"""

import subprocess

import numpy as np

SR = 44100


def load(path, start=0.0, end=None):
    """Mono float64 at 44.1 kHz from any file ffmpeg reads."""
    cmd = ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).astype(np.float64)
    a = int(start * SR)
    b = len(x) if end is None else int(end * SR)
    return x[a:b]


def _smooth(x, n):
    """Moving average, edges held."""
    n = max(1, int(n)) | 1
    pad = n // 2
    y = np.concatenate([np.full(pad, x[0]), x, np.full(pad, x[-1])])
    c = np.cumsum(np.concatenate([[0.0], y]))
    return (c[n:] - c[:-n]) / n


def _whitened(x, size, hop, nfft):
    frames = 1 + max(0, (len(x) - 1) // hop)
    pad = np.concatenate([np.zeros(size // 2), x, np.zeros(size)])
    win = np.hanning(size)
    f_bin = SR / nfft
    keep = int(1800 / f_bin)
    out = np.zeros((frames, keep))
    k = max(3, int(45 / f_bin)) | 1
    for i in range(frames):
        s = np.abs(np.fft.rfft(pad[i * hop : i * hop + size] * win, nfft))[:keep]
        db = 20 * np.log10(s + 1e-9)
        out[i] = np.clip(db - _smooth(db, k), -3, 18)
    return out, f_bin


class Track:
    def __init__(self, t, cycles):
        self.t, self.cycles = t, cycles

    def phase(self, t):
        return np.interp(t, self.t, self.cycles)

    def rpm(self, t):
        h = 0.02
        return (self.phase(np.asarray(t) + h) - self.phase(np.asarray(t) - h)) / (2 * h) * 120

    def time(self, cycles):
        return np.interp(cycles, self.cycles, self.t)


def track(x, cyl, lo, hi, anchors=(), slew=9000.0, size=6144, hop=441, refine=3, orders=None, half=0.35, guide=None):
    """Track of `x` (mono, SR). `lo`..`hi` rpm; `anchors` [(t, rpm)] pin the path
    (within 4 % at that time, loosening by 70 % per second); `slew` rpm/s;
    `half` weight of the non-firing multiples of the cycle rate; `guide` keeps
    the path within that share of the anchors' interpolation all along (for
    recordings whose rpm was read off a spectrogram by hand)."""
    spec, f_bin = _whitened(x, size, hop, 32768)
    grid = np.exp(np.arange(np.log(lo), np.log(hi), 0.004))
    fc = grid / 120.0
    mult = np.arange(1, 121)
    score = np.zeros((len(spec), len(grid)))
    base = orders or [cyl * m for m in range(1, 9)]
    for g, f in enumerate(fc):
        m = mult[mult * f < 1500]
        w = np.where(np.isin(m, base), 1.0, half) / np.sqrt(1 + m / (2.0 * cyl))
        on = np.clip(np.round(m * f / f_bin).astype(int), 0, spec.shape[1] - 1)
        off = np.clip(np.round((m[m >= 2] - 0.5) * f / f_bin).astype(int), 0, spec.shape[1] - 1)
        score[:, g] = (spec[:, on] * w).sum(1) / w.sum() - (0.35 * spec[:, off].mean(1) if f > 11 else 0)
    if anchors:
        at = np.array([a[0] for a in anchors])
        ar = np.log([a[1] for a in anchors])
        times = np.arange(len(spec)) * hop / SR
        want = np.interp(times, at, ar)
        dist = np.min(np.abs(times[:, None] - at[None, :]), axis=1)
        tol = np.full(len(times), guide) if guide else 0.04 + 0.7 * dist
        away = np.abs(np.log(grid)[None, :] - want[:, None])
        score = score - 40 * np.clip(away - tol[:, None], 0, None)
    # Viterbi: up to `slew` rpm/s
    n, m = score.shape
    cost = np.full((n, m), -1e18)
    back = np.zeros((n, m), np.int32)
    cost[0] = score[0]
    reach = int(np.ceil(slew * hop / SR / lo / 0.004))
    reach = min(max(reach, 3), 40)
    allowed = slew * hop / SR / grid / 0.004
    for i in range(1, n):
        best = np.full(m, -1e18)
        arg = np.zeros(m, np.int32)
        for d in range(-reach, reach + 1):
            src = np.arange(m) - d
            ok = (src >= 0) & (src < m) & (abs(d) <= np.maximum(allowed, 1))
            c = np.where(ok, cost[i - 1][np.clip(src, 0, m - 1)] - 0.03 * abs(d), -1e18)
            better = c > best
            best = np.where(better, c, best)
            arg = np.where(better, np.clip(src, 0, m - 1), arg)
        cost[i] = best + score[i]
        back[i] = arg
    path = np.zeros(n, int)
    path[-1] = int(np.argmax(cost[-1]))
    for i in range(n - 1, 0, -1):
        path[i - 1] = back[i][path[i]]
    rpm = np.exp(_smooth(np.log(grid[path]), 5))
    conf = score[np.arange(n), path]
    t = np.arange(n) * hop / SR
    cycles = np.concatenate([[0.0], np.cumsum((rpm[1:] + rpm[:-1]) / 2 / 120 * hop / SR)])
    tr = Track(t, cycles)
    for k in range(refine):
        tr = _refine(x, tr, cyl, base[:4], width=(3.0, 2.0, 1.5, 1.5)[min(k, 3)])
    tr.conf = np.interp(tr.t, t, conf)
    return tr


def _refine(x, tr, cyl, orders, width):
    """Correct the cycle phase from the phase drift of the firing orders."""
    n = len(x)
    ts = np.arange(n) / SR
    ph = tr.phase(ts)
    rate = np.gradient(ph) * SR
    win = np.clip(width / np.maximum(rate, 3), 0.03, 0.4)  # seconds
    hop = 220
    idx = np.arange(0, n, hop)
    num = np.zeros(len(idx))
    den = np.zeros(len(idx)) + 1e-12
    span = int(np.median(win) * SR)
    k = np.hanning(span | 1)
    k /= k.sum()
    size = 1 << int(np.ceil(np.log2(n + len(k))))
    K = np.fft.fft(k, size)
    for m in orders:
        z = x * np.exp(-2j * np.pi * m * ph)
        low = np.fft.ifft(np.fft.fft(z, size) * K)[len(k) // 2 : len(k) // 2 + n][idx]
        dphi = np.angle(low[1:] * np.conj(low[:-1])) / (2 * np.pi * m)
        p = np.abs(low[1:]) * np.abs(low[:-1])
        num[1:] += p * dphi
        den[1:] += p
    step = num / den
    step = _smooth(step, 5)
    step = np.clip(step, -0.03 * rate[idx] * hop / SR, 0.03 * rate[idx] * hop / SR)
    return Track(idx / SR, ph[idx] + np.cumsum(step))
