# UI, HUD and runtime audio — report

Everything here is **offline-tested** in the Lune harness (`tools/check.sh test specs/ui`: 11 spec files,
95 tests). Nothing has been seen in Roblox Studio: layout, fonts, rendering, input feel and sound are
**untested in engine** until the checklist at the end is walked.

## Visual language (`src/client/UI`)

| Module | Role |
|---|---|
| `Theme` | dark translucent panels (12,14,18 at 0.25, 0.18 at night), one accent per state (patrol blue, pursuit red, success green, warning amber, gold rank), Sarpanch for numbers, BuilderSans for text, RobotoMono for instrument digits, HighwayGothic for road signs; sizes at the 1920×1080 reference |
| `Components` | screens (`ResetOnSpawn = false`, Sibling z-order, `CoreUISafeInsets`, a root resized by 1/scale so edge anchors stay on the edges), panels with `UICorner` + hairline `UIStroke`, labels (never the 8 px default, `AutoLocalize = false`), chips, bars, buttons with key glyphs |
| `Glyphs` | gauges and icons from plain Frames: segmented rings (RPM arc, arrest ring, cooldowns), diamond pips, chevrons, cross, minimap arrow, dots |
| `Layout` | one `UIScale` per screen: `min(vp/1920, vp/1080)`, ×1.45 on phones, clamped 0.42–1.5, × HUD scale 0.75–1.25 |
| `Motion` | every tween; instant when `GuiService.ReducedMotionEnabled` |
| `Format` | units, gears R/N/1…, distances, clocks, money, compass, radar digits, RichText escaping |

## Screen inventory

| Screen (ScreenGui) | Where | Shown when | Instances (measured) |
|---|---|---|---|
| `Hud` | bottom right (touch: bottom centre) | driving, no menu | 155 |
| `Dispatch` | top right column | driving, no menu | 225 |
| `Pursuit` | top centre; combo toast centre-low | a stop / pursuit; reward card after | 336 |
| `Radar` | bottom centre-left (touch: beside the minimap) | driving, no menu | 67 |
| `Minimap` | top left | driving, no menu | 75 → 650 after the one-time road build |
| `Notifications` | toasts centre-low, banners top centre | on Notify | 61 (pooled) |
| `Menu` + `MenuBackdrop` | full screen | join (main), Menu action (pause), career | 395 + 3 |
| `Garage` | full screen | from the menu | 567 + the preview car |
| `Settings` | full screen | from the menu | 449 |
| `TouchControls` | both bottom corners | touch device while driving | 45 |

Whole client before the minimap build: **2,378** UI instances (`ClientUi.spec`). Minimap geometry: 2,980
road points → 740 after Douglas-Peucker, 527 segments in 48 culled cells; no instance is created per frame
(asserted over 90 moving frames). HUD text updates at ≤ 10 Hz, write-on-change (asserted).

## Audio (`AudioController`, `VehicleAudioController`, `RadioController`)

Buses master / engine / siren / radio / ambient / ui as `AudioFader`s → `AudioDeviceOutput`; 3D loops are
`AudioPlayer → AudioFader (gain) → AudioEmitter` on the part, heard through the Camera listener set in
`default.project.json`. Ids come from `Config/AudioManifest` with `AssetRegistry.Sounds` overrides; asset 0
creates nothing. UI cues fall back to the Roblox-owned clicks in the manifest, so menus are audible now
(4 manifest ids playable, 64 waiting for upload). Engine: three refRpm bands, equal-power cross-fade, pitch
rpm/refRpm (local car 2D, others 3D within 450 studs). Sirens/horn from `SirenSet`/`SirenTone`/`Horn`
(air horn ducks the siren to 20 %). Radio: squelch, alert tone, static bed, `AudioTextToSpeech`
(`AutoLocalize = false`, string `VoiceId`) through Bandpass + Distortion; identical lines reuse a cached
generation, new ones spend a 6/min token bucket (burst 3, ≤ 4/s): a burst of 8 new lines generated 3 and
showed 5 as subtitles. The player's own lines are never voiced.

## In-engine checklist (local session)

Screenshot each on PC (1920×1080), a phone (Device emulator, landscape ~844×390) and with a gamepad.

1. Join: main menu over the HQ orbit, title legible, officer card bottom right, gamepad focus on PATROL.
2. PATROL deploys and the HUD appears: speed / gear / RPM arc readable at speed, redline zone red, nothing
   in the centre of the road view. Fonts render (Sarpanch, BuilderSans, RobotoMono, HighwayGothic).
3. Location sign shows the road, cross street, heading and the correct limit; switch to km/h → round sign.
4. Q / Z / R change the lights / siren chips; siren audible once uploaded; H at Code 3 plays the air horn.
5. Dispatch: transcript fades after silence; an offer card counts down 12 s; E / X and the touch buttons
   answer; M opens the calls board (gamepad selection works).
6. Radar: T locks, J cycles FRONT/REAR/BOTH, `+N OVER` colours, plate reader, night theme after 18:30.
7. Pursuit: Resolve / gap bars, LOSING SUSPECT, arrest ring, secure prompt, gadget rings, combo toast,
   reward card adding up, rank-up line.
8. Minimap: rotates heading-up, smooth zoom-out at speed, route line, suspect blip flashing in grace.
9. Garage: preview car turns and is framed, stat deltas, buy / select / customize / cart / plate.
10. Settings: every row works with mouse, touch drag and gamepad; HUD scale visibly rescales.
11. Phone: pedals and steering pad under the thumbs, nothing under the notch or the top bar, HUD at bottom
    centre, radar beside the minimap.
12. Check the MicroProfiler: no UI work per frame beyond the HUD / minimap updates.
