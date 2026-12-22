#!/usr/bin/env python3
"""Mix sheet: what each source contributes in typical scenes, offline.

    python3 tools/audio/mixsheet.py          # print the sheet, exit 1 if a rule fails

Numbers come from the live config, parsed from the Luau sources (nothing is
mirrored by hand):
  src/shared/Config/AudioMix.luau          bus LEVEL_DB, DUCK, LIMITER, ROAD curves
  src/shared/Config/EngineAudio.luau       engine loudness over the rev range, offDb
  src/shared/Progression/SettingsSchema.luau  default user volumes
  assets/audio/manifest.json + report.json file volume (baseVolume), RMS and peak

Level of a source at the output (dBFS, before the master compressor):
  file RMS + 20 log10(baseVolume x runtime volume) + bus LEVEL_DB
           + 20 log10(user volume) + ducks + master LEVEL_DB
3D sources (other cars) are left out: distance makes them quieter than the
player's car by design. TTS voice level is unknown offline (not in the sheet).

Rules checked:
  * while driving, the player's engine is the loudest source by >= 3 dB;
  * the coherent sum of every source's peak stays under the limiter's
    MaxLevel + 6 dB (the compressor and limiter handle the rest), and the
    summed RMS stays under the compressor threshold + 10 dB.
"""

import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MIX = os.path.join(ROOT, "src", "shared", "Config", "AudioMix.luau")
ENGINE = os.path.join(ROOT, "src", "shared", "Config", "EngineAudio.luau")
SETTINGS = os.path.join(ROOT, "src", "shared", "Progression", "SettingsSchema.luau")
MANIFEST = os.path.join(ROOT, "assets", "audio", "manifest.json")
REPORT = os.path.join(ROOT, "assets", "audio", "report.json")

ENGINE_PROFILE = "v8_sedan"  # the police cruiser most players start in


def _read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def _table(text, name):
    """Body of `Name = { ... }` (balanced braces) as a string."""
    m = re.search(r"\b" + re.escape(name) + r"\s*=\s*\{", text)
    if not m:
        raise KeyError(name)
    depth, i = 1, m.end()
    while depth:
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        i += 1
    return text[m.end() : i - 1]


def _numbers(body):
    """{key: number} for every `key = number` directly in a table body."""
    return {k: float(v) for k, v in re.findall(r"\b(\w+)\s*=\s*(-?[\d.]+)\b", body)}


def config():
    mix = _read(MIX)
    engine = _read(ENGINE)
    settings = _read(SETTINGS)
    cfg = {
        "level": _numbers(_table(mix, "AudioMix.LEVEL_DB")),
        "limiter": _numbers(_table(mix, "AudioMix.LIMITER")),
        "compressor": _numbers(_table(mix, "AudioMix.COMPRESSOR")),
        "duck": {},
        "road": {},
    }
    duck = _table(mix, "AudioMix.DUCK")
    for source in ("radio", "siren", "horn", "menu"):
        cfg["duck"][source] = _numbers(_table(duck, source))
    road = _table(mix, "AudioMix.ROAD")
    for key in ("wind", "roar", "wet", "squeal"):
        cfg["road"][key] = _numbers(_table(road, key))
    defaults = _numbers(_table(engine, "local p: Profile"))
    m = re.search(r"\b%s = profile\(\"%s\", \{([^}]*)\}" % (ENGINE_PROFILE, ENGINE_PROFILE), engine)
    over = _numbers(m.group(1)) if m else {}
    cfg["engine"] = {**defaults, **over}
    cfg["on_curve"] = float(re.search(r"EngineAudio\.ON_CURVE = ([\d.]+)", engine).group(1))
    cfg["user"] = {k: float(v) for k, v in re.findall(r"(\w+Volume) = volume\(([\d.]+)\)", settings)}
    setting_for = dict(re.findall(r"(\w+) = \"(\w+Volume)\"", _table(mix, "AudioMix.SETTING_FOR_BUS")))
    cfg["setting_for"] = setting_for
    with open(MANIFEST, encoding="utf-8") as f:
        cfg["sounds"] = {e["id"]: e for e in json.load(f)["sounds"]}
    with open(REPORT, encoding="utf-8") as f:
        cfg["files"] = {r["id"]: r for r in json.load(f)["results"]}
    return cfg


def db(x):
    return 20 * math.log10(max(x, 1e-9))


def engine_gain(cfg, rpm_share, throttle):
    """Runtime engine volume (linear) at a share of the rev range and throttle:
    loudness curve x equal-power layer mix with the overrun level."""
    e = cfg["engine"]
    loud = e["loudIdleDb"] + (e["loudRedlineDb"] - e["loudIdleDb"]) * rpm_share**0.8
    on = throttle ** cfg["on_curve"]
    power = on + (1 - on) * 10 ** (e["offDb"] / 10)
    return 10 ** (loud / 20) * math.sqrt(power)


def road_gains(cfg, speed, wet=0.0):
    r = cfg["road"]
    wind = min((speed / r["wind"]["refSpeed"]) ** r["wind"]["exponent"], 1.3)
    roar_curve = min((speed / r["roar"]["refSpeed"]) ** r["roar"]["exponent"], 1.2)
    roar = (r["roar"]["floor"] + (1 - r["roar"]["floor"]) * roar_curve) * (1 - r["roar"]["wetCut"] * wet)
    spray = wet * min((speed / r["wet"]["refSpeed"]) ** r["wet"]["exponent"], 1.2)
    return wind, roar, spray


def source(cfg, sound_id, volume, ducks=()):
    """(dBFS RMS, dBFS peak) of one 2D source."""
    entry = cfg["sounds"].get(sound_id)
    if entry is None or volume <= 0:
        return None
    bus = entry["bus"]
    f = cfg["files"].get(sound_id, {"rmsDb": entry.get("rms_target") or -20, "peakDb": -6})
    user = cfg["user"].get(cfg["setting_for"].get(bus, ""), 1.0)
    duck = 1.0
    for d in ducks:
        duck *= cfg["duck"].get(d, {}).get(bus, 1.0)
    gain = db(entry["volume"] * volume * user * duck) + cfg["level"].get(bus, 0) + cfg["level"].get("master", 0)
    return f["rmsDb"] + gain, f["peakDb"] + gain


def scenes(cfg):
    p = ENGINE_PROFILE
    out = []

    def engine(layer, rpm_share, throttle):
        return (f"engine_{p}_{layer}", engine_gain(cfg, rpm_share, throttle))

    def road(speed, wet=0.0):
        wind, roar, spray = road_gains(cfg, speed, wet)
        return [("wind", wind), ("road_rumble", roar), ("road_wet", spray)]

    out.append(("idle at a standstill", [engine("idle", 0.0, 0.0), ("amb_city", 1.0)], (), True))
    out.append(("cruise 120 studs/s, part throttle", [engine("mid", 0.45, 0.4), *road(120)], (), True))
    out.append(("full throttle 220 studs/s", [engine("high", 0.85, 1.0), *road(220)], (), True))
    out.append(("pursuit: full throttle + own siren", [engine("high", 0.85, 1.0), *road(220), ("siren_wail", 1.0)], ("siren",), True))
    out.append(("wet road 180 studs/s", [engine("high", 0.75, 0.8), *road(180, 1.0), ("amb_rain", 1.0)], (), True))
    out.append(("cornering hard (squeal)", [engine("mid", 0.6, 0.7), *road(140), ("tire_squeal", 1.0)], (), True))
    out.append(("radio over a pursuit", [engine("high", 0.85, 1.0), *road(220), ("siren_wail", 1.0), ("radio_static", 0.25)], ("siren", "radio"), True))
    out.append(("hub on foot", [("amb_hq", 1.0)], (), False))
    out.append(("main menu", [("music_menu", 1.0)], (), False))
    rows = []
    for name, sources, ducks, driving in out:
        parts = []
        for sound_id, volume in sources:
            level = source(cfg, sound_id, volume, ducks)
            if level:
                parts.append((sound_id, level[0], level[1]))
        if not parts:
            continue
        total_rms = db(math.sqrt(sum(10 ** (r / 10) for _, r, _ in parts)))
        total_peak = db(sum(10 ** (pk / 20) for _, _, pk in parts))
        engine_rms = max((r for s, r, _ in parts if s.startswith("engine_")), default=None)
        others = [r for s, r, _ in parts if not s.startswith("engine_")]
        margin = engine_rms - max(others) if engine_rms is not None and others else None
        rows.append(
            {
                "scene": name,
                "driving": driving,
                "parts": parts,
                "rms": total_rms,
                "peak": total_peak,
                "engineMargin": margin,
            }
        )
    return rows


def check(cfg, rows):
    problems = []
    limit = cfg["limiter"]["maxLevel"]
    threshold = cfg["compressor"]["threshold"]
    for row in rows:
        if row["driving"] and row["engineMargin"] is not None and row["engineMargin"] < 3:
            problems.append(f"{row['scene']}: engine only {row['engineMargin']:.1f} dB above the next source")
        if row["peak"] > limit + 6:
            problems.append(f"{row['scene']}: coherent peak {row['peak']:.1f} dBFS, limiter at {limit}")
        if row["rms"] > threshold + 10:
            problems.append(f"{row['scene']}: summed RMS {row['rms']:.1f} dBFS far over the compressor")
    return problems


def report_lines():
    cfg = config()
    rows = scenes(cfg)
    lines = [
        "## Mix sheet (offline estimate)",
        "",
        f"From `tools/audio/mixsheet.py`: file RMS + base volume + runtime volume + bus level + default user",
        f"volume + ducks. Engine profile `{ENGINE_PROFILE}`. Limiter MaxLevel {cfg['limiter']['maxLevel']} dBFS,",
        f"compressor threshold {cfg['compressor']['threshold']} dB at {cfg['compressor']['ratio']}:1.",
        "",
        "| scene | sources (dBFS RMS) | sum RMS | coherent peak | engine over next |",
        "|---|---|---|---|---|",
    ]
    for row in rows:
        parts = ", ".join(f"{s} {r:.1f}" for s, r, _ in sorted(row["parts"], key=lambda p: -p[1]))
        margin = f"{row['engineMargin']:+.1f} dB" if row["engineMargin"] is not None else "-"
        lines.append(f"| {row['scene']} | {parts} | {row['rms']:.1f} | {row['peak']:.1f} | {margin} |")
    problems = check(cfg, rows)
    lines += ["", "Rules: " + ("all pass." if not problems else "; ".join(problems))]
    return lines


def main():
    cfg = config()
    rows = scenes(cfg)
    for line in report_lines():
        print(line)
    problems = check(cfg, rows)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
