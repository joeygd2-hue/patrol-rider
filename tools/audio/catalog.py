"""The sound catalogue: every id in Config/AudioManifest, its bus, loop flag,
base volume, reference RPM (engine loops), file and recipe.

`ROBLOX_UI` entries are verified Roblox-account Creator Store assets
(research/05 §9.7) that need no upload; they have no file.
"""

import engineloops
import engines
import music
import recorded
import sounds
import ui_sounds

# id -> bus, loop flag, baseVolume, refRpm (engine loops), folder, recipe, RMS
# target dBFS (loops; None = one-shot, peak-normalised) and upload priority
# (1 = the game needs it to sound complete, 2 = variety; the local session
# uploads priority 1 first when the account's audio quota is tight).
CATALOG = {}

# Runtime buses (AudioController): engine = engine layers, induction, pops;
# effects = tyres, wind, road, suspension, impacts; music; ambient; siren
# (sirens and horns); radio; ui.
BUSES = ("engine", "effects", "siren", "radio", "ambient", "music", "ui")

# Engine banks in the first upload batch: with these five every one of the 28
# cars has a recorded engine (Config/EngineAudio FALLBACK lends them to the
# cars whose own bank follows in the second batch).
PRIORITY_ENGINES = ("v8", "v6", "i6", "v10", "v8_turbo")


def add(sound_id, bus, loop, volume, folder, recipe, rms=None, ref_rpm=None, priority=2, origin="synthetic", sources=()):
    """`origin`: "synthetic" (generated), "recording" (the real thing, cut and
    looped), "stretched" (recording resampled by more than 20 %) or "derived"
    (made from recordings of something else); `sources`: Freesound ids."""
    assert sound_id not in CATALOG, sound_id
    assert bus in BUSES, (sound_id, bus)
    CATALOG[sound_id] = dict(
        bus=bus, loop=loop, volume=volume, ref_rpm=ref_rpm, folder=folder, recipe=recipe, rms=rms, priority=priority,
        origin=origin, sources=list(sources),
    )


# Sirens (four core tones + two siren-pack loops) and the air horn
for tone in ("wail", "yelp", "phaser", "hilo", "mechanical", "rumbler"):
    add(f"siren_{tone}", "siren", True, 0.9, "siren", lambda n, t=tone: sounds.siren(n, t), rms=-14)
add("siren_airhorn", "siren", True, 1.0, "siren", sounds.air_horn, rms=-13)

# Car horns (held loops; the chirp is a one-shot)
add("horn_standard", "siren", True, 0.8, "horn", lambda n: sounds.horn(n, (415, 494), 0.5, 1.0), rms=-15)
add("horn_dual", "siren", True, 0.8, "horn", lambda n: sounds.horn(n, (370, 466), 0.7, 1.0), rms=-15)
add("horn_deep", "siren", True, 0.85, "horn", lambda n: sounds.horn(n, (220, 277), 0.3, 1.0), rms=-15)
add("horn_short", "siren", False, 0.8, "horn", lambda n: sounds.fade_short(sounds.horn(n, (523, 622), 0.6, 0.18)))

# Engines: ten banks x seven loops, cut from recordings (engineloops.py). Every
# loop is levelled to the same RMS; the runtime sets the layer balance
# (Config/EngineAudio).
for bank in engineloops.BANKS:
    for layer in engineloops.LAYERS:
        add(
            f"engine_{bank}_{layer}",
            "engine",
            True,
            0.85,
            "engine",
            lambda n, b=bank, ly=layer: engineloops.build(b, ly),
            rms=-16,
            ref_rpm=engineloops.BANKS[bank]["layers"][layer]["ref"],
            priority=1 if bank in PRIORITY_ENGINES else 2,
            origin=engineloops.origin(bank, layer),
            sources=engineloops.sources(bank, layer),
        )
# Backfires: single pops for the overrun, volleys for launches and the limiter
for i, clip, tail in ((1, "backfire_1", 0.05), (2, "backfire_2", 0.05), (3, "backfire_3", 0.05)):
    add(f"exhaust_pop_{i}", "engine", False, 0.8, "engine", lambda n, c=clip, t=tail: recorded.bang(c, t, 4), priority=1,
        origin="recording", sources=["457733"])
for i, clip in ((1, "backfire_4"), (2, "backfire_5")):
    add(f"exhaust_bang_{i}", "engine", False, 1.0, "engine", lambda n, c=clip: recorded.bang(c, 0.09, 8), priority=1,
        origin="recording", sources=["457733"])
add("turbo_whistle", "engine", True, 0.5, "engine", engines.turbo_whistle, rms=-20, priority=1)
add("turbo_blowoff", "engine", False, 0.6, "engine", engines.turbo_blowoff, priority=1)
add("supercharger_whine", "engine", True, 0.4, "engine", engines.supercharger_whine, rms=-20, ref_rpm=4000)

# Tyres, road, wind, suspension, impacts
add("tire_squeal", "effects", True, 0.6, "vehicle",
    lambda n: recorded.tyre_loop(n, ("squeal_1", "squeal_2", "squeal_3", "squeal_4"), 4.0, 4), rms=-18,
    origin="recording", sources=["271337", "438638"])
add("tire_skid", "effects", True, 0.6, "vehicle",
    lambda n: recorded.tyre_loop(n, ("skid_1", "skid_2", "skid_3"), 4.0, 5), rms=-19, origin="recording", sources=["438638"])
add("road_rumble", "effects", True, 0.6, "vehicle", sounds.road, rms=-19)
add("road_wet", "effects", True, 0.55, "vehicle", sounds.road_wet, rms=-20)
add("wind", "effects", True, 0.5, "vehicle", sounds.wind, rms=-21)
add("susp_thump_1", "effects", False, 0.6, "vehicle", lambda n: sounds.suspension_thump(n, 70))
add("susp_thump_2", "effects", False, 0.6, "vehicle", lambda n: sounds.suspension_thump(n, 95))
add("impact_light", "effects", False, 0.7, "vehicle", lambda n: sounds.impact(n, 0.15))
add("impact_medium", "effects", False, 0.8, "vehicle", lambda n: sounds.impact(n, 0.5))
add("impact_heavy", "effects", False, 0.9, "vehicle", lambda n: sounds.impact(n, 1.0))

# Turn signal relay: the contact closing and falling back
add("signal_tick", "effects", False, 0.5, "vehicle", lambda n: sounds.relay(n, 1.0))
add("signal_tock", "effects", False, 0.42, "vehicle", lambda n: sounds.relay(n, 0.72))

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
add("wiper", "effects", False, 0.4, "ambient", sounds.wiper)
add("thunder_near", "ambient", False, 0.9, "ambient", lambda n: sounds.thunder(n, 1.0), rms=-17)
add("thunder_far", "ambient", False, 0.6, "ambient", lambda n: sounds.thunder(n, 0.0), rms=-20)
add("amb_rain", "ambient", True, 0.5, "ambient", sounds.rain, rms=-22)
add("amb_city", "ambient", True, 0.4, "ambient", sounds.city, rms=-24)
add("amb_hq", "ambient", True, 0.9, "ambient", music.amb_hq, rms=-20)

# Music fallbacks (Config/AudioMix.MUSIC; a Creator Store track replaces them when chosen)
add("music_menu", "music", True, 0.8, "music", music.music_menu, rms=-17)
add("music_loading", "music", True, 0.6, "music", music.music_loading, rms=-24)

# UI cues (ARCHITECTURE §6.6 ui ids are bare words)
for kind, volume in ui_sounds.CUES.items():
    add(kind, "ui", False, volume, "ui", lambda n, k=kind: ui_sounds.cue(n, k), priority=1 if kind in ui_sounds.ESSENTIAL else 2)

# Verified Roblox-account UI sounds usable without any upload (research/05 §9.7)
ROBLOX_UI = {
    "ui_roblox_click": (15675059323, "Roblox_UI_Bright_Click"),
    "ui_roblox_whoosh": (15674975792, "Whoosh_03"),
    "ui_roblox_notify": (17208361335, "Notification High"),
    "ui_roblox_stinger": (15675043410, "Tonal_Stinger"),
}

# Upload priority 1 beyond the engines, pops and essential UI cues: what a
# first session hears in the hub, on patrol and in a pursuit. With the
# 100-uploads-a-month quota of an account without ID verification these go
# first (at most 60 files); the rest follow in the next month's batch.
FIRST_BATCH = (
    "siren_wail", "siren_yelp", "siren_phaser", "siren_airhorn", "horn_standard",
    "tire_squeal", "road_rumble", "wind", "impact_medium",
    "radio_squelch", "radio_alert", "music_menu",
)
for _id in FIRST_BATCH:
    CATALOG[_id]["priority"] = 1

# Tolerances verify.py enforces
LOOP_RMS_TOLERANCE_DB = 1.5
PEAK_CEILING_DBFS = -0.3  # after OGG round trip
TARGET_PEAK_DBFS = -1.5  # loops, before encoding
ONESHOT_PEAK_DBFS = -2.0  # transients overshoot more in the codec
MIN_CODEC_SNR_DB = 6.0  # decoded vs synthesised waveform (perceptual codec: noise scores low)
