# PATROLRIDER — Game Design Document

Version 0.1 · derived from `research/01`–`04` (see those files for sources and evidence levels).

## 1. Identity

**One line:** the trooper's seat in a no-hesi highway — *Ghost Driver's speed, Patrol Sim's job.*

The two reference experiences (Ghost Driver, Night Rider) are highway traffic-cutting games in which the
player is the runner and AI police give chase. PATROLRIDER takes the same proven primitives — dense
same-direction traffic, 140–220 mph, near-miss scoring, a deep garage, a night-and-rain look — and puts
the player on the other side: a highway patrol officer who finds a violator, lights them up and runs
them down through traffic.

Pillars, in priority order:

1. **Driving is the game.** Every reward comes from driving well at speed. No on-foot gameplay at launch.
2. **In pursuit within 60 seconds** of a first join, and every 3–4 minutes afterwards.
3. **A job with ranks.** Calls, stops, arrests, a career file and a 12-step rank ladder give the speed a purpose.
4. **Skill, not contact.** Suspects are stopped by sustained, clean, close pursuit and fictional gadgets.
   Collisions never help and always cost.
5. **Original everything.** Fictional city (Meridian City), fictional agency (Meridian Highway Patrol),
   invented marques, original audio.

Audience and rating target: all ages ("Minimal" maturity). Non-lethal, vehicle-only, no weapons, no injury.

Main competitor: Patrol Sim (on-foot first-person policing; highway division gated late). We differentiate
on driving and on being in a pursuit car on a highway immediately.

## 2. Core loop

```
PATROL ──► find a violator (radar lock / plate hit) or accept a dispatch call
        ──► STOP INITIATED (lights on, close behind)
              ├─ complies ──► TRAFFIC STOP (warning / citation) ──► CODE 4 ──► small reward
              └─ flees    ──► PURSUIT L1…L5 ──► ARREST PROGRESS ──► ARRESTED ──► CODE 4 ──► reward
                                         └─ visual lost ──► SEARCH ──► regained | ESCAPED
```

Session shape: join → (first time: 3-minute guided first pursuit) → patrol → pursuit every few minutes →
rank up / buy / customise at the station → back out. Target median session ≥ 15 minutes.

### 2.1 Patrol

- Free roam on a real-scale expressway network: city loop, bay straight, tunnels and a suspension bridge.
- **Radar** shows TARGET / LOCK / PATROL speeds for a front and a rear antenna. The target is the nearest
  vehicle in the beam. Auto-lock fires when a target exceeds the lane limit by the player's threshold
  (default +15 mph). The server owns every speed; the client only displays.
- **Plate reader** reads the vehicle ahead; BOLO / stolen flags raise an alert.
- **Dispatch** offers calls every 90–180 s while the unit is Available (12 s accept card). Declined calls
  go to another unit. A "Request call" action forces an offer after a 20 s cooldown.
- **Unit status**: Available (10-8) / En Route / On Scene / Busy — shown as a chip with a timer.

### 2.2 Traffic stop (low-intensity beat)

Initiating a stop on a violator rolls compliance on the server (base ≈ 55% comply, modified by the
violation and the player's rank band). A complying driver signals, pulls to the shoulder and stops; the
player stops behind, and picks **Warning** or **Citation** (both pay; citation pays more, warning builds
Conduct faster). No dialogue trees, no on-foot.

The first stop of a new player always flees.

### 2.3 Pursuit (the main event)

Two server-owned bars:

- **Suspect Resolve** (0–100). Drains from *Pressure* — any officer holding the pressure zone (close behind
  or alongside, within a speed margin) — faster with more officers; from **gadgets**; and from dispatch
  **assets**. Regenerates slowly whenever nobody has visual. As Resolve falls the suspect's top speed and
  risk-taking fall in steps, so progress is felt in the driving.
- **Arrest Progress**. Opens when Resolve < 35%. Fills while the suspect is slow and at least one officer is
  inside the box-in radius; pauses if the suspect accelerates away. Full bar → 2.5 s standstill confirm →
  ARRESTED sting (short slow-motion, light sweep, CODE 4 stamp).

**Suspects fight back.** Holding a gap is not enough. Every few seconds the suspect makes a move, and the HUD
announces it about half a second to a second before (amber, then red while it happens):

| Move | On the HUD | What the officer does |
|---|---|---|
| Run | FLOORING IT | full throttle, use the slipstream |
| Brake check | BRAKE CHECK | lift off early, do not hit it |
| Cut | CUTTING LEFT / RIGHT | go with it, look for traffic in that lane |
| Fake | FAKE LEFT / RIGHT | hold the lane, it comes back |
| Ram | RAMMING LEFT / RIGHT | drop back or move away |
| Exit dive | TAKING THE EXIT | get across in time or lose it |

An officer who is still in position afterwards has **beaten** the move: Resolve drops, Focus fills, a small
bonus (`STAYED ON`). Being shaken off gives the suspect a little Resolve back. A suspect that is beaten often
or nearly finished makes a mistake (`LOST CONTROL · CLOSE IN`): for four seconds pressure counts 1.75 times.

Six kinds of driver, named on the HUD, each with favourite moves: Runner, Weaver, Brawler, Ghost, Rookie,
Ace. Rookies turn up at low difficulty, Aces from difficulty 3. With everyone more than 140 studs back the
suspect floors it to get away for good; out of sight it slows down and hides in traffic or leaves the highway.

Aim: nearly every pursuit is won at difficulty 1; from difficulty 3 a beginner loses about one in three and
needs two to four minutes for the rest, while an expert still loses about one in ten. That is what simulated
officers measure (`docs/reports/pursuit.md`); real players have to confirm it.

**Contact policy:** hitting the suspect or civilians never drains Resolve or fills Arrest Progress. It
cancels the Clean Pursuit bonus, resets the Precision combo and reduces the payout.

**Precision combo (the references' near-miss loop, repurposed):** while running Code 3, each clean close
pass of a civilian vehicle at speed pays a small toast (`CLOSE PASS +$15 +10 XP`, `PRECISION +$40 +20 XP`)
and raises a multiplier on the eventual arrest payout. Any collision resets it.

**Focus:** fills from time in the pressure zone without collisions, clean passes and drafting; spent as a
short power boost.

**Gadgets** (two slots, cooldown rings; fictional):

| Gadget | Effect | Limit |
|---|---|---|
| Pulse Disabler | 2–3 s line-of-sight lock within range, then cuts the suspect's power for a few seconds and takes a Resolve chunk | cooldown; lock breaks without line of sight |
| Tracker Dart | suspect cannot be lost for 60 s (search phase skipped) | one per pursuit |

**Pursuit levels** (timed escalation, at least 60 s apart):

| Level | Trigger | Dispatch asset | Suspect |
|---|---|---|---|
| L1 | pursuit starts | — | flees on main roads |
| L2 | 30 s | AI unit attaches (adds pressure when near) | lane changes, takes exits |
| L3 | 90 s | Air unit (keeps visual; search timer halved) | side streets |
| L4 | 150 s | Roadblock ahead (suspect slows or diverts, Resolve chunk) | aggressive routing |
| L5 | 240 s | Tyre-deflation strip set by dispatch (large speed cut) | maximum speed |

**Losing the suspect:** marker solid while any unit (or air) has visual → flashes for a grace period →
last-known ✕ and an expanding search ring → ESCAPED after 35 s. The gap meter and a `LOSING SUSPECT`
warning make this legible.

**Co-op:** Resolve and Arrest Progress are shared. Credit is split by contribution with a floor, so a late
assist still pays; a squad bonus (+5% per squadmate on the same pursuit, to +20%) rewards coordination.

**Traffic thinning:** ambient density is reduced near an active pursuit for fairness and frame rate.

### 2.4 Incident types (launch)

Speeding · Reckless driving · Street racing (pair) · Stolen vehicle (plate hit) · BOLO match ·
Hit-and-run · Wrong-way driver · Impaired driver (weaving) · Evading from another unit ·
Robbery getaway vehicle (Elite). Each has a difficulty band (1–5), a suspect vehicle pool, a base payout
and its own dispatch phrasing (see `research/02` §4.2).

## 3. Vehicles

Speed bands (displayed, mph): civilian traffic 55–85 · Rookie 138–148 · Patrol 152–165 · Highway 172–188 ·
Specialized 190–202 · Elite 208–220. Suspects 120–210 scaled by difficulty.

Every car has its own handling profile — mass, weight distribution, drivetrain, gearing, tyres, suspension,
steering, camera feel and audio — not a speed number. Each garage card shows Top Speed, Power, Drivetrain
and 0–60.

| Tier | Rank gate | Vehicles (invented marques) | Character |
|---|---|---|---|
| 1 Rookie | 1 | **Halberd Sentinel** (full-size RWD sedan), **Corva Dart** (compact FWD sedan) | soft, forgiving / light, eager |
| 2 Patrol | 3–4 | **Halberd Outrider** (AWD SUV), **Halberd Sentinel PI** (pursuit-package sedan), **Marlow Vantage** (mid-size AWD sedan) | tall and planted / sharper Sentinel / balanced |
| 3 Highway | 6–7 | **Brannock Warden** (RWD V8 sedan), **Brannock Fury** (muscle coupe), **Halberd Outrider HP** (highway SUV) | powerful and tail-happy / raw / stable at speed |
| 4 Specialized | 9–10 | **Vireo Stratos** (AWD sport sedan), **Kestrel GT-R** (grand tourer), **Brannock Warden SRX** | precise / long-legged / brutal |
| 5 Elite | 11–12 | **Aurelia Vantor** (mid-engine supercar), **Vireo Apex** (AWD hypercar), **Brannock Fury Interceptor** | razor / unshakeable / muscle taken to the limit |

Fourteen at launch. Two free starters. Later vehicles cost credits and need the rank.
Automatic transmission by default; manual with real gear selection as a setting. ABS, traction and
steering assists default on.

Customization (persists): paint, finish, wheels/rims, tyres, tint, livery and markings, unit number, plate
(filtered text), spoiler, push bar, mirrors/trim; lightbar model, flash pattern, colours, auxiliary,
grille and rear lighting; siren tone set, horn; interior (dash theme, display theme, seat material, wheel,
equipment, ambient light); balanced performance setup (gearing bias, brake bias, steering ratio) that
trades one attribute for another and is never sold for Robux.

## 4. World

Meridian's expressways, highway only: a tight two-lane **Inner Loop** through the city, the three-lane **Bay Route**
along the water for top speed, and the **Harbor Link** suspension bridge between them, joined by four interchanges.
Laid out after the real Tokyo expressways at true scale (`docs/reports/world.md`), with our own names, signs and
buildings. Players start on the **Patrol Yard** beside the bay straight: a dealership and a workshop, nothing else.

Sixteen-player servers (expect about eleven). Traffic density is the content; other players are company.
Night, rain and emergency light on wet asphalt carry the look; a day/night cycle and weather presets ship
at launch with Low/Medium/High graphics presets.

## 5. Modes

All modes run in the same server and world as activities started from the mode menu.

| Mode | What it is | Launch state |
|---|---|---|
| Free Patrol | the open loop above | core |
| Training | guided first shift: drive, lights, radar lock, stop, pursuit | core (onboarding) |
| Highway Enforcement | timed shift on the loop: quota of verified speeders, score by accuracy | vertical slice |
| Time Attack | checkpoint routes, ghost-free, personal best and weekly board | vertical slice |
| Pursuit Challenge | fixed scenario (suspect, level, route), graded S–C, board | vertical slice |
| Elite Pursuit | rank-gated level 4–5 suspects with full asset ladder | vertical slice |
| Multiplayer Patrol | squads (invite, shared calls, squad bonus) inside Free Patrol | core social layer |

## 6. Progression and economy

- **XP → 12 ranks**: Cadet, Trooper, Trooper First Class, Senior Trooper, Corporal, Sergeant, Staff
  Sergeant, Lieutenant, Captain, Major, Commander, Colonel. Public thresholds. Prestige after Colonel is
  cosmetic only.
- **Credits** buy vehicles and cosmetics. The first session pays for the first upgrade.
- **Career file**: calls closed, arrests, clean arrests, stops, speeders verified, stolen vehicles
  recovered, distance, top speed, assists, time on duty; tabs for daily challenges, badges, history,
  leaderboards (weekly reset on Monday).
- **Conduct** (0–100): rises with clean arrests and warnings, falls with civilian collisions. High conduct
  gives a small payout bonus and cosmetic recognition; it also keeps the fantasy on the right side.
- **Daily challenges** (three per day) and a login streak give short-term goals; rank and tier unlocks give
  long-term ones.
- Targets: ≥ 50% of new players complete a first arrest; ≥ 9% reach rank 5 (Patrol Sim's observed ratios).

## 7. Monetization (no pay-to-win)

Sold: cosmetics and convenience only.

- Game passes: VIP (cosmetic set, chat tag, extra loadout presets) · Custom Plates · Lighting Lab (extra
  flash patterns and colours) · Siren Pack · Garage+ (more preset slots) · Private Patrol controls.
- Developer products: cosmetic bundles, seasonal collections, gift twins.
- Not sold: performance, top-tier vehicles as power, currency multipliers that change competitive outcome,
  or loss-recovery ("save your streak") products. The references rely on those; Patrol Sim out-earns them
  without, and they are the wrong fit for an all-ages audience. Currency packs remain an owner decision
  (benchmarks in `research/01` §D.3).
- Every purchase is validated on the server; receipts are idempotent.

## 8. Interface

Driving HUD (must not cover the road): speed/gear/RPM cluster bottom right; radar head bottom centre-left;
lights/siren strip; minimap with route top left or bottom left; dispatch transcript top right
(`DISPATCH: … / YOU: Copy, en route.`); pursuit HUD (Resolve, gap meter, level stars, Arrest Progress)
top centre only during a pursuit; toasts centre-low. Location cluster: street, heading, district,
speed-limit sign. Everything works on touch (joystick or slider steering, large context buttons) and
controller; HUD scale is a setting.

Menus: main menu, mode select, garage with live stat deltas and a cart, customization,
career file, settings (audio buses: master, engine, siren, radio, ambient, UI), tutorial.

## 9. Audio

Engine (per-vehicle profile, RPM/load driven), exhaust, transmission, tyres, suspension, collision, wind,
ambience, traffic pass-bys, sirens (wail, yelp, phaser, hi-lo, air horn), radio (alert tone, acknowledge
click, static bed, band-limited voice), dispatch, UI. Separate mix buses with user volumes; sirens duck
under the air horn; radio ducks engine slightly. All audio original (synthesised in `tools/audio`) or
platform-provided.

## 10. Live operations (after launch)

Weekly Saturday drop: one permanent vehicle or cosmetic set plus one time-limited collection; seasonal
events; weekly leaderboard reset; rotating featured incident type; squads → divisions (clubs) with weekly
goals. See `docs/LIVE_OPS.md`.

## 11. What we could not verify

Nobody on this project has played either reference: handling feel, camera constants and collision
response there are unmeasured (`research/01` §E.1). No YouTube footage could be watched
(`research/03`). Nothing in this repository has run inside Roblox Studio yet — see `docs/TESTING.md`.
