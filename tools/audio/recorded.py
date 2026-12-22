"""Pops, bangs and tyre loops cut from recordings (clips in tools/audio/sources,
licences in assets/audio/SOURCES.md)."""

import functools
import os

import numpy as np

import dsp
import engineloops
import enginetrack

SR = dsp.SR


@functools.lru_cache(maxsize=None)
def clip(name: str) -> np.ndarray:
    return enginetrack.load(os.path.join(engineloops.HERE, "sources", name + ".ogg"))


def bang(name: str, tail: float, low_db: float = 0.0) -> np.ndarray:
    """A backfire from an Audi R8 recording: the shots as recorded, the running
    engine behind them faded away within `tail` s after the last shot; `low_db`
    lifts the thump below 180 Hz (the microphone stood far from the pipe)."""
    x = clip(name)
    x = x - np.mean(x)
    env = np.abs(x)
    last = len(env) - 1 - int(np.argmax(env[::-1] > 0.3 * env.max()))
    t = np.arange(len(x)) / SR
    x = x * np.where(t > last / SR, np.exp(-np.maximum(t - last / SR, 0) / tail), 1.0)
    pad = np.concatenate([x, np.zeros(4096)])
    pad = dsp.shape(pad, dsp.chain(dsp.highpass(35, 2), lambda f: 1 + (10 ** (low_db / 20) - 1) / (1 + (f / 180) ** 2)))
    return dsp.fade(pad[: len(x) + 2048], 0.5, 30)


def tyre_loop(name: str, clips, seconds: float, bright_db: float) -> np.ndarray:
    """A seamless loop of several takes of real tyres, matched to their common
    spectrum; `bright_db` tilts the band above 2 kHz (close microphone)."""
    takes = [engineloops.flatten(clip(c), 0.03 * SR, 0.8) for c in clips]
    spectra = [engineloops.bands(t) for t in takes]
    common = np.mean(spectra, axis=0)
    takes = [engineloops.equalise(t, 0.6 * (common - s), 9) for t, s in zip(takes, spectra)]
    takes = [t / np.sqrt(np.mean(t**2)) for t in takes]
    loop, _ = engineloops.chain(takes, 0.02 * SR, seconds, dsp.rng(name))
    g = 10 ** (bright_db / 20)
    return dsp.shape(loop, dsp.chain(dsp.highpass(120, 2), lambda f: 1 + (g - 1) / (1 + (2000 / f) ** 2)))
