"""The sound catalogue: every id in Config/AudioManifest, its bus, loop flag,
base volume, reference RPM (engine loops), file and recipe.

`ROBLOX_UI` entries are verified Roblox-account Creator Store assets
(research/05 §9.7) that need no upload; they have no file.
"""

import sounds

# id -> (bus, loop, baseVolume, refRpm or None, folder, recipe, rms target dBFS or None)
# rms None = one-shot, peak-normalised to -1.5 dBFS.
CATALOG = {}


def add(sound_id, bus, loop, volume, folder, recipe, rms=None, ref_rpm=None):
    assert sound_id not in CATALOG, sound_id
    CATALOG[sound_id] = dict(bus=bus, loop=loop, volume=volume, ref_rpm=ref_rpm, folder=folder, recipe=recipe, rms=rms)


# Sirens (four core tones + two siren-pack loops) and the air horn
for tone in ("wail", "yelp", "phaser", "hilo", "mechanical", "rumbler"):
    add(f"siren_{tone}", "siren", True, 0.9, "siren", lambda n, t=tone: sounds.siren(n, t), rms=-14)
add("siren_airhorn", "siren", True, 1.0, "siren", sounds.air_horn, rms=-13)

# Car horns (held loops; the chirp is a one-shot)
add("horn_standard", "siren", True, 0.8, "horn", lambda n: sounds.horn(n, (415, 494), 0.5, 1.0), rms=-15)
add("horn_dual", "siren", True, 0.8, "horn", lambda n: sounds.horn(n, (370, 466), 0.7, 1.0), rms=-15)
add("horn_deep", "siren", True, 0.85, "horn", lambda n: sounds.horn(n, (220, 277), 0.3, 1.0), rms=-15)
add("horn_air", "siren", True, 0.9, "horn", sounds.air_horn, rms=-14)
add("horn_short", "siren", False, 0.8, "horn", lambda n: sounds.fade_short(sounds.horn(n, (523, 622), 0.6, 0.18)))

# Engines: six profiles x three RPM bands
for profile, bands in sounds.ENGINE_BANDS.items():
    for index, label in enumerate(("low", "mid", "high")):
        _, _, exact = sounds.engine_loop_length(bands[index])
        add(
            f"engine_{profile}_{label}",
            "engine",
            True,
            0.85,
            "engine",
            lambda n, p=profile, b=index: sounds.engine(n, p, b),
            rms=-16,
            ref_rpm=round(exact, 1),
        )
for i in (1, 2, 3):
    add(f"exhaust_pop_{i}", "engine", False, 0.7, "engine", sounds.exhaust_pop)
add("trans_whine", "engine", True, 0.35, "engine", sounds.trans_whine, rms=-22, ref_rpm=4000)

# Tyres, road, wind, suspension, impacts
add("tire_squeal", "engine", True, 0.6, "vehicle", sounds.tire_squeal, rms=-18)
add("tire_skid", "engine", True, 0.6, "vehicle", sounds.tire_skid, rms=-19)
add("road_rumble", "ambient", True, 0.5, "vehicle", sounds.road, rms=-20)
add("wind", "ambient", True, 0.5, "vehicle", sounds.wind, rms=-21)
add("susp_thump_1", "engine", False, 0.6, "vehicle", lambda n: sounds.suspension_thump(n, 70))
add("susp_thump_2", "engine", False, 0.6, "vehicle", lambda n: sounds.suspension_thump(n, 95))
add("impact_light", "engine", False, 0.7, "vehicle", lambda n: sounds.impact(n, 0.15))
add("impact_medium", "engine", False, 0.8, "vehicle", lambda n: sounds.impact(n, 0.5))
add("impact_heavy", "engine", False, 0.9, "vehicle", lambda n: sounds.impact(n, 1.0))

# Radio
add("radio_static", "radio", True, 0.35, "radio", sounds.radio_static, rms=-24)
add("radio_squelch", "radio", False, 0.6, "radio", sounds.squelch)
add("radio_click", "radio", False, 0.6, "radio", lambda n: sounds.click(n, 1800, 22))
add("radio_alert", "radio", False, 0.8, "radio", lambda n: sounds.beeps(n, [(1000, 0.12), (1300, 0.12), (1600, 0.22)], 0.04, filt=sounds.RADIO))
add("radio_ack", "radio", False, 0.6, "radio", lambda n: sounds.beeps(n, [(1400, 0.06), (1400, 0.06)], 0.05, filt=sounds.RADIO))
add("radio_code4", "radio", False, 0.6, "radio", lambda n: sounds.beeps(n, [(1600, 0.1), (1200, 0.1), (900, 0.18)], 0.03, filt=sounds.RADIO))

# Radar
add("radar_beep", "ui", False, 0.6, "radar", lambda n: sounds.beeps(n, [(1800, 0.08)], 0.0))
add("radar_lock", "ui", True, 0.45, "radar", sounds.radar_lock_tone, rms=-20)
add("radar_alert", "ui", False, 0.7, "radar", lambda n: sounds.beeps(n, [(2000, 0.06), (0, 0.04), (2000, 0.06), (0, 0.04), (2000, 0.06)], 0.0))

# Ambience
add("amb_rain", "ambient", True, 0.5, "ambient", sounds.rain, rms=-22)
add("amb_city", "ambient", True, 0.4, "ambient", sounds.city, rms=-24)

# UI cues (ARCHITECTURE §6.6 ui ids are bare words)
for kind in ("click", "hover", "confirm", "error", "toast", "reward", "rankup", "purchase", "countdown", "go"):
    add(kind, "ui", False, 0.6, "ui", lambda n, k=kind: sounds.ui(n, k))

# Verified Roblox-account UI sounds usable without any upload (research/05 §9.7)
ROBLOX_UI = {
    "ui_roblox_click": (15675059323, "Roblox_UI_Bright_Click"),
    "ui_roblox_whoosh": (15674975792, "Whoosh_03"),
    "ui_roblox_notify": (17208361335, "Notification High"),
    "ui_roblox_stinger": (15675043410, "Tonal_Stinger"),
}

# Tolerances verify.py enforces
LOOP_RMS_TOLERANCE_DB = 1.5
PEAK_CEILING_DBFS = -0.3  # after OGG round trip
TARGET_PEAK_DBFS = -1.5  # loops, before encoding
ONESHOT_PEAK_DBFS = -2.0  # transients overshoot more in the codec
MIN_CODEC_SNR_DB = 6.0  # decoded vs synthesised waveform (perceptual codec: noise scores low)
