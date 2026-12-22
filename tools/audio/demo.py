#!/usr/bin/env python3
"""Offline demo of the engine sound: the game's EngineModel (demo_drive.luau)
drives the loops of assets/audio through the same chain and master bus as the
game, once with the stock car and once with every garage stage at 4.

    tools/check.sh build && python3 tools/audio/demo.py <output folder> [car ids]

One mp3 per engine character (under 25 s: stock, a short gap, stage 4). It is an
approximation of what Studio plays: Roblox's distortion, equaliser and limiter
are modelled from their documentation, not measured. Engine only: no road, wind
or siren. Never commit the output.
"""

import json
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import build  # noqa: E402
import catalog  # noqa: E402
import compare_engines  # noqa: E402
import dsp  # noqa: E402
import enginetrack  # noqa: E402

SR = dsp.SR
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUDIO = os.path.join(ROOT, "assets", "audio")
# car -> (idle rpm, redline, seconds through first gear), one car per bank
CARS = {
    "mustero": (700, 7400, 1.9), "fury": (750, 6300, 1.7), "regent": (700, 7100, 1.6), "stratos": (700, 7200, 1.7),
    "sentinel_pi": (680, 6500, 2.0), "kestrel": (800, 7200, 1.5), "rally_rs": (750, 6700, 1.8), "apex": (850, 8500, 1.7),
    "tempest": (900, 8350, 1.6), "monarch": (800, 6700, 1.4),
}


def sound(i):
    spec = catalog.CATALOG[i]
    return enginetrack.load(os.path.join(AUDIO, spec["folder"], i + ".ogg")) * spec["volume"]


def play(x, pitch):
    """A loop at a per-sample playback speed."""
    at = np.cumsum(pitch) % len(x)
    return np.interp(at, np.arange(len(x) + 1), np.append(x, x[0]))


def moving_lowpass(x, cutoff):
    """12 dB / octave low-pass with a per-sample cutoff (short-time spectrum)."""
    size, hop = 1024, 256
    pad = np.pad(x, size)
    w = np.sqrt(np.hanning(size + 1)[:-1])
    f = np.fft.rfftfreq(size, 1 / SR)
    out = np.zeros(len(pad))
    for s in range(0, len(pad) - size, hop):
        fc = cutoff[min(max(s - size // 2, 0), len(cutoff) - 1)]
        out[s : s + size] += np.fft.irfft(np.fft.rfft(pad[s : s + size] * w) / np.sqrt(1 + (f / fc) ** 4), size) * w
    return out[size : size + len(x)] / 2


def render(run):
    n = int(len(run["frames"]) * SR / run["rate"])
    t = np.arange(n) * run["rate"] / SR
    grid = np.arange(len(run["frames"]))
    curve = lambda values: np.interp(t, grid, values)
    tune = run["tune"]
    level = curve([f["level"] for f in run["frames"]])
    engine = np.zeros(n)
    for k, i in enumerate(run["ids"]):
        gain = curve([f["gains"][k] for f in run["frames"]])
        engine += play(sound(i), curve([f["pitches"][k] for f in run["frames"]])) * gain * level
    if tune.get("induction"):
        i = "turbo_whistle" if tune["induction"] == "turbo" else "supercharger_whine"
        engine += play(sound(i), curve([f["inductionPitch"] for f in run["frames"]])) * curve([f["inductionGain"] for f in run["frames"]])
    # EngineDrive, EngineTone, EngineLoad, EngineLimiter
    k = 2 * tune["drive"] / (1 - tune["drive"])
    engine = (1 + k) * engine / (1 + k * np.abs(engine))
    f = np.fft.rfftfreq(n, 1 / SR)
    split = run["eqSplit"]
    low, high = 1 / (1 + (np.maximum(f, 1) / split[0]) ** 2), 1 / (1 + (split[1] / np.maximum(f, 1)) ** 2)
    shape = tune["lowDb"] * low + tune["highDb"] * high + tune["midDb"] * (1 - low - high)
    engine = np.fft.irfft(np.fft.rfft(engine) * 10 ** (shape / 20), n)
    load = curve([f["load"] for f in run["frames"]])
    engine = moving_lowpass(engine, tune["offHz"] * (tune["onHz"] / tune["offHz"]) ** load)
    on = curve([float(f["limiter"]) for f in run["frames"]]) > 0.5
    chop = (np.arange(n) / SR * run["limiterHz"]) % 1 > run["limiterDuty"]
    engine *= 1 - tune["limiterDepth"] * (on & chop)
    # one-shots, as EngineVoice.playEvent
    r = dsp.rng(run["id"])
    shots = np.zeros(n + 4 * SR)
    count = {}
    for index, frame in enumerate(run["frames"]):
        for event in frame["events"]:
            count[event] = count.get(event, 0) + 1
            if event == "pop":
                i, volume, pitch = f"exhaust_pop_{r.integers(1, 4)}", run["popVolume"] * tune["popVolume"] * r.uniform(0.6, 1), r.uniform(0.8, 1.15)
            elif event == "bang":
                i, volume, pitch = f"exhaust_bang_{r.integers(1, 3)}", tune["popVolume"], r.uniform(0.75, 1)
            elif event == "bark":
                i, volume, pitch = "exhaust_pop_2", tune["bark"], 0.8
            elif event == "blowoff":
                i, volume, pitch = "turbo_blowoff", run["blowoffVolume"] * tune["blowoff"] * min(tune["inductionLevel"], 1.5), 1
            else:
                continue
            x = sound(i)
            x = np.interp(np.arange(int(len(x) / pitch)) * pitch, np.arange(len(x)), x) * volume
            at = int(index * SR / run["rate"])
            shots[at : at + len(x)] += x
    return engine, shots[:n], count


def master(x):
    """Bus +3 dB, compressor -14 dB 2.5:1 (12 / 250 ms), limiter at -1 dBFS."""
    x = x * 10 ** (3 / 20)
    hop = 64
    power = np.maximum.reduceat(np.abs(x), np.arange(0, len(x), hop))
    env, gain = 0.0, np.zeros(len(power))
    up, down = np.exp(-hop / SR / 0.012), np.exp(-hop / SR / 0.25)
    for i, p in enumerate(power):
        a = up if p > env else down
        env = a * env + (1 - a) * p
        over = 20 * np.log10(env + 1e-9) + 14
        gain[i] = -max(over, 0) * (1 - 1 / 2.5)
    x = x * 10 ** (np.interp(np.arange(len(x)), np.arange(len(gain)) * hop, gain) / 20)
    ceiling = 10 ** (-1 / 20)
    need = np.minimum(1, ceiling / np.maximum(np.maximum.reduceat(np.abs(x), np.arange(0, len(x), hop)), 1e-9))
    need = np.minimum.reduce([np.roll(need, s) for s in range(-3, 4)])
    return np.clip(x * np.interp(np.arange(len(x)), np.arange(len(need)) * hop, need), -ceiling, ceiling)


def main(argv):
    out = argv[1]
    os.makedirs(out, exist_ok=True)
    for car in argv[2:] or CARS:
        parts, facts = [], []
        for stage in (0, 4):
            text = subprocess.run(["lune", "run", os.path.join(HERE, "demo_drive.luau"), car, *map(str, CARS[car]), str(stage)],
                                  cwd=ROOT, check=True, capture_output=True, text=True).stdout
            run = json.loads(text[text.index("{") :])
            engine, shots, count = render(run)
            x = engine + shots
            pull = [i for i, fr in enumerate(run["frames"]) if fr["load"] > 0.9]
            a, b = int(pull[0] * SR / run["rate"]), int(pull[-1] * SR / run["rate"])
            y = master(x)
            clean = master(engine)  # backfires are not rasp: measured without them, over the whole pull
            rough = np.mean([compare_engines.features(clean[k : k + SR], 5000)["rough"] for k in range(a, b - SR, SR)])
            spec = np.abs(np.fft.rfft(y[a:b])) ** 2
            f = np.fft.rfftfreq(b - a, 1 / SR)
            facts.append(dict(bus=dsp.rms_db(x[a:b]), out=dsp.rms_db(y[a:b]), bright=10 * np.log10(spec[f > 2000].sum() / spec.sum()),
                              rough=rough, shots=count))
            parts += [y, np.zeros(int(0.5 * SR))]
        audio = np.concatenate(parts[:-1])
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, "a.wav")
            build.write_wav(wav, audio)
            path = os.path.join(out, f"{run['bank']}_{car}_stock_then_stage4.mp3")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-b:a", "192k", path], check=True)
        s, t = facts
        print(f"{os.path.basename(path):44s} {len(audio) / SR:4.1f} s  pulling: engine bus {s['bus']:.1f} -> {t['bus']:.1f} dBFS, after master {s['out']:.1f} -> {t['out']:.1f}, "
              f"above 2 kHz {s['bright']:.1f} -> {t['bright']:.1f} dB, engine-only rasp {s['rough']:.2f} -> {t['rough']:.2f}, shots {s['shots']} -> {t['shots']}")


if __name__ == "__main__":
    main(sys.argv)
