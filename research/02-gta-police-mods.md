# 02 — GTA V police-mod ecosystem: what to learn, and how to translate it to PATROLRIDER

Research date: 2026-12-21. Scope: gameplay *functionality* only. No code, audio, art, names or trade dress from any mod, game or real product may be copied into PATROLRIDER. Everything in sections 4 and 5 is an original proposal.

## 0. How to read this report

Evidence tags used on every factual claim:

| Tag | Meaning |
|---|---|
| **[V]** | Verified: I read the primary text myself this session (raw source file, config file, PDF text, docs markdown). |
| **[V\*]** | Verified through a fetch tool that returns a *summary* of the page (lcpdfr.com, Wikipedia, forum posts) or a search-result digest. The fact is sourced to the URL, but wording and fine detail may be lossy. Treat numbers as "probably right, re-check before quoting". |
| **[M]** | From memory, not verified this session. |
| **[I]** | Inference or design reasoning of mine. |

Source IDs like (S7) refer to the source list in section 7. Things I tried and could not reach are in section 8.

Name checks requested in the brief:

- **"Prowler Radar"** exists: an LSPDFR plugin by opus49 and BenH, modelled on the Stalker Dual DSR [V\*] (S31).
- **"Dual Strike Radar"**: I found no plugin with this name on GitHub or the web. The closest real things are "Stalker Dual SL Radar" (LSPDFR/RPH, by FritoQC) [V\*] (S32) and "Seeker Dual DSR" (FiveM) [V\*] (S33).
- **"Dynamic Dispatch"**: I found no plugin with this name. The closest real things are "Dynamic Callouts" (LSPDFR callout pack, open source) [V] (S20) and the general LSPDFR "Dispatches (Callouts)" system.
- **Wraith ARS 2X has no Doppler audio.** Its sound list contains only beeps, transmit on/off, a menu "done" tone, four voice words and a plate-hit tone [V] (S1), and the author lists "Doppler style audio" under future features [V\*] (S34). Doppler tone exists on the real Stalker units [V] (S35) and in Prowler, Stalker Dual SL and Seeker [V\*].

---

## 1. Top design decisions (summary)

1. **Radar**: a three-window readout (TARGET / FAST-or-LOCK / PATROL) with direction chevrons, one antenna selector, a lock button and an auto-lock threshold. Casual default is "auto-lock on, front+rear"; a two-row "pro" layout is an unlockable option. The server owns all speeds.
2. **Dispatch**: text-first calls built from a fixed segment grammar (tone, addressee, opener, incident, vehicle, location, response). Optional voice is the same segment list played as short original clips. One queue, one voice at a time.
3. **Radio UI**: one context-sensitive quick-action strip (3–5 actions) whose contents change with the patrol state, plus a 12-second accept/decline call card. No free-form menu trees.
4. **Lighting**: four stages (Off, Caution, Code 2, Code 3) on one button, a tone-cycle button, and hold-for-air-horn. Takedown light and rear advisor are separate toggles for players who want them.
5. **Takedowns**: no contact-based mechanic. An "arrest progress" bar fills from sustained proximity and containment, a suspect "resolve" bar is worn down by time under pressure and fictional gadgets, and a short standstill timer converts the stop into an arrest cut-scene.
6. **Pursuit ladder**: five pursuit levels that unlock backup assets on timers, with a "visual lost → last-known marker → search → escaped" branch taken straight from how LSPDFR communicates pursuits.

---

## 2. Findings: LSPDFR and its plugin ecosystem

### 2.1 LSPDFR core

**Callout ("Dispatch") flow**

- A callout is a class with a name and a probability attribute (`CalloutInfo("Name", CalloutProbability.Medium)`) and five lifecycle hooks: before-display, displayed, accepted, not-accepted, process (called continuously), end [V] (S10). Probability enum values visible in the SDK assembly include VeryLow, Medium, VeryHigh and Always [V] (S12).
- Before display the callout picks a spawn point (the official examples use a road point about 250–300 m from the player), shows an area blip of 15–30 m radius on the minimap, enforces a minimum distance to the player, and sets a message and a position [V] (S10, S11).
- The offer appears as a notification at the bottom-left; the minimap may enlarge to show the approximate location; the player presses **Y** while the prompt is on screen to accept [V\*] (S13). The accept-window length is not stated on the wiki page. From memory it is roughly 10–15 seconds [M].
- If the player does not accept, callout packs clean up and many play an "another unit is taking the call" line [V] (S16, S17); with Computer+ installed the call is assigned to an AI unit and stays visible in the active-calls list [V] (S16, S24).
- Global frequency is one number: `Callouts.Multiplier` (default 250, 0 disables). Ambient "world events" have their own interval multiplier and a cap of one concurrent event [V\*] (S14).
- The Police Radio menu has "Available for Calls" (busy toggle) and "Request call" (force a callout) [V\*] (S15).

**Scanner audio: the clip-concatenation system** (this is the part most worth copying *as a structure*)

- `PlayScannerAudio("A B C")` takes space-separated file names from the game's `Police Scanner` folder and plays them back to back. Passing a base name such as `WE_HAVE` picks a random numbered variant (`WE_HAVE_01`, `WE_HAVE_02`); passing the numbered name plays exactly that clip [V] (S10).
- `PlayScannerAudioUsingPosition(text, position)` replaces the token `IN_OR_ON_POSITION` with location audio derived from a world position [V] (S10).
- "Audio will only play if no other scanner audio is currently playing" [V] (S10). There is no queue: a new line is dropped while one is playing.
- Token sequences actually used by open-source callouts [V] (S11, S16, S17, S18, S19):
  - `WE_HAVE CRIME_GRAND_THEFT_AUTO IN_OR_ON_POSITION`
  - `CITIZENS_REPORT CRIME_RESIST_ARREST IN_OR_ON_POSITION`
  - `DISP_ATTENTION_UNIT` + `DIV_01 ADAM BEAT_12` + `WE_HAVE_01 CRIME_VEHICLES_RACING IN_OR_ON_POSITION` (addressee first, built from division / unit-type / beat clips)
  - `DISP_ATTENTION_UNIT … CITIZENS_REPORT CRIME_DUI IN_OR_ON_POSITION`
  - `SUSPECTS_LAST_REPORTED IN_OR_ON_POSITION` (pursuit/search update)
  - `ATTENTION_01 OFFICERS_REPORT_01 BANK_CAR UNITS_RESPOND_CODE_99_01`
  - `ATTENTION_THIS_IS_DISPATCH_HIGH WE_ARE_CODE FOUR NO_FURTHER_UNITS_REQUIRED` (end of incident)
  - `OTHER_UNIT_TAKING_CALL` (declined call)
- So the grammar in practice is: **[attention + addressee] + [source: we have / citizens report / officers report] + [crime] + [in/on + location] + [response code]**, with a separate fixed "code 4" closer.
- Unit call sign in these packs is `Division-UnitType-Beat`: division 1–10, a unit-type word chosen from a folder of clips, beat 1–24 (defaults "1-LINCOLN-18" in the config, "DIV_01 ADAM BEAT_12" in code) [V] (S17, S18).

**Pursuits**

- Three ways to start: the player initiates (for example a vehicle fails to stop for a traffic stop), an AI officer initiates, or a callout creates one [V\*] (S21). In code: create a pursuit handle, add suspects, optionally add officers, mark it active for the player, poll "is still running" [V] (S10).
- Start is signalled by a "Pursuit Initiated" notification and a flashing red-and-blue minimap [V\*] (S22).
- **Visual state is shown on the blip**: solid red blip while an officer has visual; the blip flashes when nobody has visual; after a set time the blip is replaced by a solid black ✕ at the last reported position; the ✕ stays until visual is regained or the pursuit is called off; the pursuit is called off automatically if visual is not regained in time. During the search the flashing minimap is turned off and each officer's view cone is drawn [V\*] (S21).
- Tunables: suspect escape time 90 s; max 10 officers per suspect and 20 per chase; traffic density is multiplied by 0.5 during chases; the camera can focus on suspects; escaped suspects can be re-encountered later (45 s minimum interval) [V\*] (S14).
- A Pursuit Menu (N) changes the responsible agency and toggles "pursuit tactics" for AI units [V\*] (S21).
- **Pursuit update audio**: not documented on the pages I could read. From memory the scanner announces heading/street updates periodically and when visual is lost [M]. A callout example posts a text update in the form "Pursuing Officer: Suspect is on {street}. Speed is {n} MPH." [V] (S16).
- **How suspects flee** (base mod): not documented on the pages I could read. In the examples a fleeing driver is simply given a "cruise at speed, emergency driving style" task before the pursuit starts [V] (S10); an ambient "speeder" event boosts the car's power by 1.7× and sets a cruise speed of 1.8× the original (clamped), and ends itself if the player is more than 300 m away [V] (S18).
- **End conditions**: suspect arrested, suspect escaped (timer above), or forced end by a plugin [V] (S10, S14). Third-party callouts then post a "code 4" text notification and play the code-4 scanner line after about 4 s [V] (S16).

**Backup**

- Hold **B** to "call it in" (starts a pursuit of the suspect, alerts nearby officers, opens the Backup Menu) [V\*] (S23).
- Response types: **Code 2** (lights/siren only to clear heavy traffic), **Code 3** (lights and siren), **Pursuit** (only offered during a pursuit), **Transport** (only after an arrest) [V\*] (S23). SDK names: `EBackupResponseType` = Code2, Code3, Pursuit, SuspectTransporter; `EBackupUnitType` includes LocalUnit, StateUnit, SwatTeam, NooseTeam, AirUnit, Ambulance, Firetruck [V] (S12).
- The menu can be filtered by agency; with no agency chosen the closest available unit of that type is sent; a map waypoint can set the response location [V\*] (S23).

**Traffic stop flow** [V\*] (S25)

1. On duty in a police vehicle, pull in behind the target and press Shift (keyboard) or A (controller). An eligible vehicle gets a blip; the driver does not react yet.
2. Turn on the siren behind the blipped vehicle to signal it to pull over.
3. The driver looks for a safe place to stop. If they fail to stop, a pursuit may begin.
4. Optional: overtake and the vehicle follows you to a better spot; the horn acts as a megaphone.
5. Walk to an occupant and use prompts: ask for ID, ask them out of the vehicle, issue a ticket or warning, dismiss.

A random-scenario multiplier (`TrafficStop.ScenarioMult`) controls how often a stop turns into something else [V\*] (S14).

**Police computer and radio** [V\*] (S15, S26)

- Computer: Q / X. Type a name or a plate, Enter to search, Tab cycles through IDs already collected.
- Police Radio (inside the Interaction Menu, M): radio animation style, Available for Calls, Request call, Request Records Check, Close Nearby Roads.
- Vehicle submenu includes "Emergency signals: lights / lights and sirens / off" [V\*] (S26). So base LSPDFR has a three-state emergency signal.

### 2.2 Callout packs and ambient-event scheduling

| Plugin | What it shows us | Evidence |
|---|---|---|
| **Traffic Policer** (Albo1125, open source) | Ambient traffic offences are attached to *existing nearby traffic*: every 100 ms it looks at the 15 nearest vehicles and rolls a 1-in-N chance per not-yet-considered driver, for each offence type. Defaults (1 in N): speeder 60, mobile phone 90, no lights at dark 110 (20:00–07:00 only), unroadworthy 130, drunk 140, drug driver 140, no brake lights 150, no helmet 180, burnout/rev when stationary 190, broken down 200, stolen vehicle 220, street race 280. A minimum gap of 40 s (max 200) is enforced between events, and no event starts while a callout, a traffic stop or a pursuit is active. Options: blip the offender, show a description (both described as "only recommended for unexperienced traffic officers"). | [V] (S18) |
| **Assorted Callouts** (Albo1125) | Per-callout enable + frequency (1 = rare … 6 = often, default 2); "other unit taking call" audio toggle; call sign config; an End-call key and a Talk key. Includes Hot Pursuit, Organised Street Race, Stolen Police Vehicle, Traffic Stop Backup. | [V] (S17) |
| **UnitedCallouts** (sEbi3, MIT) | 25 callouts; each has several possible locations and outcomes; per-callout on/off; optional AI backup that matches the call type; End = force-end key, Y = dialogue key. | [V] (S19) |
| **Dynamic Callouts** | Callout pack with a menu; nothing structural beyond the above. | [V] (S20) |
| **Code 3 Callouts** | Search digest says dispatch periodically asks for your status, and ambient events can generate a 911 call. | [V\*] (search digest only) |

Takeaways for scheduling [I]: (a) cheap ambient violations should be *promoted from real traffic near the player*, not spawned as set pieces; (b) every generator must check "is the player already busy"; (c) one global cooldown plus per-type weights is enough; (d) a beginner aid that marks offenders is normal even in the simulation community.

### 2.3 Stop The Ped, Ultimate Backup, Automatic Roadblocks, LSPDFR+

**Stop The Ped** (BejoIjo, closed source, v4.9.5.4) [V\*] (S27): richer stop interactions (ID, questioning, breath and drug tests, pat-down, arrest/release, escort), yellow blip for stopped and red for arrested, an on-foot vehicle stop for checkpoints, a traffic-stop menu with configurable question lists, a context menu for tow / coroner / slow-traffic, a tackle and a short sprint boost (default 3 s). Relevance to PATROLRIDER: low. It is an on-foot plugin; the only driving-relevant idea is "ask the driver to follow you to a safer spot".

**Ultimate Backup** (BejoIjo, closed source, v1.8.7.1) [V\*] (S28): replaces the backup menu. Unit families: local/state patrol, SWAT, air units, ambulance, fire, special units, transport, coroner, partner units that follow you. Code 2 units arrive calm, Code 3 units arrive ready. Pursuit backup units exist; a spike-strip unit "automatically detects the target vehicle during a pursuit"; a panic button dispatches a configured set of units; units and vehicles are defined per region in XML. Standing face to face with a unit you can dismiss it or toggle hold/follow.

**Automatic Roadblocks** (yoep, open source, v0.8.1) [V] (S29) [V\*] (S30). This is the best reference for an escalation ladder:

- Five **pursuit levels**. Each level has a dispatch factor (0.10, 0.15, 0.20, 0.30, 0.35) and an automatic level-increase factor (0.20, 0.15, 0.05, 0.025, 0) [V].
- Timers: first roadblock no sooner than 90 s into a pursuit; at least 60 s between roadblocks; at least 90 s between automatic level increases; spike strip included with probability 0.4 [V].
- Level rises with pursuit duration, number of roadblocks already used and suspect behaviour [V\*].
- Pursuit states it tracks: Inactive, ActiveChase, ActiveOnFoot, ActiveVisualLost [V].
- A "dispatch now" hotkey lets the player request a roadblock; roadblock units join the pursuit after the suspect passes [V].
- Custom scanner audio announces deployment and each level increase [V]. The page says its current audio is taken from a commercial racing game [V\*]. That is exactly what we must not do.

**LSPDFR+** (Albo1125, open source; marked obsolete for LSPDFR 0.4) [V] (S9):

- A pursuit-tactics menu with three AI postures (safe / slightly aggressive / full-out) and an **Automatic** checkbox. In automatic mode the posture is a three-way choice made from the player's position relative to the suspect: one positional test selects the middle posture, otherwise a gap of more than 130 units selects the most assertive posture, otherwise the cautious one. (The first test's source line was cut off in my reading; it compares the player's distance to a point just ahead of the suspect with another distance, so I read it as "player is level with or ahead of the suspect" [I].)
- AI units are ordered by distance and given staggered ideal following distances (+15 units each), so they form a line rather than a clump.
- `AutoPursuitBackupEnabled=false` stops ambient units joining unless the player asks.
- Also: a ticket menu with fines (max 5000) and licence points (max 12), a court system that resolves later, and persistent statistics (it counts pursuits).

Translation [I]: one "backup posture" setting with an Auto default, staggered follow distances for AI units, and a persistent stats counter are all cheap and valuable. The specific vehicle-contact behaviours behind those postures are out of scope for us.

### 2.4 Police SmartRadio and Grammar Police

**Police SmartRadio** (Albo1125, open source, v1.2) [V] (S5–S8) [V\*] (S36)

- **UI**: a radio graphic anchored to a screen corner (default bottom-right, scale 0.6, eight anchor options plus a drag "edit mode"). It shows **3 buttons per page**; you move a highlight with next/previous, change page with left/right, and confirm with select.
- **Inputs**: keyboard C toggles, G/T next/previous, Z select, arrow keys change page. Controller: D-pad Left toggles, D-pad Down/Up next/previous, X select.
- **Context sensitivity**: with `AlwaysDisplayButtons=false`, a button only appears when its action makes sense (End Call is hidden when no call is running). There are separate button sets for on-foot and in-vehicle. `ResetToPageOneOnOpen` option.
- **Feedback**: a scroll sound and a select sound, and the officer plays a radio-chatter animation on select.
- **Built-in actions**: plate check, panic, person check, end call, and a "request authorisation for a forced stop" action. Other plugins register their own buttons through an API (action + "is available" predicate + button name).
- **Plate check sequence** (a good template for a multi-step radio exchange): officer line as text ("Dispatch, can you do a plate check… {model}, plate {plate}") → dispatch "stand by" → voice: an intro clip (3 variants), then **one clip per plate character**, then one clip per flag category (stolen / traffic violation / warrant / no flags / proceed with caution) → result card: plate, model, registration year, registered owner, citations, flags.
- **Panic**: plays a short tone and requests 3–5 patrol units and 0–2 tactical units at Code 3.
- **Authorisation pattern**: the forced-stop request is answered after 4 s with granted/denied depending on how many occupied civilian vehicles are nearby (more than 7 → denied); success is recognised when the target is almost stationary within 18 m of the player for 3.5 s. We do not take the manoeuvre, but "dispatch grants or denies based on civilian density" and "standstill-within-range timer" are both reusable abstractions.

**Grammar Police** (opus49, closed source, v1.8.3) [V\*] (S37, S38): speech-recognised dispatch commands with a hold-to-talk key (default Right Alt), multiple selectable 10-code sets, an **on-screen radio for non-verbal use**, an optional on-screen player-status and location line, and a configurable call sign of 1–4 hyphen-separated sections with numbers 1–9999 and 26 phonetic words Adam…Zebra (examples on the page: 1-LINCOLN-18, 517, VICTOR-SAM-109, ADAM-12). Test phrases quoted on the FAQ: "Show me ten eight", "Requesting code three backup". The full phrase list is in a file inside the download, which I did not obtain.

Translation [I]: voice recognition is a skip on Roblox. The *status vocabulary* (available, en route, on scene, busy, clear) and the idea that the player "says" a status with one button are the valuable parts.

### 2.5 Police computer / MDT plugins

- **Computer+** (PieRGud and others, open source) [V] (S24): opened by holding E / D-pad Right in a stationary police vehicle; person and vehicle search with fields pre-filled from the current traffic stop ("all you have to do is press a button"); extra record fields (times stopped, citation count, insurance); **Active Calls screen listing all dispatched callouts including ones AI units take**; recent-searches list; ALPR hits added automatically; citation and arrest-report forms; red/green colouring on flagged fields; a stolen flag; department-specific backgrounds; can run without pausing the game.
- **Callout Interface** (opus49) [V\*] (S39) [V] (S40): a menu to start callouts, a force-random-callout key, an "advanced MDT with multiple status buttons and tabs", **callouts sent silently to the MDT log while you are busy**, a multi-camera ALPR with automatic blips, and an external plate display. Its API adds a description, a priority string such as "Code 2" and an agency to each callout, and lets a running callout push short messages (60-character lines, rate-limited) to the MDT.
- **MDT Pro** [V\*] (search digest): a browser-based computer served locally; its Active Call page is fed by Callout Interface.

Translation [I]: the three reusable pieces are (1) auto-filled lookup (never make a player type a plate on a phone), (2) a shared active-calls list that also shows calls other units took, (3) a per-call message log.

### 2.6 Radar plugins and real radar layouts

**Wraith ARS 2X** (WolfKnight, FiveM, MIT licence, v1.3.2) — read in full [V] (S1–S4)

*Display.* Two antenna rows, front on top and rear below. Per row: mode lamps SAME / OPP / XMIT; a large three-digit **target** window with away/closing arrows; a smaller **fast** window with FAST and LOCK labels and its own arrows. One shared **patrol speed** window. A PWR button. Seven-segment font with dim "888" ghost digits behind the live digits.

*Remote control* (opened with F5, mouse-driven): per antenna, three buttons — SAME (lock/release), XMIT/HOLD, OPP (lock/release) — plus MENU, PLATE READER, HELP, UI SETTINGS and TOGGLE DISPLAY.

*Hotkeys.* Lock/unlock front speed Numpad 8, rear Numpad 5; lock front plate Numpad 9, rear Numpad 6; L toggles a key lock that disables all radar keys.

*Behaviour.*

- Each antenna has a mode (none / same lane / opposite lane / both) and a transmit-or-hold state. Power-on takes 2 s.
- Detection uses five parallel "beams" relative to the patrol car: three for the same direction (centre and 5 units either side) and two offset to the left (10 and 17 units) for oncoming lanes. Range is 350 units × a sensitivity setting (five steps, 0.2–1.0, default 0.6), set separately for same and opposite.
- A target must be moving, in line of sight, and roughly parallel to the patrol car's heading: vehicles whose heading differs by 45°–135° (cross traffic) are ignored.
- **Target window = "strongest" return = the physically largest vehicle in the beam. Fast window = the fastest vehicle that is smaller than and faster than the strongest one.** With both antennas on, four speeds are tracked.
- **Lock** copies the fast speed if one is showing, otherwise the target speed, into the fast window and shows LOCK. It plays a beep and then two voice words: antenna ("front"/"rear") then direction ("closing"/"away").
- **Fast lock (auto-lock)**: when enabled, the first speed over the "fast limit" locks automatically. Limit is adjustable 5–200 in steps of 5, default 60; a server option restricts auto-lock to player-driven vehicles.
- Operator menu (MENU steps through items, the XMIT buttons change the value, a mode button exits): fast display on/off, same-lane range 1–5, opposite-lane range 1–5, beep volume, voice volume, plate-reader volume, units (mph / km/h). Settings persist.
- Scan rate adapts: 5 scans/s when the patrol car is stationary, 2 scans/s when moving; the candidate vehicle list is refreshed every 3 s.
- A front-seat passenger can view and (optionally) operate the unit; state is synced between the two.
- UI can be moved and scaled (0.25×–2.5×, default 0.75×) with a safe-zone setting, saved per player.
- Sounds: beep, transmit-on, transmit-off, menu-done, "front", "rear", "closing", "away", plate hit.
- I found **no day/night brightness control** in the script, markup or stylesheet (text search for bright/night/dim returned nothing).

*Plate reader.* Front and rear readers scan from 5 to 50 units ahead/behind every 0.5 s, only reading when the car's front or rear faces the reader. Shows plate text on a plate graphic. The player can lock a reader. A **BOLO plate** (up to 8 characters) can be entered; a match locks the reader automatically and plays the hit tone. Scan and lock events are exposed to other scripts.

**Other radar plugins**

| Plugin | Platform | Notes | Evidence |
|---|---|---|---|
| Prowler Radar (opus49, BenH) | LSPDFR | Based on Stalker Dual DSR; four modes including stationary and moving; fast tracker (strongest vs fastest); auto-lock with a maximum speed; v1.3 added on-screen remote, Doppler sounds, configurable beam width, plate reader, minimum target speed, optional police-vehicle requirement. Display is a fixed screen overlay. | [V\*] (S31) |
| Stalker Dual SL Radar (FritoQC) | LSPDFR/RPH | Three displays Patrol / Target / Fast; same and opposite direction; Doppler audio with a toggle key; mph/km/h; F9 HUD (hold to move), F10 power, Numpad 9 lock. Auto-lock is "planned". | [V\*] (S32) |
| Seeker Dual DSR | FiveM | Three windows TARGET / FAST / PATROL; remote buttons LOCK, ANT (front / rear / both), XMIT, MOV/STA, FAST LOCK, SEN (range), VOL / SQL / PS / LIGHT; self-test on power-up; Doppler off by default; squelch was removed after users complained of constant hum. | [V\*] (S33) |
| RS9000 (randomsean, MIT) | FiveM | Dual antennas, multi-mode, control panel on Ctrl+X, default fast limit 80, beep toggle, plate reader toggle. | [V] (S41) |
| Traffic Policer "Speed Checker" | LSPDFR | Not a dash radar. Three modes: **fixed point** (a marker you position on the road), **average speed** (start/stop/reset keys) and **hand-held speed gun**. Shows model and speed; speed turns red above a threshold (default 70, adjustable in game with PageUp/PageDown); can show a flag (stolen / uninsured / owner wanted) with a blip sound; flags surface with a configurable chance (default 15%). | [V] (S18) |
| ProLaser4 (TrevorBarns) | FiveM | A hand-held lidar resource from the Luxart author; listed, not studied. | [V] (repo listing only) |

**Real units (layout only; manuals carry proprietary notices, so nothing is reproduced here)**

- **Stalker DUAL / DUAL SL** [V] (S42): three three-digit windows left to right. Left = **TARGET** (strongest target). Middle = dual purpose: shows the **FAST**er target, or a **LOCK**ed speed; FAST and LOCK icons say which. Right = **PATROL** (own speed; the operator is expected to confirm it tracks the speedometer; it can be blanked after a lock). Icons: XMIT, FRONT, REAR, SAME (absence means opposite-lane mode), LOCK, FAST, plus fault icons. Keys include ANT (front/rear), XMIT/HOLD, LOCK/REL and patrol-speed blank.
- **Stalker DSR 2X** [V] (S35): the two-row version that Wraith imitates. Left column = target windows (front on top, rear below, described as orange); middle column = lock/fast windows (red); right = one patrol window (green). Per-antenna XMIT / OPP / SAME icons; a red arrow beside each speed shows direction; holding an antenna shows a hold indication in its lock window. Every lock is followed by a **three-word voice call-out: antenna / mode / direction**. **Doppler audio**: a continuous tone whose pitch tracks target speed, volume levels 0–4, compensated for patrol speed so the operator can learn speed by ear; several tones can be heard when several targets are tracked. Separate beep volume (0–3) and voice volume (0–3). Display brightness is automatic or manual. Operator options include fast display on/off, same/opposite range, audio squelch, a stopwatch mode and a rear-traffic alert.
- **Kustom Signals** (Raptor RP-1, Golden Eagle II): manuals exist on manual-hosting sites; I did not read them. Search digest says they have same-direction and fastest-vehicle modes and a remote lock/release button [V\*].

### 2.7 Emergency lighting and siren control

**ELS (Emergency Lighting System)** — the single-player original is closed; I verified its model through the open ELS-FiveM port and a sample vehicle config written for it [V] (S43–S45).

- **Light stages 0–3** changed with one "stage up" key (Q) and a modifier for "stage down". Three light groups: **secondary** (rear/amber, has patterns for stages 1, 2 and 3), **primary** (lightbar, patterns for stages 2 and 3), **warning** (extra front/side, stage 3 only). The sample config sets "default siren lights activate at stage 3", and "cruise lights: disable at stage 3".
- Separate toggles: **takedowns** (forward white), **scene lights** (sides), **cruise lights** (steady low-level), arrow board / traffic advisor type, steady-burn option.
- Pattern cycling keys for primary (9), secondary (8) and traffic advisor (7), with a modifier to cycle backwards.
- Sounds per vehicle: main horn (flag "interrupts siren"), two manual tones, **four siren tones**, an auxiliary (dual) siren and a panic tone. Keys 1/2/3 select siren tones; an on-screen panel can be toggled; button-click sounds are an option.
- Controller mapping exists (B stage up, A+B stage down, D-pad for tones, left stick click for horn).

**DLS (Dynamic Lighting System)** (TheMaybeast, v2.0.0.2, LGPL) [V] (S46) [V\*] (S47): light and siren control for non-ELS vehicles, per-vehicle XML. Version 2 dropped hard-coded stages in favour of author-defined modes and control groups with triggers. Default keys in the template: cycle stages J (Shift+J back), toggle stages K, jump to stage 3 O, cycle traffic advisor I, horn Y, toggle siren G, cycle siren R, hold-for-manual T, direct tones 1/2/3, interior light, indicators, hazards, **lock all** (Scroll Lock) and **kill all** (Pause). Up to four tones per vehicle. Features named on the page: SCAN, Blackout, Steady Burn.

**Siren Mastery** (Albo1125, open source) [V] (S48): toggle lights Q; toggle siren sound G; **blip** (a short burst) K; secondary siren T; direct tone select on the number row 1–0; a modifier for dual siren; toggle horn U and tap horn I; manual O; next/previous tone J / Shift+J; a small on-screen button panel showing Siren Active, Mute, Reset, Blip, Dual, Manual, Horn.

**Luxart Vehicle Control v3 / Fleet** (FiveM, GPL) [V] (S49–S52)

- Scope: siren and stock emergency-light control with an on-screen siren-controller HUD; it does not drive custom light patterns.
- Control handling read from the client script: one control toggles emergency lights; one toggles the main siren (only meaningful while lights are on: "if lights are off turn off siren"); one cycles tones on tap and acts as the manual tone on hold; the horn control is the air horn; one toggles an auxiliary ("powercall") siren; the number row selects tones directly; hold Backspace 750 ms for hazards; two keys for indicators; a lock hotkey. In the default GTA layout those controls are Q, Left Alt, R, E and Up Arrow [M for the key names; the control indices are verified].
- Default tone table: Airhorn, Wail, Yelp, Priority, plus custom wail/quick variants, Powercall and fire tones; a default police vehicle is assigned Airhorn + Wail + Yelp + Priority.
- Behaviours with on/off settings: **park kill** (siren stops when you leave the vehicle), **airhorn interrupt** (the air horn interrupts the main siren), **reset to standby** (siren toggle restarts at the first tone rather than the last one used), per-tone "cycle / button / both" availability, **lockout** with an audible reminder after 5 locked presses and then every 10, an **activity reminder** tone when lights are on and the siren is off, HUD backlight "auto" tied to headlights.
- Click sound schemes are named after real controller families and have separate volumes for on, off, upgrade, downgrade, hazards and lock.
- Plugins: take-downs (a forward spotlight, optionally tied to high beams), traffic advisor (left / right / centre patterns), extra controls, trailer support. Fleet adds a low-frequency "rumbler" on Shift+E that runs for 5 s.

**Siren tone conventions**: wail, yelp, pierce/priority/phaser, hi-lo, manual, air horn and "scan" are the named electronic tones [V\*] (S53). Typical usage (long wail on open road, yelp approaching junctions, phaser/priority for the last few metres, air horn as an attention-getter) is from memory [M].

**Lighting vocabulary**: lightbar, takedown lights (forward white, to light the stopped vehicle), alley lights (side-facing), directional traffic-advisory arrows, steady-burn lamps [V\*] (S54).

### 2.8 Real-world US radio flavour (structure only)

- **Ten-codes** are APCO brevity codes developed 1937–1940 and expanded 1974; the "ten-" prefix gave early transmitters time to reach power; in 2006 the US federal government recommended plain language instead because meanings were not standard between agencies [V] (S55).
- **Code types** in one message can include ten-codes, signals, incident codes, response codes and status codes; they vary by agency; some agencies use "plain talk" [V\*] (S56).
- **Response codes**: Code 1 = no lights or siren, Code 2 = lights only (rules vary), Code 3 = lights and siren; units "upgrade" or "downgrade" a response [V\*] (S57). A general examples table lists 2 = no lights or sirens, 3 = lights and sirens, 4 = disregard [V\*] (S56). So Code 2 itself differs between sources, which is a reason to define our own meanings in-game.
- **"Code 4" = no further assistance needed** is the usage in LSPDFR's own scanner tokens ("we are code four, no further units required") [V] (S16). The usual status ten-codes (10-4 acknowledged, 10-8 in service, 10-7 out of service, 10-97 on scene, 10-20 location) are partly confirmed (10-4, 10-7, 10-20 appear in S55) and otherwise from memory [M].
- **Spelling alphabet** used by many US police agencies: Adam, Boy, Charles, David, Edward, Frank, George, Henry, Ida, John, King, Lincoln, Mary, Nora, Ocean, Paul, Queen, Robert, Sam, Tom, Union, Victor, William, X-ray, Young, Zebra. Plates are read character by character, e.g. "eight queen x-ray george five one eight" [V\*] (S58).
- **Unit call sign structure**: "1-Adam-12" = division number + unit-type letter spoken as a word + beat/car number [V\*] (S59). LSPDFR callout packs use the same Division-UnitType-Beat form [V] (S17).
- **Dispatch cadence** (addressee first, then the nature of the call, then location, then response code; the unit answers with its call sign and an acknowledgement), **alert tones before priority calls**, and **end-of-transmission chirps** are from memory [M]. The structural parts match the scanner token order verified in 2.1.

### 2.9 How arcade games abstract "catching" a car

| Game | Abstraction | Evidence |
|---|---|---|
| **Chase H.Q.** (1988) | Two phases under a countdown. Phase 1: catch up to a target that keeps pulling away (a wrong turn at a fork costs time). Reaching it *extends the timer*. Phase 2: wear down the target until it stops, then an automatic arrest. Bonus for time left. | [V] (S60) |
| **NFS Most Wanted** (2005) | A **heat** level that rises with offences and time evading; higher heat adds roadblocks, spike strips, helicopters and stronger vehicles; reinforcements arrive if only one unit is chasing; losing all pursuers starts a **cooldown** during which you must stay hidden, shortened by reaching marked hiding spots; "busted" = overwhelmed and trapped. | [V\*] (S61) |
| **NFS Hot Pursuit** (2010) | Symmetric, limited-use equipment. Police: roadblock call-in, a lock-on EMP, spike strips, helicopter. Racers: EMP, spike strips, turbo, jammer (disables police gear briefly). The EMP lock can be broken by forcing the locker to overtake or by jamming. | [V\*] (search digest, S62) |
| **NFS Rivals** (2013) | Six "pursuit tech" items per side, **two equipped at a time**. Shared: electrostatic field, EMP. Police: shock ram, roadblock, helicopter, spike strip. Racers: jammer, shockwave, stun mine, turbo. Three police car specifications (patrol, undercover, enforcer). A guide describes two ways to finish: empty the racer's energy bar, or **fill a "busting bar" while the racer is almost stopped** (a few km/h of movement is allowed). Bust rewards are shared between cooperating police players. Racers lose unbanked points when busted. | [V\*] (S63 and search digest) |
| **NFS Heat** (2019) | Busted if you **stop close to a police unit for a certain time**, are completely immobilised, or your **strength bar** is empty. Heat level multiplies the night's reputation only if you reach a safehouse; busted = no multiplier plus a fine. | [V\*] (S64) |
| **Burnout 3: Takedown** | Risky driving (drifts, near misses, oncoming lane) earns boost; a takedown refills the boost meter and extends it up to 4×; crashing removes a segment; a slow-motion "aftertouch" keeps a crash interactive. Reviewers credited the system for making aggression and even crashing feel rewarding. | [V\*] (S65) |
| **The Crew: Calling All Units** (2016) | Players could be police "tasked with arresting street racers and smugglers". Per previews: racers win by delivering a package, police win by a bust; both sides have gadgets; a racer flashbang "temporarily blinded all police, immediately resetting the **arrest timer**", so arrests run on a proximity timer. | [V\*] (S66 and search digest) |

Mechanics that recur and feel good [I]:

1. **Two phases**: close the gap, then finish. The timer relief on arrival (Chase H.Q.) is a strong emotional beat.
2. **A fill bar that needs sustained position**, not one hit (Rivals busting bar, Heat stop-near-police timer, Crew arrest timer). It reads clearly on a phone and tolerates latency.
3. **A second bar on the suspect** (strength/energy) that gadgets and pressure drain, so there is always visible progress.
4. **A small, limited-use loadout** (two slots) with clear counters, rather than a big menu.
5. **Escalation by level with named assets**, and a cooldown/search branch so losing visual is a state, not a failure.
6. **Risk/reward banking** (Heat's multiplier) and **shared rewards for co-op busts** (Rivals).
7. **Rewarding clean, skilful driving with boost** (Burnout's boost economy, minus the takedown trigger).

---

## 3. Translation table (prioritised)

Priority: **MUST** = needed for the core loop to feel like patrol; **NICE** = adds depth after the core works; **SKIP** = do not build.

| # | Feature (source) | Why it is fun or immersive | Roblox-friendly simplified design | Priority |
|---|---|---|---|---|
| 1 | Three-window radar: target / fast-or-lock / patrol (Stalker, Wraith, Prowler) | Instantly reads as "police equipment"; turns ambient traffic into a game of spotting | Compact HUD strip with three numbers, chevrons and a LOCK badge; server computes; see 4.1 | MUST |
| 2 | Auto-lock over a threshold ("fast lock") | Removes reaction-time burden; produces a clear "got one" moment with a beep and voice | On by default at zone limit + margin; threshold adjustable in 5-mph steps | MUST |
| 3 | Lock call-out "front, closing" | Tells you where to look without reading | Two short original voice clips + a world marker over the locked car | MUST |
| 4 | Antenna select and same/opposite modes | Skill expression: parking facing traffic vs rolling patrol | One button cycles FRONT → REAR → BOTH; same/opposite merged into "all lanes" for casual, split in pro mode | NICE (pro mode) |
| 5 | Doppler tone | Lets experts judge speed by ear | Optional pitch-mapped tone, off by default; a single "acquired" blip is always on | NICE |
| 6 | Plate reader with BOLO auto-hit | Passive discovery: a hit can happen any time you drive | Auto-read the car ahead; BOLO list comes from dispatch; a hit plays an alert and marks the car | MUST (drives the BOLO incident) |
| 7 | Operator menu, power-on self-test, key lock, UI scaling | Authenticity | Settings page: units, volumes, HUD scale/position; a 1 s power-on animation; no key lock | NICE (settings only) |
| 8 | Scanner clip concatenation | Dispatch that names *your* unit, *this* street | Segment grammar with text always and optional voice; see 4.2 | MUST (text), NICE (voice) |
| 9 | Callout offer with accept window and "another unit took it" | Agency: you choose your work; the world continues without you | Call card with 12 s ring, Accept / Decline; declined calls go to another player or an AI unit and stay on the shared board | MUST |
| 10 | Ambient violations promoted from nearby traffic (Traffic Policer) | Patrol feels alive between calls; rewards attention | Server promotes existing NPC cars to violators with weighted odds and a global cooldown; see 4.7 | MUST |
| 11 | Beginner offender marker | Onboarding | Marker and hint for new players; fades out with rank or a setting | MUST |
| 12 | Traffic stop: mark → lights → comply or flee | The fork between a calm stop and a pursuit is the heart of patrol | "Initiate stop" behind a locked car; compliance roll by incident type; comply = 10–20 s stop interaction, flee = pursuit | MUST |
| 13 | Pursuit blip language: solid / flashing / last-known ✕ / search cones | You understand the pursuit state at a glance | Same three blip states with original icons; search ring instead of cones | MUST |
| 14 | Pursuit levels with timed asset unlocks (Automatic Roadblocks, NFS heat) | Escalation gives long chases a shape | Five levels, see 4.5 | MUST |
| 15 | Backup menu with response codes and unit types | Calling for help and seeing it arrive | Quick actions: Request unit, Air support, Roadblock, Spike strip; each with cooldown and level gate | MUST (2 assets at launch), NICE (rest) |
| 16 | Backup posture with Auto default; staggered AI following | AI helps without getting in the way | Auto posture; AI units hold staggered gaps behind the player | NICE |
| 17 | Panic button | Drama, co-op magnet | One long-press action that pings all nearby players and sends 2 AI units; long cooldown | NICE |
| 18 | Context-sensitive radio with 3 buttons per page (SmartRadio) | Small, legible, works on a controller | Quick-action strip of 3–5 context actions; see 4.3 | MUST |
| 19 | Status vocabulary (available / en route / on scene / in pursuit / code 4) | Role-play flavour for free | Status chip that changes automatically; one "set unavailable" toggle | MUST |
| 20 | Plate check as a radio exchange with spelled plate | Feels like real procedure | Auto-run on lock; result card; optional phonetic read-out of the plate | NICE |
| 21 | MDT with active-calls board and call log (Computer+, Callout Interface) | Situational awareness, multiplayer coordination | One panel: Calls (shared), Vehicle (auto-filled), Log; no typing | NICE (Calls board is close to MUST for multiplayer) |
| 22 | Light stages 0–3 on one key (ELS) | The single most satisfying "I am police" input | Four stages on one button; see 4.4 | MUST |
| 23 | Siren tone cycle, manual, air horn interrupting siren (LVC, Siren Mastery) | Expression; clearing traffic | Tone button cycles 3 tones; hold horn = air horn that ducks the siren | MUST |
| 24 | Takedown light, rear advisor, cruise lights | Night stops look great; photo moments | Two extra toggles in a lights sub-row | NICE |
| 25 | Park kill, reset to standby, activity reminder, click sounds | Small polish that makes equipment feel physical | Siren stops on exit; clicks on every stage change; gentle reminder chirp if lights are left on | NICE |
| 26 | Lockout key, per-vehicle XML configs, pattern editors | Admin/authoring features | Data-driven light rigs per vehicle internally; no player-facing editor | SKIP (player-facing) |
| 27 | Fixed-point and average-speed checks (Traffic Policer) | A different, stationary play style | "Speed trap" side activity: park at a marked spot, score violators | NICE (later mode) |
| 28 | Tickets, points, court outcomes (LSPDFR+) | Long-term consequence | Citation choice gives XP/cash; no court simulation | NICE (citation), SKIP (court) |
| 29 | On-foot stops, searches, tests, arrests (Stop The Ped) | Deep role-play | Arrest is a short cut-scene | SKIP |
| 30 | Voice recognition (Grammar Police) | Hands-free immersion | Not feasible | SKIP |
| 31 | Dispatcher-authorised forced stops and contact tactics (SmartRadio, LSPDFR+, NFS shock ram) | Risk and spectacle | Replaced by the non-contact arrest model in 4.6; keep only "dispatch authorises a gadget" as flavour | SKIP (the manoeuvres) |
| 32 | Limited two-slot gadget loadout (NFS Rivals/Hot Pursuit) | Build choice and counterplay | Two gadget slots from a fictional set; see 4.6 | MUST (one gadget at launch), NICE (rest) |
| 33 | Clean-driving boost economy (Burnout) | Makes ordinary driving skilful | "Focus" boost earned by clean pursuit driving | NICE |
| 34 | Shared bust rewards, banking multiplier (Rivals, Heat) | Co-op incentive, tension | Assist credit for all contributing units; shift multiplier banked at a station | NICE |

---

## 4. Concrete proposals

All names, phrases and numbers below are original and are starting values to tune in playtests. Roblox engine specifics are marked [M] where I am relying on memory; another research track should confirm them.

### 4.1 Radar

**HUD layout (casual default: one row)**

```
┌──────────────────────────────────────────────────────────┐
│ FRONT ●   TARGET        FAST / LOCK        PATROL        │
│           ▲ 0 7 2       ▼ 1 0 4  LOCK       0 6 5        │
│  LIMIT 65                +39 over          BOLO: 7KM241  │
└──────────────────────────────────────────────────────────┘
```

- Three numeric windows, left to right: **TARGET** (nearest vehicle in the beam), **FAST / LOCK** (fastest other vehicle in the beam, or the locked speed), **PATROL** (own speed). This follows the real three-window order [V] (S42). Use our own colours and a fictional brand name; do not imitate a real unit's face.
- A chevron beside TARGET and FAST: ▼ closing, ▲ moving away.
- Antenna chip: FRONT / REAR / BOTH. In BOTH, the row shows whichever antenna currently has the higher-priority target and the chip shows which one.
- LOCK badge, and under it the arcade helper real radars do not have: **"+N over"** relative to the current zone limit, colour-stepped at +10 / +20 / +40.
- Zone limit chip and, when a BOLO is active, the BOLO plate.
- Ghost digits behind live digits give the instrument look [I].
- **Day/night brightness**: the readout dims automatically at night or when headlights are on, with a manual override in settings. Real units offer automatic or manual display brightness [V] (S35) and the Luxart siren HUD ties its backlight to the headlights [V] (S51); Wraith has no such option.
- **Transmit/hold** (per-antenna XMIT/HOLD on real units and Wraith [V]) collapses into a single radar on/off for casual play. Keep a separate HOLD state only in the pro layout, where it becomes meaningful if player-driven suspects ever get a detector gadget [I].
- **Pro layout** (setting, or unlocked at a rank): two rows, front and rear, each with target + fast, one patrol window — the two-row arrangement [V] (S1, S35).

**Target rules (server)**

- "Target" = nearest eligible vehicle in the beam. Real units and Wraith use "strongest = largest vehicle" [V] (S1, S42), which is confusing in an arcade game, so we deliberately differ.
- "Fast" = fastest eligible vehicle in the beam that is not the target and is faster than it.
- Eligible = moving, within range, roughly parallel to the patrol car (ignore cross traffic, heading difference between 45° and 135° [V] (S1)), and not hidden behind a building.
- Beam = a corridor three lanes wide ahead (and behind for REAR) plus the oncoming lanes. Start with 600 studs ahead and 400 behind and tune; Wraith's 350 m default range × 0.6 sensitivity is about 210 m [V] (S1). A range setting with 3 steps is enough.
- Scan 4 times per second; refresh the candidate list once per second. (Wraith: 2–5 scans/s, candidates every 3 s [V] (S1).) Only run for players who have the radar on and are in a patrol vehicle.
- All speeds come from the server's NPC traffic state. The client only draws. A lock is a server event that names the vehicle.

**Lock**

- **Manual lock**: locks FAST if FAST is showing, otherwise TARGET (same priority rule as Wraith [V]). Pressing again releases.
- **Auto-lock**: default ON. Threshold = zone limit + margin (default +15), adjustable in steps of 5. While something is locked, auto-lock does not replace it.
- On lock: one beep, then two voice clips "Front / Rear" + "closing / away", a marker over the car, the car's plate and colour/class on the HUD, and the prompt **Initiate stop**. A lock persists for a few seconds after the car leaves the beam so the player can turn around.
- The lock is also the evidence record: speed, limit, time and place are stored for the citation/XP calculation [I].

**Controls**

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Lock / release | F | D-pad Right | Tap the radar readout |
| Antenna: front → rear → both | G | D-pad Left | Tap the antenna chip |
| Auto-lock threshold | [ and ] | Hold D-pad Right, then left stick left/right | Long-press readout → slider |
| Radar on/off | Hold G | Hold D-pad Left | Long-press antenna chip |
| Initiate stop on locked car | E (context prompt) | X / Square (context prompt) | Prompt button |

These are suggestions to reconcile with the global control map. The principle is: two taps (lock, antenna) cover everything a casual player needs, and nothing requires a mouse-driven remote like Wraith's [I].

**Audio**: acquire blip, lock beep, lock voice (4 words), BOLO hit tone, optional Doppler tone whose pitch follows the TARGET speed (off by default), a soft power-on chirp. All original recordings.

**Plate reader**: always reads the vehicle directly ahead within about 150 studs (Wraith: 5–50 m [V] (S1)) when its rear faces you. Shows the plate on the HUD. If it matches an active BOLO: hit tone, automatic lock, "BOLO HIT" banner, and the dispatch line from 4.2 #9.

### 4.2 Dispatch clip-concatenation grammar

**Principles**

- Every dispatch message is a list of **segments**. The subtitle text and the optional voice line are both rendered from the same list, so they can never disagree.
- One dispatch voice channel. Unlike LSPDFR, which drops a line if one is playing [V] (S10), use a short **priority queue**: emergency > pursuit updates > new calls > routine; a queued routine line older than about 6 s is dropped; pursuit updates replace older pursuit updates.
- Each segment type has 2–3 recorded variants picked at random (LSPDFR's `WE_HAVE` → `_01`/`_02` behaviour [V] (S10)).
- Numbers: do not record arbitrary numbers. Use digits 0–9 for call signs and plates, and three or four fixed **speed bands**.
- Voice implementation [M]: Roblox `Sound` instances support playing a sub-range of an asset (playback regions), so one uploaded "voice bank" per dispatcher with a region table may be cheaper to moderate and preload than a hundred small assets. Needs confirmation by the engine research track.

**Grammar**

```
CALL    := [TONE] ADDRESSEE "," OPENER INCIDENT ["," VEHICLE] "," LOCATION "." RESPONSE ["." CAUTION]
UPDATE  := ADDRESSEE_SHORT "," UPDATE_KIND [DIRECTION] [LOCATION] [SPEED_BAND]
CLEAR   := [TONE_SOFT] ADDRESSEE "," CLEAR_PHRASE
ACK     := ACK_PHRASE [END_CHIRP]

ADDRESSEE := "All units" | CALLSIGN | "Any unit near" DISTRICT
CALLSIGN  := SECTOR_DIGIT UNIT_WORD BEAT_DIGITS        (e.g. 4-Henry-21)
VEHICLE   := COLOR CLASS
LOCATION  := [DIRECTION] ("on" | "near" | "at") (STREET | DISTRICT | LANDMARK)
```

**Segment inventory** (clip counts are per dispatcher voice)

| Segment | Contents | Clips |
|---|---|---|
| TONE | routine chirp, priority two-tone, emergency triple, soft clear tone | 4 (not voice) |
| ADDRESSEE fixed | "All units", "Any unit near" | 2 × 2 variants |
| CALLSIGN parts | digits 0–9; unit words (start with 6: e.g. Adam, Henry, King, Mary, Robert, Victor) | 16 |
| OPENER | "report of", "caller reports", "patrol reports", "traffic camera flags", "plate reader hit", "radar hit" | 6 × 2 |
| INCIDENT | one per incident type (12 at launch) | 12 × 2 |
| COLOR | black, white, silver, grey, red, blue, green, yellow, orange, brown | 10 |
| CLASS | sedan, coupe, sports car, SUV, pickup, van, truck, motorcycle | 8 |
| DIRECTION | northbound, southbound, eastbound, westbound | 4 |
| CONNECTOR | on, near, at, heading | 4 |
| STREET / DISTRICT / LANDMARK | from the map's naming list | 25–40 |
| SPEED_BAND | "over eighty", "over one hundred", "over one twenty", "over one fifty" | 4 |
| RESPONSE | "Respond code two", "Respond code three", "Move to intercept", "Observe and report", "Confirm and initiate stop" | 5 |
| CAUTION | "Use caution", "Heavy traffic in the area" | 2 |
| UPDATE_KIND | "suspect now", "speeds", "visual lost, last seen", "air unit has visual", "roadblock set", "suspect is slowing", "suspect is off-road" | 7 |
| CLEAR / ACK | "Code four, no further units needed", "Suspect in custody", "Suspect lost", "Resume patrol", "Copy", "Stand by" | 6 |

That is roughly 130–150 voice clips per dispatcher. Plate read-outs add 26 letter words if we want spoken plates.

**In-game meanings (define once, show in the tutorial)**: Code 2 = respond promptly, lights optional, no siren. Code 3 = lights and siren. Code 4 = incident over, no more units needed. Real agencies differ on these [V\*] (S56, S57), so we state our own.

**Twelve launch incidents with example renderings** (all original wording; street and district names are placeholders to be replaced by the map's names)

| # | Incident | Default tone / response | Example rendering |
|---|---|---|---|
| 1 | Speeding (radar or camera) | routine / intercept | "Four-Henry-Twenty-One, radar hit: speeding vehicle, blue coupe, northbound on Route Nine, over one hundred. Move to intercept." |
| 2 | Reckless driving | routine / code 2 | "Any unit near Eastgate, caller reports a reckless driver, white pickup, weaving through traffic on Marlow Avenue. Respond code two." |
| 3 | Stolen vehicle | priority / observe | "All units, stolen vehicle alert: black SUV, last seen eastbound on Canal Street. Observe and report." |
| 4 | Hit and run | priority / code 3 | "Four-Henry-Twenty-One, report of a hit and run at Granite and Fifth. Suspect vehicle is a red sedan with front damage, southbound. Respond code three." |
| 5 | Street racing | priority / code 3 | "All units, street race in progress, several vehicles, westbound on the Ridgeline Expressway. Respond code three." |
| 6 | Evading / failure to stop | priority / code 3 | "All units, patrol reports a vehicle refusing to stop, grey sports car, now eastbound on the Bayline Freeway. Units to assist, code three." |
| 7 | Wrong-way driver | emergency / code 3 + caution | "All units, wrong-way driver on the Ridgeline Expressway, southbound in the northbound lanes near Exit Twelve. Respond code three. Use caution." |
| 8 | Possible impaired driver | routine / code 2 | "Four-Henry-Twenty-One, caller reports a possible impaired driver, green van, drifting between lanes on Orchard Road. Respond code two." |
| 9 | BOLO plate match | priority / confirm | "Four-Henry-Twenty-One, plate reader hit: lookout vehicle, plate Seven-King-Mary-Two-Four-One, silver sedan, directly ahead. Confirm and initiate stop." |
| 10 | Robbery getaway vehicle | emergency / code 3 + caution | "All units, getaway vehicle from a robbery at Harbor Plaza: dark van, last seen northbound on Dockside Drive. Respond code three. Use caution." |
| 11 | Disabled vehicle / road hazard (a calm call for pacing) | routine / code 2 | "Four-Henry-Twenty-One, disabled vehicle blocking the right lane, Bayline Freeway eastbound near the tunnel. Respond code two for traffic control." |
| 12 | High-speed courier run (a fast, long pursuit) | priority / intercept | "All units, suspected courier run, orange sports car, southbound on Coast Road, over one twenty. Move to intercept." |

Follow-up lines:

- Pursuit update: "Four-Henry-Twenty-One, suspect now westbound on Marlow Avenue, over one hundred."
- Visual lost: "All units, visual lost. Last seen near Eastgate. Search the area."
- Asset: "Air unit has visual, northbound on Route Nine." / "Roadblock set at Canal and Ninth."
- Declined or timed-out call: "Copy, another unit is taking it."
- Close: "All units, code four. Suspect in custody. Resume patrol." or "Code four. Suspect lost. Resume patrol."
- Player-side status lines are text only: "4-Henry-21 en route", "4-Henry-21 on scene", "4-Henry-21 in pursuit, requesting units".

Later incident ideas: toll or weigh-station evasion, convoy escort, illegal street takeover, overloaded truck, suspended-registration hit.

### 4.3 Radio UI states

One small status chip is always visible: `4-Henry-21 · AVAILABLE`. The quick-action strip shows 3 actions on phones and up to 5 on wider screens, navigated by tap, D-pad or number keys. Three-per-page with context filtering is the SmartRadio pattern [V] (S5, S7).

| State | Entered when | Status chip | Quick actions (in order) | Dispatch behaviour |
|---|---|---|---|---|
| **Off duty** | In station or garage | OFF DUTY | Go on duty | Silent |
| **Available** | On patrol, nothing active | AVAILABLE | Request call · Set unavailable · Calls board | Offers calls; ambient violations enabled |
| **Call offered** | Dispatch sends a call | (card) | Accept · Decline | 12 s ring; timeout = decline; "another unit is taking it" |
| **En route** | Call accepted | EN ROUTE | Cancel call · Request unit · Calls board | Route line; one reminder if far away |
| **On scene** | Within call radius, or stop in progress | ON SCENE | Run plate (auto) · Request unit · Clear call | Quiet |
| **Stop in progress** | Target complied | TRAFFIC STOP | Warning · Citation · Clear | Quiet; small chance of a "driver flees" branch |
| **In pursuit** | Target flees | PURSUIT L1–L5 | Request unit · Air support · Roadblock · Gadget 1 · Gadget 2 (greyed with cooldown rings until unlocked) | Updates every 10–15 s or on a street change |
| **Visual lost / search** | No unit has visual | SEARCHING | Request air support · Call it off | "Visual lost, last seen…" |
| **Code 4** | Arrest, escape, or call cleared | CODE 4 → AVAILABLE | (summary card) | Closing line; short quiet period before the next offer |
| **Unavailable** | Player toggles busy | BUSY | Set available | No offers; calls still appear on the board |

Sounds: a tick when moving the highlight and a click on select [V] (S7 uses exactly these two), a push-to-talk click before the player's own status text, an end chirp after dispatch lines, three tones of rising urgency.

The call card shows: incident icon and name, distance, vehicle description, response code, reward estimate, a 12 s ring, Accept / Decline. In multiplayer the first to accept becomes primary and others can "attach" as assisting units from the Calls board [I].

### 4.4 Emergency light stage model

| Stage | Name | Lights | Siren | Typical use | NPC traffic reaction |
|---|---|---|---|---|---|
| 0 | Off | none | off | patrol | none |
| 1 | Caution | rear amber advisor + slow rear flashers | off | parked at a stop or hazard, speed-trap side activity | passing traffic slows and moves over |
| 2 | Code 2 | full lightbar, calmer pattern | off (air horn available) | signalling a stop, moving through light traffic | cars ahead yield gradually; a marked target is told to pull over |
| 3 | Code 3 | full lightbar + front/side warning lights, fast pattern | on | pursuit, urgent response | cars ahead pull aside early; junctions clear |

Basis: ELS's secondary-only / primary+secondary / everything-plus-siren staging and "cruise lights off at stage 3" [V] (S44, S45); LSPDFR's lights / lights-and-siren / off toggle [V\*] (S26).

Controls:

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Tap: toggle between Off and Code 3. Hold: step 0→1→2→3 | Q | D-pad Up | Lights button (tap / hold) |
| Siren tone cycle: Wail → Yelp → Priority (only in stage 3) | R | D-pad Down | Tone button |
| Air horn while held; ducks the siren | H or horn key | Left stick click | Horn button |
| Takedown light | T | (lights sub-row) | (lights sub-row) |
| Rear advisor pattern: left / right / split | Y | (lights sub-row) | (lights sub-row) |

Behaviours worth copying as ideas: siren stops when you leave the car; siren toggle restarts at the first tone; a physical click on every stage change; a soft reminder chirp if lights are left on for a long time out of any incident [V] (S49, S51). Automatic stage changes for casual players: entering PURSUIT sets stage 3; a complied stop drops to stage 1; Code 4 returns to 0 after a few seconds. Advanced players can turn the automation off.

Auto-switching to Yelp when approaching a junction in stage 3 is an optional flourish [I].

### 4.5 Pursuit status ladder

```
PATROL
  └─ OBSERVED        radar lock, plate hit, or accepted call target in sight
       └─ STOP INITIATED   player within range behind target, stage ≥ 2
            ├─ COMPLIED → TRAFFIC STOP → CODE 4
            └─ FLEEING  → PURSUIT L1
                             L1 → L2 → L3 → L4 → L5   (escalation)
                             ├─ ARREST PROGRESS full + standstill → ARRESTED → CODE 4
                             └─ VISUAL LOST → SEARCH → (visual regained → PURSUIT) | ESCAPED → CODE 4
```

**Pursuit levels** (timed escalation, pattern from Automatic Roadblocks [V] (S29) and heat systems [V\*] (S61, S64))

| Level | Typical trigger | Unlocks for police | Suspect behaviour | Dispatch line |
|---|---|---|---|---|
| L1 | Pursuit starts | Solo; gadget slot 1 | Flees along main roads | "…in pursuit" |
| L2 | 30 s, or speeds above band 2 | Request one AI unit (staggered follower) | Uses lane changes and exits | "Second unit attaching" |
| L3 | 90 s | Air support (keeps visual, shrinks search time) | Tries side streets | "Air unit en route" |
| L4 | 150 s, or after one failed containment | Roadblock ahead (closes one route; suspect diverts or slows) | More aggressive routing | "Roadblock set at…" |
| L5 | 240 s | Tyre-deflation strip request; gadget slot 2 at full charge rate | Maximum speed, takes highways | "All available units" |

Rules: at least 60–90 s between automatic level-ups; first roadblock no earlier than 90 s; at least 60 s between roadblocks (all three are the plugin's defaults [V] (S29)). Reward scales with level and with clean driving, so a long pursuit is worth more but riskier.

**Visual language** (from LSPDFR [V\*] (S21, S22)): pursuit start = banner + pulsing minimap border; suspect marker solid while any unit or the air unit has visual; marker flashes for a short grace period when visual is lost; then a last-known ✕ and an expanding search ring; escape after a search timer (LSPDFR's default is 90 s; for arcade pacing start at 30–45 s); an escaped suspect may reappear later as a higher-value BOLO (LSPDFR has an "escaped suspect encounter" setting [V\*] (S14)).

**Traffic thinning**: LSPDFR halves ambient traffic density during chases [V\*] (S14). Do the same around active pursuits for performance and fairness.

### 4.6 Takedown abstraction: "Arrest Progress"

Design goals: no contact required or rewarded, readable on a phone, tolerant of latency, good for 1–4 police players, and clearly fictional.

**Two bars on the pursuit HUD**

1. **Suspect Resolve** (on the suspect's marker). Starts full. Drains from:
   - *Pressure*: any police unit holding the "pressure zone" (close behind or alongside within a set range and within a speed margin). More units in zone = faster drain (shared credit).
   - *Assets*: air unit overhead, a roadblock diversion, the tyre-deflation strip (each takes a fixed chunk and lowers top speed for a while).
   - *Gadgets*: see below.
   - Regenerates slowly whenever nobody has visual.
   - As Resolve falls the suspect's top speed and risk-taking fall in steps, so progress is felt in the driving, not only on the bar (the "second bar" idea from NFS strength/energy bars and Chase H.Q. [V], [V\*]).
2. **Arrest Progress** (centre screen). Only available once Resolve is under about 35%. Fills while the suspect's speed is under a low threshold and at least one police unit is inside the box-in radius; fills faster with more units around (a "box-in gauge" without modelling any manoeuvre). Pauses when the suspect speeds up; decays slowly out of range. Full bar → 2–3 s **standstill confirm** → arrest cut-scene (short slow-motion, light sweep, CODE 4 stamp). This is the busting-bar / arrest-timer / stop-near-police family [V\*] (S63, S64, S66), with a standstill confirmation like the one SmartRadio uses [V] (S8).

**Contact policy**: collisions never drain Resolve or fill Arrest Progress. Hitting the suspect or civilians damages the player's own car, cancels the Clean Pursuit bonus and reduces the payout. This removes any incentive to treat the car as the tool.

**Gadgets** (two slots, limited charges, cooldown rings on the radio strip; the limited-loadout model of NFS Rivals and Hot Pursuit [V\*])

| Fictional gadget | Effect | Counterplay / limit |
|---|---|---|
| **Pulse Disabler** (lock-on, needs 2–3 s of line of sight within range) | Cuts the suspect's engine power for a few seconds and takes a Resolve chunk | Lock breaks if line of sight is lost |
| **Tracker Dart** (fired when close behind) | Suspect cannot be "visual lost" for 60 s; search phase is skipped | One per pursuit |
| **Signal Net** (area, requested from dispatch at L3+) | Slows every fleeing vehicle in a zone; good for street-race calls | Long cooldown, shared by the team |
| **Tyre-deflation strip** (dispatch asset at L5) | Placed ahead by dispatch, not by the player; big speed cut | Suspect may divert if an alternative route exists |
| **Drone Spotter** (L2+) | Private air visual for 20 s | Short duration |

**Clean-driving boost ("Focus")**: fills from time spent in the pressure zone without collisions, clean overtakes of civilian traffic and drafting; spent as a short speed boost. Modelled on Burnout's "skilful driving earns boost" loop [V\*] (S65), with the reward tied to control rather than to wrecking anything.

**Two-phase pacing** (Chase H.Q. [V] (S60)): the intercept phase has a soft countdown ("suspect is getting away"); making first contact with the pressure zone grants a time extension and a "Contact!" sting. That moment is the hook for clips and screenshots.

**Co-op**: Resolve drain and Arrest Progress are shared; credit is split by contribution with a floor so that a late-arriving assist still gets paid (shared bust rewards in Rivals [V\*]).

### 4.7 Scheduling numbers (ambient events and calls)

Starting values, per player unless stated:

| Parameter | Start value | Reference |
|---|---|---|
| Ambient violator check | Every 1 s on the server, over NPC cars within about 400 studs that have not been rolled yet | Traffic Policer: every 100 ms over the 15 nearest [V] |
| Per-car chance (1 in N) | speeder 40, reckless 120, equipment/minor 150, stolen plate 250, racer pair 300 | Traffic Policer defaults 60–280 [V] |
| Minimum gap between ambient violations | 45 s after the previous one ends | Traffic Policer 40 s [V] |
| Suppress ambient generation when | call active, stop in progress, pursuit active, or player BUSY | Traffic Policer gating [V] |
| Violator ends silently when | more than about 1000 studs from every police player | Traffic Policer 300 m [V] |
| Dispatch call offer interval | 90–180 s while AVAILABLE; "Request call" forces one after a 20 s cooldown | LSPDFR multiplier + Request call [V\*] |
| Accept window | 12 s | not documented for LSPDFR [M] |
| Call spawn distance | 800–2500 studs, outside line of sight | LSPDFR examples 250–300 m [V] |
| Declined call | Offered to the next nearest available player, then to an AI unit; stays on the Calls board with its outcome | "other unit taking call", Computer+ AI assignment [V] |
| Concurrent world events per server | 1 per 4 players, minimum 1 | LSPDFR max 1 [V\*] |
| New-player aid | Offender marker and hint for the first sessions | Traffic Policer option [V] |

### 4.8 MDT-lite (one panel, three tabs, no typing)

- **Calls**: all active calls on the server with type, district, primary unit (player or AI), status and age; tap to attach as an assisting unit.
- **Vehicle**: auto-filled from the current lock, plate read or stop: plate, colour/class, flags (speed recorded, BOLO, stolen, prior escapes), with coloured flag chips.
- **Log**: timestamped lines for the current incident (lock, stop initiated, pursuit levels, assets, outcome). The same log feeds the end-of-incident summary and the shift report.

---

## 5. Guardrails

- **Nothing is copied.** Sources under GPL/LGPL (Albo1125's plugins, Luxart Vehicle Control, ELS-FiveM, Automatic Roadblocks, DLSv2) and MIT (Wraith ARS 2X, RS9000, UnitedCallouts) were read for behaviour only. No code, strings, sounds or images from them are in this report beyond short identifiers needed to cite behaviour.
- **Audio must be original**: record or license our own dispatcher voice, tones and clicks. One of the studied plugins states that its scanner audio comes from a commercial game; do not follow that example.
- **No real product identity**: the radar manuals carry proprietary notices; only the generic three-window arrangement is described. Use a fictional radar brand, our own face design and colours, and fictional siren-controller names.
- **No real technique simulation**: forced-stop manoeuvres, contact tactics and their AI equivalents in the studied mods are listed only as SKIP. The arrest model in 4.6 is deliberately non-contact.
- **Radio codes are fiction-defined**: real agencies disagree on code meanings, so the game defines Code 2 / 3 / 4 once and teaches them.
- **Server authority**: radar speeds, locks, compliance rolls, pursuit level, Resolve and Arrest Progress are all server state; clients render and request.

---

## 6. Open questions for the lead

1. Is a spoken dispatcher in scope for launch, or text plus tones first? The grammar supports either; voice costs roughly 130–150 clips per voice.
2. Should the pro radar layout (two rows, same/opposite split, Doppler) be a setting from day one or a progression unlock?
3. How many police players per pursuit do we design for? The shared Resolve and Arrest Progress numbers depend on it.
4. Are player-controlled suspects planned for a later mode? If yes, the gadget set needs racer-side counters from the start.

---

## 7. Sources (all fetched 2026-12-21)

"Raw" = read as plain file via raw.githubusercontent.com. "WebFetch" = fetched through a tool that returns a summary.

| ID | URL | What was read |
|---|---|---|
| S1 | https://raw.githubusercontent.com/WolfKnight98/wk_wars2x/master/cl_radar.lua (also README.md, config.lua, fxmanifest.lua) | Raw. Radar variables, beam layout, target sorting, lock and fast-lock logic, operator menu, timing. MIT licence confirmed in manifest. |
| S2 | https://raw.githubusercontent.com/WolfKnight98/wk_wars2x/master/nui/radar.html | Raw. Full UI structure of radar, remote, plate reader, settings. |
| S3 | https://raw.githubusercontent.com/WolfKnight98/wk_wars2x/master/nui/radar.js (and radar.css) | Raw. Sound list, lock voice mapping; searched for brightness options. |
| S4 | https://raw.githubusercontent.com/WolfKnight98/wk_wars2x/master/cl_plate_reader.lua | Raw. Plate scan ranges, BOLO auto-lock. |
| S5 | https://raw.githubusercontent.com/Albo1125/PoliceSmartRadio/master/Config/*.ini and Display/DisplayPositioning.ini | Raw. Keys, controller buttons, display, panic settings, 3 buttons per page. |
| S6 | https://raw.githubusercontent.com/Albo1125/PoliceSmartRadio/master/PoliceSmartRadio/PoliceSmartRadio.cs and Main.cs | Raw. Registered button actions, audio file names. |
| S7 | https://raw.githubusercontent.com/Albo1125/PoliceSmartRadio/master/PoliceSmartRadio/DisplayHandler.cs | Raw (searched). Sounds, animation, button XML sets, API. |
| S8 | https://raw.githubusercontent.com/Albo1125/PoliceSmartRadio/master/PoliceSmartRadio/Actions/{PlateChecker,Panic,RequestPit,EndCall,RunPedName}.cs | Raw. Plate-check exchange and audio assembly, panic, authorisation flow. |
| S9 | https://raw.githubusercontent.com/Albo1125/LSPDFRPlus/master/LSPDFR+/LSPDFR+.ini and EnhancedPursuitAI.cs | Raw. Settings, three AI postures, automatic mode, staggered distances. |
| S10 | https://raw.githubusercontent.com/LMSDev/LSPDFR-API/master/API%20Documentation/Guide%20to%20using%20the%20LSPDFR%20API%20and%20Documentation%20-%20Albo1125.pdf | PDF text (17 pages). Callout lifecycle, scanner audio functions, pursuit and backup functions. |
| S11 | https://raw.githubusercontent.com/LMSDev/LSPDFR-API/master/API%20Examples/DemoProject/DemoProject/Callouts/ChaseCallout.cs | Raw. Official example callout with pursuit. |
| S12 | https://raw.githubusercontent.com/LMSDev/LSPDFR-API/master/API%20Examples/DemoProject/Dependencies/LSPD%20First%20Response.dll | Public type and member names only (text strings in the SDK reference assembly): backup unit/response enums, callout members. |
| S13 | https://www.lcpdfr.com/wiki/lspdfr/04/features/callouts/ and https://www.lcpdfr.com/wiki/lspdfr/04/features | WebFetch. Dispatch offer and accept; feature index with keys. |
| S14 | https://www.lcpdfr.com/wiki/lspdfr/04/features/settings/ | WebFetch. lspdfr.ini settings and defaults. |
| S15 | https://www.lcpdfr.com/wiki/lspdfr/04/features/police-computer/ | WebFetch. Computer and Police Radio options. |
| S16 | https://raw.githubusercontent.com/Albo1125/Assorted-Callouts/master/AssortedCallouts/Callouts/{AssortedCallout,HotPursuit,OrganisedStreetRace,StolenPoliceVehicle}.cs | Raw. Scanner token sequences, decline handling, pursuit text update, code-4 close. |
| S17 | https://raw.githubusercontent.com/Albo1125/Assorted-Callouts/master/AssortedCallouts/Assorted%20Callouts.ini | Raw. Frequencies, call sign format, keys. |
| S18 | https://raw.githubusercontent.com/Albo1125/Traffic-Policer/master/Traffic%20Policer.ini, Traffic%20Policer/TrafficPolicerHandler.cs, SpeedChecker.cs, Ambientevents/Speeder.cs, Callouts/DriverUnderTheInfluence.cs | Raw. Ambient event odds and gating, speed checker modes, speeder behaviour, DUI callout audio. |
| S19 | https://raw.githubusercontent.com/sEbi3/UnitedCallouts/master/README.md, UnitedCallouts.ini, Callouts/MoneyTruckTheft.cs | Raw. Pack features, settings, scanner tokens. |
| S20 | https://raw.githubusercontent.com/XibblEDK/DynamicCallouts/master/README.md | Raw. Existence and description of "Dynamic Callouts". |
| S21 | https://www.lcpdfr.com/wiki/lspdfr/04/features/pursuits/ | WebFetch. Pursuit start, blip states, search, Pursuit Menu. |
| S22 | https://www.lcpdfr.com/lspdfr/04/features/ | WebFetch. "Pursuit Initiated" notification and flashing minimap. |
| S23 | https://www.lcpdfr.com/wiki/lspdfr/04/features/requesting-assistance/ | WebFetch. Call it in, Backup Menu, response types, agencies. |
| S24 | https://raw.githubusercontent.com/PieRGud/ComputerPlus/master/README.md | Raw. Computer+ feature list and changelog. |
| S25 | https://www.lcpdfr.com/wiki/lspdfr/04/features/traffic-stops/ | WebFetch. Traffic stop flow. |
| S26 | https://www.lcpdfr.com/wiki/lspdfr/04/features/interaction-menu/ | WebFetch. Interaction and vehicle menus. |
| S27 | https://bejoijo.com/post/stop-the-ped | WebFetch. Stop The Ped features, v4.9.5.4. |
| S28 | https://bejoijo.com/post/ultimate-backup | WebFetch. Ultimate Backup features, v1.8.7.1. |
| S29 | https://raw.githubusercontent.com/yoep/AutomaticRoadblock/master/README.md, AutomaticRoadblock/AutomaticRoadblocks.ini, Pursuit/PursuitLevel.cs, Pursuit/EPursuitState.cs | Raw. Pursuit levels, timers, states. |
| S30 | https://www.lcpdfr.com/downloads/gta5mods/scripts/40849-automatic-roadblocks/ | WebFetch. Feature description, audio provenance statement. |
| S31 | https://www.lcpdfr.com/files/file/38133-prowler-radar/ | WebFetch. Prowler Radar description and v1.3 changes. |
| S32 | https://www.lcpdfr.com/downloads/gta5mods/scripts/54787-stalker-dual-sl-radar-with-doppler-sound/ | WebFetch. Stalker Dual SL Radar plugin. |
| S33 | https://forum.cfx.re/t/free-seeker-dual-dsr-radar/5395926 | WebFetch. Seeker Dual DSR remote functions and keys. |
| S34 | https://forum.cfx.re/t/release-wraith-ars-2x-police-radar-and-plate-reader-1-0-0/1058277 | WebFetch. Author's feature list; Doppler listed as future. |
| S35 | https://www.hamilton.ca/media/4637 | PDF text. Stalker DSR 2X operator's manual (display, icons, audio). Layout summarised only. |
| S36 | https://www.lcpdfr.com/files/file/15354-police-smartradio-the-successor-to-police-radio/ | WebFetch. Status and version of Police SmartRadio. |
| S37 | https://www.lcpdfr.com/downloads/gta5mods/scripts/28003-grammarpolice | WebFetch. Grammar Police description. |
| S38 | https://sites.google.com/view/immersive-plugins-team/grammar-police | WebFetch. Keys, call sign format, test phrases. |
| S39 | https://www.lcpdfr.com/files/file/37828-callout-interface/ | WebFetch. Callout Interface features, v1.4.1. |
| S40 | https://raw.githubusercontent.com/christopher-conley/CalloutInterfaceAPI/master/README.md | Raw. Callout description/priority/agency attribute, MDT messages. |
| S41 | https://raw.githubusercontent.com/randomsean/RS9000/master/README.md | Raw. RS9000 features and config. |
| S42 | https://www.hamilton.ca/media/4638 | PDF text. Stalker DUAL / DUAL SL operator's manual (three windows, icons, keys). Layout summarised only. |
| S43 | https://raw.githubusercontent.com/wiki/MrDaGree/ELS-FiveM/Controls.md | Raw. Default ELS controls. |
| S44 | https://raw.githubusercontent.com/MrDaGree/ELS-FiveM/master/ELS-FiveM/vcf/POLICE.xml | Raw. Sample vehicle config: stages, light groups, sounds. |
| S45 | https://raw.githubusercontent.com/MrDaGree/ELS-FiveM/master/ELS-FiveM/config.lua and client/client.lua | Raw (searched). Key map, stage handling. |
| S46 | https://raw.githubusercontent.com/TheMaybeast/DLSv2/main/Templates/DLS.ini | Raw. DLS default key bindings. |
| S47 | https://www.lcpdfr.com/files/file/29261-dynamic-lighting-system/ | WebFetch. DLS description, v2 changes. |
| S48 | https://raw.githubusercontent.com/Albo1125/SirenMastery/master/SirenMastery/SirenMasteryHandler.cs and UIHandler.cs | Raw (searched). Default keys and UI buttons. |
| S49 | https://raw.githubusercontent.com/TrevorBarns/luxart-vehicle-control/stable/SETTINGS.lua, SIRENS.lua | Raw. Settings and tone table. |
| S50 | https://raw.githubusercontent.com/TrevorBarns/luxart-vehicle-control/stable/UTIL/cl_lvc.lua | Raw (searched). Control handling. |
| S51 | https://raw.githubusercontent.com/TrevorBarns/luxart-vehicle-control/stable/UI/locale/en.lua | Raw (searched). Menu texts describing behaviours. |
| S52 | https://docs.luxartengineering.com/llms.txt and pages fleet/in-game-use-guide.md, fleet/readme-1.md, shared-plugins/take-downs.md, shared-plugins/traffic-advisor.md | Raw markdown. Fleet features, rumbler, plugins. |
| S53 | https://en.wikipedia.org/wiki/Siren_(alarm) | WebFetch. Named siren tones. |
| S54 | https://en.wikipedia.org/wiki/Emergency_vehicle_lighting | WebFetch (first 100k characters). Lightbar vocabulary. |
| S55 | https://en.wikipedia.org/wiki/Ten-code | Plain-text extract read directly. History, plain-language recommendation. |
| S56 | https://en.wikipedia.org/wiki/Police_code | WebFetch. Code types, examples, variation. |
| S57 | https://en.wikipedia.org/wiki/Emergency_service_response_codes | WebFetch. US Code 1/2/3. |
| S58 | https://en.wikipedia.org/wiki/APCO_radiotelephony_spelling_alphabet | WebFetch. Alphabet and plate example. |
| S59 | https://en.wikipedia.org/wiki/Adam-12 | WebFetch. Call sign structure. |
| S60 | https://en.wikipedia.org/wiki/Chase_H.Q.?action=raw | Wikitext read directly. Gameplay section. |
| S61 | https://en.wikipedia.org/wiki/Need_for_Speed:_Most_Wanted_(2005_video_game) | WebFetch. Pursuit system. |
| S62 | https://en.wikipedia.org/wiki/Need_for_Speed:_Hot_Pursuit_(2010_video_game) | WebFetch (first 100k characters; little on equipment). Equipment list comes from a search digest citing GameSpot, GamesRadar and the NFS wiki. |
| S63 | https://en.wikipedia.org/wiki/Need_for_Speed_Rivals | WebFetch. Pursuit tech list, car specifications. Busting-bar detail from a search digest citing a gamepressure.com guide. |
| S64 | https://en.wikipedia.org/wiki/Need_for_Speed_Heat | WebFetch. Bust conditions, multiplier. |
| S65 | https://en.wikipedia.org/wiki/Burnout_3:_Takedown | WebFetch. Boost and takedown economy. |
| S66 | https://en.wikipedia.org/wiki/The_Crew_(video_game) | WebFetch. Calling All Units summary. Arrest-timer detail from a search digest of previews. |

Repository discovery used GitHub's public repository search (`gh api search/repositories`) and the jsDelivr package index (`https://data.jsdelivr.com/v1/package/gh/{owner}/{repo}@{branch}`) for file listings.

---

## 8. Could not access (exact failures)

| Target | What happened | Consequence |
|---|---|---|
| lcpdfr.com, direct | `curl`: HTTP 429 "Too Many Requests" (openresty). Headless browser: HTTP 403, page "Checking your browser, please wait… Please solve the captcha to continue". I did not attempt the captcha. | All lcpdfr.com facts come through the summarising fetch tool, so they are tagged [V\*] and are not verbatim. |
| docs.lcpdfr.com | `curl: (56) CONNECT tunnel failed, response 502`. | Not used. The host may not exist. |
| web.archive.org / archive.org | `curl: (35) Recv failure: Connection reset by peer` (proxy note: tunnel closed mid-exchange); headless browser HTTP 502; availability API HTTP 429; fetch tool: "unable to fetch from web.archive.org". | No archived pages were read. |
| GitHub REST API for specific repositories, and github.com HTML | API: "GitHub access to this repository is not enabled for this session". HTML: HTTP 403. | Worked around with repository search + raw files + jsDelivr listings. GitHub wikis other than ELS-FiveM's Controls page were not read. |
| YouTube (yt-dlp) | Search: "HTTP Error 403: Forbidden". Video page: "Failed to extract any player response". | No video descriptions or transcripts. Nothing in this report comes from video. |
| Wikipedia API from a script | HTTP 429 "We suspect this request is automated… please respect our robot policy". | Two pages were read directly before the block (Chase H.Q., Ten-code). The rest were read through the summarising fetch tool. |
| nfs.fandom.com, fandom.com | HTTP 402 via the fetch tool. | NFS equipment details rely on search digests. |
| gamespot.com | HTTP 403 via the fetch tool. | Same as above. |
| Documentation shipped inside plugin downloads | Not obtained (downloads are archives behind the site): Police SmartRadio documentation, Traffic Policer and LSPDFR+ documentation PDFs, Grammar Police phrase list, Prowler Radar PDF, the original single-player ELS manual and ELS.ini, Stop The Ped and Ultimate Backup config files. | Key bindings and menu details for Stop The Ped, Ultimate Backup, Prowler, Grammar Police and single-player ELS are incomplete. ELS is documented here through the open FiveM port. |
| Kustom Signals radar manuals | Located on manual-hosting sites; not read. | Only Stalker layouts are verified. |
| "Dual Strike Radar", "Dynamic Dispatch" | No plugin with either name found on GitHub or the web. | Closest real plugins are listed in section 0. |
| LSPDFR specifics not on any page I could read | Accept-window duration, the exact scanner lines played during a pursuit, and how the base mod's suspect AI chooses routes. | Tagged [M] or left unstated in 2.1. |
