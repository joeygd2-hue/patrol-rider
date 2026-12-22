"""Where the engine recordings come from and which moments of them are used.

SOURCES  the recordings (files in tools/audio/sources, all CC0 or CC BY; the
         licence record for people is assets/audio/SOURCES.md)
PASSES   stretches of a recording with a known engine speed: `on` = pulling
         (throttle open, rpm rising or held under load), `off` = overrun,
         `idle` = steady idle. Anchors are (seconds, rpm) read from the
         spectrogram; enginetrack.py follows the exact speed between them.

Cylinder counts were checked against the harmonic orders of each recording
(docs/AUDIO_PIPELINE.md), not taken from the uploader's title.
"""

SOURCES = {
    # id: (file stem, author, title, licence, engine)
    "113213": ("mustang_v8", "victormalloy", "Mustang Ehxaust.aif", "CC0 1.0", "Ford Mustang, cross-plane V8"),
    "119449": ("mustang85_v8", "lmbubec", "Ford Mustang Engine (1985).wav", "CC0 1.0", "1985 Ford Mustang, cross-plane V8"),
    "213976": ("hotrod_blown_v8", "Ears68", "Rough Idle-V-8HotRod-Startup-Idle-and Burnout-editedDR082.wav", "CC0 1.0", "supercharged cross-plane V8, open headers"),
    "213665": ("dyno_v8", "Ears68", "DynomometerPulls-1700HP-DR0000_0073-cutNamplified.mp3", "CC0 1.0", "1700 hp cross-plane V8 on a dynamometer"),
    "113206": ("maserati_v8", "victormalloy", "Maserati Exhaust 1.aif", "CC0 1.0", "Maserati V8"),
    "505321": ("s63_v8tt", "marcelweiss", "S63 AMG V8 Engine Revs", "CC0 1.0", "Mercedes-Benz S63 AMG, twin-turbo V8"),
    "415275": ("m3_i6", "ikbenraar", "BMWM3_02.wav", "CC BY 4.0", "BMW M3, straight six, on board"),
    "772801": ("c43_v6tt", "jerry.berumen", "mercedes benz c43 AMG exhaust rev slow rear", "CC BY 4.0", "Mercedes-AMG C43, twin-turbo V6"),
    "185152": ("formula_v6", "Ears68", "6-cyl-V-6-FormulaRaceCar-comeToStart-Burnout-Start-and Climb-056.wav", "CC0 1.0", "V6 formula hill-climb car"),
    "113214": ("porsche_f6", "victormalloy", "Porsche Exhaust.aif", "CC0 1.0", "Porsche 911, flat six"),
    "113216": ("porsche_f6_idle", "victormalloy", "Porsche idle.aif", "CC0 1.0", "Porsche 911, flat six"),
    "183654": ("frs_f4_dyno", "dezoris", "DynoJet Scion FR-S", "CC0 1.0", "Scion FR-S, flat four, on a dynamometer"),
    "273334": ("wrx_f4", "ulose2piranha", "WRX - Exhaust sounds", "CC0 1.0", "2003 Subaru Impreza WRX, turbo flat four"),
    "457560": ("lambo_v10_pull", "florianreichelt", "Acceleration of a Sports Car Engine like Ferrari or Lamborghini or Porsche", "CC0 1.0", "V10 (orders 2.5 and 5), launch through four gears"),
    "457559": ("lambo_v10_rev", "florianreichelt", "Sound of a Lamborghini Engine Start up and Kick Down", "CC0 1.0", "Lamborghini V10"),
    "457733": ("r8_v10", "Jonas_Jocys", "Audi R8 Idling Reving Backfire", "CC BY 4.0", "Audi R8, V10"),
    "112075": ("murcielago_v12", "cheesepuff", "Lambo idle and rev.mp3", "CC0 1.0", "Lamborghini Murcielago, V12"),
    # not engines
    "271337": ("peel_off", "therisingorder", "Car peels off", "CC0 1.0", "tyres spinning on asphalt"),
    "438638": ("tire_squeals", "craigsmith", "G39-21-Tire Squeals.wav", "CC0 1.0", "assorted tyre squeals on pavement"),
}


def P(src, kind, cyl, t0, t1, anchors, **kw):
    return dict(src=src, kind=kind, cyl=cyl, t0=t0, t1=t1, anchors=anchors, **kw)


# name -> pass. `size` = analysis window (samples), `guide` = tolerance.
PASSES = {
    # cross-plane V8, naturally aspirated
    "mus_idle85": P("119449", "idle", 8, 3.0, 16.5, [(3, 714), (16.5, 714)], size=16384, guide=0.05),
    "mus_idle": P("113213", "idle", 8, 8.9, 11.2, [(8.9, 1625), (10, 1618), (11.2, 1625)], size=16384, guide=0.06),
    "mus_on1": P("113213", "on", 8, 43.0, 46.1, [(43, 1600), (43.5, 2080), (44, 2550), (45, 2950), (45.9, 3144), (46.1, 3150)], size=8192, guide=0.1),
    "mus_on2": P("113213", "on", 8, 20.0, 21.8, [(20, 1573), (20.7, 2150), (21.2, 2850), (21.75, 3375)], size=6144, guide=0.1),
    "mus_off1": P("113213", "off", 8, 46.15, 47.9, [(46.2, 3130), (46.6, 2650), (47.0, 2300), (47.8, 1880)], size=6144, guide=0.1),
    # supercharged V8
    "rod_idle": P("213976", "idle", 8, 10.0, 24.0, [(10, 1207), (24, 1215)], size=16384, guide=0.06),
    "rod_wot1": P("213976", "on", 8, 34.6, 45.0, [], lo=5000, hi=7500, slew=6000),
    "rod_wot2": P("213976", "on", 8, 45.0, 62.0, [], lo=4500, hi=7500, slew=6000),
    "dyno_on1": P("213665", "on", 8, 1.6, 13.5, [], lo=3000, hi=8000, slew=2500),
    "dyno_on2": P("213665", "on", 8, 55.5, 67.4, [], lo=2500, hi=8000, slew=2500),
    "dyno_off1": P("213665", "off", 8, 13.75, 17.6, [], lo=2800, hi=7400, slew=2500),
    "dyno_off2": P("213665", "off", 8, 67.7, 71.5, [], lo=2800, hi=7400, slew=2500),
    # Maserati V8
    "mas_idle": P("113206", "idle", 8, 0.8, 6.8, [(0.8, 1300), (6.8, 1300)], size=16384, guide=0.05),
    "mas_on1": P("113206", "on", 8, 22.05, 23.5, [(22.05, 1440), (22.6, 1800), (23.0, 2350), (23.5, 3150)], size=6000, guide=0.1),
    "mas_on2": P("113206", "on", 8, 29.8, 31.2, [(29.8, 1500), (30.3, 2350), (30.7, 2900), (31.2, 3180)], size=6000, guide=0.12),
    "mas_on3": P("113206", "on", 8, 37.3, 39.8, [(37.3, 1530), (37.8, 2120), (38.6, 2175), (39.1, 2750), (39.8, 3525)], size=6000, guide=0.1),
    "mas_on4": P("113206", "on", 8, 13.3, 14.12, [(13.3, 1380), (13.7, 2700), (14.1, 4450)], size=5000, guide=0.14),
    "mas_off1": P("113206", "off", 8, 14.2, 15.1, [(14.2, 4350), (14.5, 3000), (14.8, 1700), (15.1, 950)], size=5000, guide=0.16),
    "mas_off2": P("113206", "off", 8, 31.3, 32.2, [(31.3, 3100), (31.5, 2450), (31.8, 1600), (32.2, 1050)], size=5000, guide=0.16),
    "mas_off3": P("113206", "off", 8, 23.62, 24.6, [(23.62, 3080), (23.9, 2480), (24.2, 1850), (24.6, 1150)], size=5000, guide=0.16),
    "mas_off4": P("113206", "off", 8, 39.95, 41.1, [(39.95, 3300), (40.3, 2250), (40.6, 1600), (41.1, 950)], size=5000, guide=0.18),
    "mas_off5": P("113206", "off", 8, 10.55, 11.6, [(10.55, 3950), (10.9, 2600), (11.2, 1500), (11.6, 750)], size=5000, guide=0.18),
    # Mercedes-AMG twin-turbo V8 (tone reference)
    "s63_on": P("505321", "on", 8, 3.02, 3.36, [(3.02, 1800), (3.2, 3000), (3.36, 3450)], size=4096, guide=0.12),
    # straight six
    "m3_idle": P("415275", "idle", 6, 84.0, 90.0, [(84, 749), (90, 749)], size=16384, guide=0.08),
    "m3_on1": P("415275", "on", 6, 0.4, 3.35, [(0.5, 1250), (1.5, 1350), (3.35, 5000)], lo=900, hi=8000),
    "m3_on2": P("415275", "on", 6, 4.1, 6.9, [], lo=2500, hi=8000),
    "m3_on3": P("415275", "on", 6, 130.2, 133.1, [], lo=2500, hi=8200),
    "m3_on4": P("415275", "on", 6, 141.5, 144.15, [], lo=3000, hi=8200),
    "m3_on5": P("415275", "on", 6, 144.45, 146.9, [], lo=3000, hi=8200),
    "m3_on6": P("415275", "on", 6, 57.8, 60.55, [], lo=3000, hi=8200),
    "m3_on7": P("415275", "on", 6, 45.6, 47.05, [], lo=1800, hi=8200),
    "m3_on8": P("415275", "on", 6, 47.6, 49.45, [], lo=1800, hi=8200),
    "m3_off1": P("415275", "off", 6, 148.4, 149.9, [], lo=2500, hi=8000),
    "m3_off2": P("415275", "off", 6, 150.2, 153.0, [], lo=1800, hi=8000),
    "m3_off3": P("415275", "off", 6, 56.0, 57.6, [], lo=2500, hi=8000),
    "m3_off4": P("415275", "off", 6, 139.4, 140.7, [], lo=2500, hi=8000),
    # V6
    "c43_idle": P("772801", "idle", 6, 0.0, 1.45, [(0, 852), (1.45, 860)], size=12000, guide=0.06),
    "c43_idle2": P("772801", "idle", 6, 21.5, 22.45, [(21.5, 920), (22.45, 860)], size=12000, guide=0.08),
    "c43_on1": P("772801", "on", 6, 5.6, 8.1, [(5.6, 1050), (6.3, 1750), (7.0, 2850), (7.5, 3400), (8.1, 3660)], size=5000, guide=0.12),
    "c43_on2": P("772801", "on", 6, 17.6, 19.05, [(17.6, 900), (18.0, 1900), (18.5, 2950), (19.05, 3480)], size=5000, guide=0.12),
    "c43_on3": P("772801", "on", 6, 40.6, 42.2, [(40.6, 1100), (41.0, 2100), (41.4, 3050), (42.2, 3650)], size=5000, guide=0.12),
    "c43_off1": P("772801", "off", 6, 8.2, 10.0, [(8.2, 3600), (9.15, 2380), (10.0, 1420)], size=5000, guide=0.1),
    "c43_off2": P("772801", "off", 6, 19.15, 20.8, [(19.15, 3350), (19.9, 2450), (20.8, 1400)], size=5000, guide=0.1),
    "c43_off3": P("772801", "off", 6, 42.3, 44.2, [(42.3, 3600), (43.15, 2420), (44.2, 1400)], size=5000, guide=0.1),
    "f6v_idle": P("185152", "idle", 6, 12.6, 15.7, [(12.6, 1575), (15.7, 1590)], size=12000, guide=0.06),
    "f6v_hold": P("185152", "on", 6, 4.25, 5.5, [(4.25, 7000), (4.6, 7000), (4.75, 6800), (4.9, 7040), (5.5, 7000)], size=4096, guide=0.08),
    "f6v_on1": P("185152", "on", 6, 15.9, 18.0, [(15.9, 1620), (16.5, 3150), (17.0, 3400), (17.5, 3900), (17.8, 4300), (18.0, 5300)], size=4096, guide=0.12),
    "f6v_on2": P("185152", "on", 6, 18.35, 20.15, [(18.35, 3700), (18.7, 4200), (19.05, 4750), (19.5, 5800), (19.75, 5700), (20.15, 6750)], size=4096, guide=0.12),
    # flat six
    "por_idle": P("113216", "idle", 6, 2.0, 15.0, [(2, 1228), (15, 1228)], size=12000, guide=0.07),
    "por_on1": P("113214", "on", 6, 24.7, 27.5, [(24.7, 1500), (25.5, 2000), (26.0, 2440), (26.6, 3000), (27.4, 3800)], size=6000, guide=0.1),
    "por_on2": P("113214", "on", 6, 17.05, 18.5, [(17.05, 1650), (17.4, 2200), (17.7, 2700), (18.0, 3400), (18.4, 3650)], size=5000, guide=0.1),
    "por_off1": P("113214", "off", 6, 27.7, 28.75, [(27.7, 3500), (28.0, 2600), (28.6, 1700)], size=5000, guide=0.14),
    # flat four
    "frs_on": P("183654", "on", 4, 7.6, 23.1, [], lo=2800, hi=8000, slew=2500),
    "frs_off": P("183654", "off", 4, 23.3, 25.6, [(23.3, 7400), (24.0, 5700), (25.0, 3900)], size=4096, guide=0.16),
    "wrx_on": P("273334", "on", 4, 22.35, 25.05, [(22.35, 960), (22.6, 1450), (22.9, 1930), (23.5, 1700), (24.3, 1860), (24.7, 1780), (25.05, 2300)], size=8000, guide=0.09),
    "wrx_off1": P("273334", "off", 4, 25.2, 27.2, [(25.2, 2260), (25.5, 2060), (26.0, 1760), (26.5, 1500), (27.2, 1160)], size=8000, guide=0.08),
    "wrx_off2": P("273334", "off", 4, 10.3, 11.4, [(10.3, 1980), (10.8, 1600), (11.4, 1240)], size=8000, guide=0.09),
    "wrx_idle": P("273334", "idle", 4, 0.3, 6.7, [(0.3, 720), (6.7, 722)], size=16384, guide=0.05),
    # V10
    "r8_idle": P("457733", "idle", 10, 0.0, 2.3, [(0, 802), (2.3, 802)], size=16384, guide=0.05),
    "r8_low": P("457733", "on", 10, 19.1, 24.6, [(19.1, 1900), (21.5, 1980), (23.5, 1930), (24.6, 1950)], size=12000, guide=0.05),
    "r8_mid": P("457733", "on", 10, 38.0, 45.9, [(38, 2930), (40, 2960), (42.5, 3190), (45.9, 3310)], size=8192, guide=0.05),
    "r8_hold": P("457733", "on", 10, 48.0, 53.8, [(48, 4130), (52, 4110), (53.8, 4270)], size=8192, guide=0.05),
    "r8_off1": P("457733", "off", 10, 63.4, 64.85, [(63.4, 8000), (63.6, 6960), (64.0, 5700), (64.3, 4320), (64.85, 2260)], size=4096, guide=0.1),
    "lam_idle": P("457559", "idle", 10, 5.0, 12.5, [(5, 1256), (12.5, 1256)], size=12000, guide=0.05),
    "lam_on1": P("457560", "on", 10, 0.75, 3.55, [(0.75, 1500), (1.4, 3050), (2.05, 4900), (2.6, 5600), (3.5, 7750)], size=4096, guide=0.12),
    "lam_on2": P("457560", "on", 10, 3.95, 5.7, [], lo=4500, hi=8500),
    "lam_on3": P("457560", "on", 10, 5.95, 7.9, [], lo=4500, hi=8500),
    "lam_on4": P("457560", "on", 10, 8.2, 10.1, [], lo=4500, hi=8500),
    "lam_kick": P("457559", "on", 10, 23.6, 24.1, [(23.6, 1700), (23.85, 4300), (24.1, 7700)], size=3000, guide=0.14),
    "lam_cut": P("457559", "on", 10, 24.15, 24.65, [(24.15, 7700), (24.65, 7500)], size=4096, guide=0.08),
    "lam_off": P("457559", "off", 10, 24.75, 26.1, [(24.75, 7000), (25.0, 5800), (25.2, 4850), (25.5, 3700), (26.0, 2650)], size=4096, guide=0.14),
    "lam_blipoff": P("457559", "off", 10, 17.65, 18.9, [(17.65, 2660), (18.0, 2350), (18.5, 1550), (18.9, 1300)], size=6000, guide=0.14),
    "lam_blipon": P("457559", "on", 10, 17.1, 17.6, [(17.1, 1500), (17.35, 2250), (17.6, 2640)], size=5000, guide=0.16),
    # V12
    "mur_idle": P("112075", "idle", 12, 8.6, 15.8, [(8.6, 1100), (15.8, 1095)], size=12000, guide=0.05),
    "mur_low": P("112075", "on", 12, 30.1, 34.6, [(30.1, 1560), (32.5, 1410), (33.2, 1560), (34.6, 1565)], size=10000, guide=0.08),
    "mur_mid": P("112075", "on", 12, 36.0, 48.0, [(36, 2790), (36.9, 2330), (37.9, 2600), (39.1, 2080), (39.8, 2700), (41, 2785), (41.9, 2430), (42.9, 2470), (43.7, 2870), (44.5, 2770), (45.3, 2200), (46, 2330), (46.8, 2830), (48, 2800)], size=6000, guide=0.09),
    "mur_on1": P("112075", "on", 12, 48.4, 50.8, [], lo=2500, hi=5500, slew=4000, size=6000),
    "mur_on2": P("112075", "on", 12, 53.4, 55.7, [], lo=2300, hi=5500, slew=4000, size=6000),
    "mur_off1": P("112075", "off", 12, 50.9, 52.4, [], lo=2300, hi=5500, slew=4000, size=6000),
    "mur_off2": P("112075", "off", 12, 55.8, 58.0, [], lo=2300, hi=5500, slew=4000, size=6000),
}

# name -> (source, from s, to s): backfires and tyres (tools/audio/recorded.py)
CLIPS = {
    "backfire_1": ("457733", 61.812, 62.06),  # one crack
    "backfire_2": ("457733", 3.172, 3.42),  # two shots
    "backfire_3": ("457733", 72.0, 72.26),  # two sharp shots
    "backfire_4": ("457733", 60.03, 60.46),  # a volley of seven
    "backfire_5": ("457733", 66.408, 66.8),  # a volley of four
    "squeal_1": ("271337", 0.4, 1.45),
    "squeal_2": ("438638", 51.2, 53.3),
    "squeal_3": ("438638", 55.0, 56.9),
    "squeal_4": ("438638", 17.1, 18.4),
    "skid_1": ("438638", 7.2, 10.4),
    "skid_2": ("438638", 42.6, 46.4),
    "skid_3": ("438638", 25.7, 29.0),
}
