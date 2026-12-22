#!/usr/bin/env python3
"""How close the engine loops are to the recordings they come from, in numbers.

    python3 tools/audio/compare_engines.py [--old <folder with the former synthetic .ogg loops>] [--report]

--report writes docs/reports/audio-engines.md. The former loops are in the git
history: assets/audio/engine/*.ogg and assets/audio/manifest.json before d9a76ff.

For every bank and layer that has a recording of its own engine type, the loop
in assets/audio is compared with the untouched recording at the same engine
speed, and (with --old) so is the synthetic loop it replaces, played at the same
rpm. `other half` is the recording compared with itself (first against second
half of the material): the distance two takes of one real engine have anyway.

  env    mean difference of the octave-smoothed spectrum, 60 Hz .. 10 kHz (dB)
  order  mean difference of the engine orders 0.5 .. 10 (dB, relative levels)
  cent   spectral centroid (Hz)
  rough  modulation of the 0.8-6 kHz band at 15-300 Hz (rms / mean): the rasp
  tone   share of the energy below 2 kHz that repeats with the engine cycle
  crest  peak / rms over 0.3 s (dB)

A small `env` / `order` means "the same spectrum as the recording". It does not
say how good the recording is, and nobody has judged any of this by ear.
"""

import argparse
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import dsp  # noqa: E402
import engineloops as G  # noqa: E402
import enginetrack  # noqa: E402

SR = dsp.SR
AUDIO = os.path.join(HERE, "..", "..", "assets", "audio")
# the synthetic profile each bank replaces, as the cars used it before
OLD = {"v8": "v8_sedan", "v8_blown": "v8_muscle", "v8_turbo": "v8_hyper", "i6": "v6_turbo", "v6": "v6_sedan",
       "f6": "v12_exotic", "f4": "i4_compact", "v10": "v10_super", "v12": "v12_exotic", "w16": "v8_hyper"}
USE = (G.EDGES >= 60) & (G.EDGES <= 10000)


def orders(x, rpm):
    """Levels (dB) of the engine orders 0.5, 1, 1.5 .. 10, loudest = 0."""
    size = min(len(x), SR)
    spec = np.abs(np.fft.rfft(x[:size] * np.hanning(size), 1 << 18)) ** 2
    f = np.fft.rfftfreq(1 << 18, 1 / SR)
    level = [spec[(f > k * rpm / 120 - 0.3 * rpm / 120) & (f < k * rpm / 120 + 0.3 * rpm / 120)].max() for k in range(1, 21)]
    level = 10 * np.log10(np.array(level) + 1e-12)
    return np.maximum(level - level.max(), -40)


def features(x, rpm):
    x = x - x.mean()
    spec = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    band = np.fft.irfft(np.fft.rfft(x) * ((f > 800) & (f < 6000)), len(x))
    n = len(x)
    h = np.zeros(n)
    h[0] = 1
    h[1 : (n + 1) // 2] = 2
    env = np.abs(np.fft.ifft(np.fft.fft(band) * h))
    e = np.fft.rfft(env - env.mean())
    e[(f < 15) | (f > 300)] = 0
    rough = np.sqrt(np.mean(np.fft.irfft(e, n) ** 2)) / env.mean()
    cycle = SR * 120 / rpm
    low = np.fft.irfft(np.fft.rfft(x) * (f < 2000), n)
    lag = int(round(cycle))
    best = max(np.dot(low[:-k], low[k:]) / np.sqrt(np.dot(low[:-k], low[:-k]) * np.dot(low[k:], low[k:])) for k in range(max(1, lag - 12), lag + 13)) if n > 2 * lag else 0
    w = int(0.3 * SR)
    crest = np.mean([dsp.peak_db(x[k : k + w]) - dsp.rms_db(x[k : k + w]) for k in range(0, max(1, n - w + 1), w)])
    return dict(bands=G.bands(x), orders=orders(x, rpm), cent=float((spec * f).sum() / spec.sum()), rough=float(rough),
                tone=float(max(best, 0)), crest=float(crest))


def average(items):
    return {k: np.mean([i[k] for i in items], axis=0) for k in items[0]}


def distance(a, b):
    d = a["bands"][USE] - b["bands"][USE]
    return float(np.mean(np.abs(d - np.median(d)))), float(np.mean(np.abs(a["orders"] - b["orders"])))


def recorded(bank, layer):
    """Features of the raw material: each stretch turned to a constant rpm, no
    levelling, no matching. Returns (all, first half, second half)."""
    spec = G.BANKS[bank]["layers"][layer]
    feats = []
    for name in spec["takes"]:
        for t0, t1 in G.stretches(name, spec["at"], spec["tol"], least=0.2):
            x, tr = G.take(name)
            for a in np.arange(t0, t1 - 0.199, 0.4):  # 0.4 s pieces
                b = min(a + 0.4, t1)
                own = 120 * (tr.phase(b) - tr.phase(a)) / (b - a)  # its own speed: no pitch change
                feats.append(features(G.warp(name, a, b, own), own))
    half = max(1, len(feats) // 2)
    return average(feats), average(feats[:half]), average(feats[half:] or feats)


def loop(path, ref, rpm):
    """A loop file played at `rpm`."""
    x = enginetrack.load(path)
    n = int(len(x) * ref / rpm)
    return np.interp(np.arange(n) * rpm / ref, np.arange(len(x)), x)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--old")
    parser.add_argument("--json")
    parser.add_argument("--report", action="store_true")
    args = parser.parse_args()
    old_refs = {}
    if args.old:
        with open(os.path.join(args.old, "manifest.json"), encoding="utf-8") as f:
            old_refs = {e["id"]: e["ref_rpm"] for e in json.load(f)["sounds"] if e.get("ref_rpm")}
    rows = []
    for bank, spec in G.BANKS.items():
        for layer in G.LAYERS:
            if G.origin(bank, layer) == "derived":
                continue
            rpm = spec["layers"][layer]["at"]
            ref = spec["layers"][layer]["ref"]
            real, one, two = recorded(bank, layer)
            new = features(loop(os.path.join(AUDIO, "engine", f"engine_{bank}_{layer}.ogg"), ref, rpm), rpm)
            row = dict(bank=bank, layer=layer, rpm=rpm, new=distance(new, real), self=distance(one, two),
                       real={k: float(real[k]) for k in ("cent", "rough", "tone", "crest")},
                       loop={k: float(new[k]) for k in ("cent", "rough", "tone", "crest")})
            if args.old:
                kind = "idle" if layer == "idle" else "off_" if layer.startswith("off") else ""
                names = [f"engine_{OLD[bank]}_{n}" for n in ("idle", "low", "mid", "high", "off_low", "off_high")]
                names = [n for n in names if (n.endswith("_idle") if kind == "idle" else "_off_" in n if kind else not ("_off_" in n or n.endswith("_idle")))]
                name = min(names, key=lambda n: abs(np.log(old_refs[n] / rpm)))
                was = features(loop(os.path.join(args.old, name + ".ogg"), old_refs[name], rpm), rpm)
                row["old"] = distance(was, real)
                row["synth"] = {k: float(was[k]) for k in ("cent", "rough", "tone", "crest")}
            rows.append(row)
            show = lambda d: f"{d['cent']:5.0f}/{d['rough']:.2f}/{d['tone']:.2f}/{d['crest']:4.1f}"
            print(f"{bank:9s}{layer:9s}{rpm:5d} rpm  env/order dB: loop {row['new'][0]:4.1f}/{row['new'][1]:4.1f}  other half {row['self'][0]:4.1f}/{row['self'][1]:4.1f}"
                  + (f"  old {row['old'][0]:4.1f}/{row['old'][1]:4.1f}" if args.old else "")
                  + f"   cent/rough/tone/crest: real {show(row['real'])}  loop {show(row['loop'])}" + (f"  old {show(row['synth'])}" if args.old else ""))
    mean = lambda key: np.mean([r[key] for r in rows], axis=0)
    print(f"\nmean over {len(rows)} loops, env/order dB: loop {mean('new')[0]:.1f}/{mean('new')[1]:.1f}, other half of the same recording {mean('self')[0]:.1f}/{mean('self')[1]:.1f}"
          + (f", old synthetic loop {mean('old')[0]:.1f}/{mean('old')[1]:.1f}" if args.old else ""))
    if args.report:
        write_report(rows)
    if args.json:
        with open(args.json, "w", encoding="utf-8") as f:
            json.dump(rows, f, indent=1)


def write_report(rows):
    mean = lambda key: np.mean([r[key] for r in rows], axis=0)
    show = lambda d: f"{d['cent']:.0f} / {d['rough']:.2f} / {d['tone']:.2f} / {d['crest']:.1f}"
    pair = lambda v: f"{v[0]:.1f} / {v[1]:.1f}"
    old = "old" in rows[0]
    lines = [
        "# Engine loops against the recordings they come from",
        "",
        "Generated by `python3 tools/audio/compare_engines.py --report` (offline, numbers only; nobody has listened).",
        "",
        "Each loop is compared with the untouched recording at the same engine speed. **This is an in-sample check**: the loop was",
        "cut from that recording, so a small distance proves that the processing kept the engine's character, not that the",
        "recording is the right car or a good one. Derived loops are left out: there is no recording of their engine to compare with.",
        "",
        "- env: mean difference of the octave-smoothed spectrum, 60 Hz to 10 kHz (dB); order: of engine orders 0.5 to 10 (dB)",
        "- other half: first against second half of the same recording, the distance two takes of one engine have anyway",
        "- centroid Hz / rasp (modulation of 0.8 to 6 kHz at 15 to 300 Hz) / share repeating with the engine cycle / crest dB",
    ]
    if old:
        lines.append("- old: the synthetic loop the game used for this kind of car before, played at the same rpm")
    lines += [
        "",
        f"Mean over {len(rows)} loops, env / order dB: loop **{pair(mean('new'))}**, other half {pair(mean('self'))}"
        + (f", old synthetic loop **{pair(mean('old'))}**." if old else "."),
        "",
        "| bank | layer | rpm | loop | other half |" + (" old |" if old else "") + " recording | loop |" + (" old |" if old else ""),
        "|---|---|---|---|---|---|---|" + ("---|---|" if old else ""),
    ]
    for r in rows:
        lines.append(f"| {r['bank']} | {r['layer']} | {r['rpm']} | {pair(r['new'])} | {pair(r['self'])} |" + (f" {pair(r['old'])} |" if old else "")
                     + f" {show(r['real'])} | {show(r['loop'])} |" + (f" {show(r['synth'])} |" if old else ""))
    with open(os.path.join(HERE, "..", "..", "docs", "reports", "audio-engines.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
