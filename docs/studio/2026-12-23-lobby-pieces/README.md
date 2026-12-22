# Lobby pieces: leaderboard, start gate, planter (2026-12-23, local session)

Hand-modelled in `assets/blender/roadkit/build_roadkit.py` after the owner's second reference set (the lobby of
the game he wants to match opens on big leaderboards and a yellow race gate). Our own design and wording, police
theme. Seen in Studio in the preview build (`assets/studio/DevYard.server.luau`), by day and at night. Nothing
uploaded.

| Piece | Size (studs) | Triangles | Origin and facing |
|---|---|---|---|
| `LeaderBoard` | 34 wide, 20 high panel, top of crest at 29.7, 12.2 deep with struts | 1,000 | ground, centre of the panel; front on -X, wide along Z |
| `LeaderBoardLens` | light trough under the hood, gold line under the header | 24 | same |
| `RaceGate` | posts 40 apart, 22.7 high, 13.5 clear under the lamps | 1,160 | ground, centre; front on -X, spans Z, the road passes along X |
| `RaceGateLens` | five start lamps, a strip up each post, two sensor eyes | 268 | same |
| `Planter` | 10 x 3.4, 5.1 high with the hedge | 168 | ground, centre; long along Z |

Whole pack now: 64 parts, 18,040 triangles (`assets/export/roadkit/pack/`).

## What is in the pictures

| File | Shows |
|---|---|
| `r1`, `r2`, `r3` | Blender renders: two boards from the front, the steel behind a board, the gate |
| `01-night-boards` | three boards at night on a paved strip with planters between them |
| `02-night-gate` | the gate at night: sign, clock, five red lamps, post strips, start line |
| `03-day-boards-and-gate-post` | late afternoon, boards and one gate post |
| `04-day-crest-and-header-close` | the shield crest and the top of a board up close |
| `05-day-gate-older-darker-tint` | the gate by day with a tint of 112 (too brown; it is 140 now, as in `03`) |
| `06-night-from-the-car` | what the driver sees from the chase camera 60 studs away |

## What it took to make them hold up in the engine

1. **A board is a lit screen.** With text alone the panel was black on a black sky and only the letters showed. The
   SurfaceGui now carries its own background bands, with `LightInfluence` 0.
2. **Metal glares.** The yellow gate on `Metal` at full tint went near white under the lamps. `SmoothPlastic` with a
   tint of (140, 140, 140) reads yellow by day and holds at night.
3. **Two modelling faults, fixed in Blender:** the crest came out as a pinwheel and the hedges inside out. Cause: an
   automatic normal pass flips single flat faces at random. The new pieces are wound by hand and skip that pass
   (`HAND_WOUND` in `build_roadkit.py`).

## Still weak

- From the car (`06`) the row text is about 8 pixels high at 60 studs. It reads from 30. The reference boards are
  the same; the header and the gold rows carry it from far away.
- The crest glows a little at night from the screen light in front of it.
- The yard behind the boards is empty sky in my test place. In the real yard they should stand in front of a
  building or the skyline.
- The start lamps are plain red discs. They want a small script: five on, then out, for a start.
