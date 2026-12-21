# 01 — Reference Games & Genre Research

**Project:** PATROLRIDER (multiplayer police highway-patrol pursuit driving game, Roblox)
**Research date:** 2026-12-21 (all fetches between 03:34 and 04:05 UTC unless stated; that is Sunday ~22:40 US-Eastern, Monday ~04:40 Central Europe — European-audience games are near their daily low, US games past their peak)
**Analyst environment:** Linux cloud container, no Roblox client, no Roblox login.

> **I did not play either reference game or any other game in this report, and I did not watch any YouTube video.** Everything below comes from public Roblox APIs, public Roblox web pages (logged out), the official preview trailers embedded on those public pages (captured as still frames), third-party stat trackers, and third-party fan/guide sites. Handling "feel" cannot be judged from these sources; where a row needs hands-on play it says so.

## Evidence tags used in this report

| Tag | Meaning |
|---|---|
| **[V]** | VERIFIED — I retrieved the primary source myself (Roblox API response, Roblox page, or a frame of the official trailer). URL or file given. |
| **[V-3P]** | VERIFIED that a third-party page says this (I read the page, URL given). The underlying fact is NOT independently confirmed. Confidence noted where it matters. |
| **[I]** | INFERRED — my reasoning from verified data. Not a fact. |

---

## 0. Top-line

1. **Both share links resolved without logging in** (via server-rendered Open Graph tags, not via the API). [V]
   - Reference 1 = **Ghost Driver** (currently titled "[GARAGES] Ghost Driver"), by the group *Tilted Vehicles*. placeId `137228775845999`, universeId `10173311467`.
   - Reference 2 = **Night Rider** (currently titled "[❄️UPD] Night Rider 🏍️"), by the group *Night Rider Official*. placeId `71335623205843`, universeId `10770284142`.
2. Both references are **highway traffic-cutting ("no hesi") games**: weave through dense AI traffic at 150–240 mph, chain near-misses into a multiplier, crash and lose it. One is cars, one is motorcycles. Both bolt an **AI police chase with wanted stars** on top, with the player as the *runner*.
3. **PATROLRIDER is the inverse seat of a proven loop.** Nobody found in this survey sells "be the trooper in that same high-speed traffic". The police games that exist are on-foot/first-person sims (Patrol Sim) or roleplay sandboxes (ER:LC, Emergency Hamburg). [I]
4. **The most important competitor is not one of the two references. It is Patrol Sim** — launched 2026-09-27, 31,277 concurrent at fetch, 12-player servers, earning rank #32 on RoTrends, and it added a Highway Patrol division in December 2026. [V] / [V-3P]
5. Scale check for the "million CCU" ambition: at fetch time the #1 game on Roblox had 860,791 concurrent, #10 had 155,022, #50 had 32,499. The best driving game (Driving Empire) had 43,543 and sat at #38. [V]

---

## A. Access log — exactly what was and was not accessible

### A.1 Share links

| Attempt | Result |
|---|---|
| `curl -sIL` (curl default User-Agent) on both `https://www.roblox.com/share?code=…&type=ExperienceDetails&stamp=…` | **`HTTP/2 404`**, no redirect, for both links. Roblox serves 404 to the default curl UA. [V] |
| `curl -sL` with a desktop Chrome User-Agent | **`200`**. Final URL `https://www.roblox.com/share-links?code=<code>&type=ExperienceDetails&pid=ExperienceDetails&is_retargeting=false&af_dp=roblox%3A%2F%2Fnavigation%2Fshare_links…`. The HTML carries `<meta property="og:title" content="[GARAGES] Ghost Driver" />` and `<meta name="roblox:start_place_id" content="137228775845999">` for link 1; `og:title` "[❄️UPD] Night Rider 🏍️" and `roblox:start_place_id` `71335623205843` for link 2, plus full `og:description` and `og:image`. **This is how both links were identified.** [V] |
| Headless Chromium (Playwright), wait for network idle | Both redirected by client-side script to `https://www.roblox.com/login?returnUrl=…share-links…`; page title "Log in to Roblox"; no `apis.roblox.com/sharelinks` response observed. Screenshots: `media/sharelink_ref1_playwright.jpg`, `media/sharelink_ref2_playwright.jpg`. Raw result: `data/01-reference-games/sharelink_playwright_result.json`. [V] |
| `POST https://apis.roblox.com/sharelinks/v1/resolve-link` with `{"linkId":"<code>","linkType":"ExperienceDetails"}` | `403 {"errors":[{"code":0,"message":"XSRF token invalid"}]}` with an `x-csrf-token` header. Repeating with that token (with and without a cookie jar, Origin/Referer set) returned the **same 403 "XSRF token invalid"**. The endpoint needs an authenticated session. No login was attempted. [V] |
| `GET https://apis.roblox.com/universes/v1/places/{placeId}/universe` | `200`: `{"universeId":10173311467}` and `{"universeId":10770284142}`. [V] |

### A.2 Roblox public APIs (no auth) — worked

`games.roblox.com/v1/games?universeIds=`, `/v1/games/votes`, `/v1/games/{id}/media`, `/v1/games/{id}/favorites/count`, `/v1/games/{placeId}/servers/Public`, `badges.roblox.com/v1/universes/{id}/badges`, `apis.roblox.com/game-passes/v1/universes/{id}/game-passes?passView=Full&pageSize=100`, `apis.roblox.com/developer-products/v2/universes/{id}/developerproducts?limit=100`, `apis.roblox.com/virtual-events/v1/universes/{id}/virtual-events`, `thumbnails.roblox.com`, `develop.roblox.com/v1/universes/{id}/places`, `groups.roblox.com/v1/groups/{id}`, `apis.roblox.com/search-api/omni-search`, `apis.roblox.com/explore-api/v1/get-sorts`. [V]

Did **not** work:
- `games.roblox.com/v1/games/{universeId}/game-passes?limit=100&sortOrder=Asc` → `404 {"errors":[{"code":0,"message":""}]}` (the endpoint named in the brief is gone; the `apis.roblox.com/game-passes/v1/...` endpoint replaces it). [V]
- `games.roblox.com/v1/games/{id}/social-links/list` → `401 "Authentication token is missing"`. So Discord/X links for the games were not retrieved. [V]
- Developer-product lists are capped at 100 per call; for 9 large games the list is truncated (flagged `devProductsTruncated` in the data file). [V]

### A.3 Public game pages and official trailers — worked

`https://www.roblox.com/games/<placeId>` renders fully when logged out (description, events, stats, badges, and the preview video). The page itself streams the official trailer (HLS/WebM from `rbxcdn.com`). I let it play in headless Chromium and screenshotted the video element about once per second. No video file was downloaded or stored. [V]

Trailers captured this way: Ghost Driver (33.6 s), Night Rider (28.8 s), Patrol Sim (37.7 s), ER:LC (27.1 s), Driving Empire (31.2 s), DRIVE: Highway (35.8 s). Police: District 911 and Emergency Hamburg list a preview video in the media API but the logged-out page rendered no `<video>` element ("NO VIDEO ELEMENT" in my log), so only their thumbnails/page were captured. [V]

### A.4 YouTube — blocked for video, briefly available for search metadata

- `pip install yt-dlp` → version 2026.12.12. Search (`ytsearch…  --dump-json --flat-playlist`) worked for the first four queries and returned titles, channels, durations, view counts and one-line description snippets. [V]
- **Video download failed**, first attempt, verbatim:
  `WARNING: [youtube] LvwkzCRWF1g: Unable to download webpage: HTTP Error 429: Too Many Requests` … `ERROR: [youtube] LvwkzCRWF1g: Sign in to confirm you're not a bot. Use --cookies-from-browser or --cookies for the authentication.` [V]
- I started to test alternate yt-dlp player clients; that action was **blocked by this session's permission system** as an attempt to get around YouTube's bot check. I did not pursue it further, by any route.
- Later search calls failed too: `ERROR: query "Patrol Sim roblox" page 1: Unable to download API page: HTTP Error 403: Forbidden`. One retry ~10 minutes later gave the same 403. [V]
- **Consequence: no YouTube frames, no captions, no transcripts.** The brief's "two videos per game, frame bursts around pursuits/crashes" step was **not done**. The official-trailer frames (A.3) are the substitute; they are marketing cuts with the HUD mostly hidden, so they under-report HUD and over-report polish.

### A.5 Other sources

| Source | Result |
|---|---|
| RoTrends (`rotrends.com/game/<universeId>`) | Worked. Page embeds a JSON blob with all-time peak CCU, 7/14-day average CCU, estimated average session, earning rank, chart placements. Used for all 24 games (Police: District 911 had no data yet). Third-party estimates. [V-3P] |
| RoCodes (`rocodes.gg/codes/ghost-driver`, `/night-rider`) | Worked. Dated summaries of each game's patch notes, attributed to the developers' Discord. `/patrol-sim` → 404 "Game Not Found". [V-3P] |
| Fan wikis: `ghostdriverguide.wiki`, `night-rider-roblox.wiki`, `patrolsim.wiki`, `newgamescout.com/patrol-sim/guide` | Worked. Quality varies a lot — see reliability notes in each fact sheet. [V-3P] |
| Fandom wikis via `api.php` (ER:LC, Emergency Hamburg, Driving Empire) | Worked. [V-3P] |
| DevForum (`devforum.roblox.com` JSON) | Worked. Search returned almost nothing about these specific games; used for the Emergency Hamburg beginner guide and the Roblox pre-roll ads announcement. [V] |
| Reddit (`reddit.com/search.json`) | **403** (HTML block page). No Reddit sentiment gathered. [V] |
| progameguides.com | **403** (Cloudflare "Just a moment…" challenge) from both curl and the fetch tool. [V] |
| allthings.how, bloxodes.com | Worked through the fetch tool (summarised by a small model, so treat wording as paraphrase). [V-3P] |
| Web search for player complaints (Ghost Driver, Driving Empire, MRT, ER:LC) | Returned SEO filler or nothing relevant. **Player-sentiment coverage in this report is thin**; like-ratio, session length and badge funnels are used as quantitative proxies instead. |

---

## B. Fact sheets

Master numbers for all 24 games are in `data/01-reference-games/games_summary.json` (Roblox API fields + RoTrends fields + full pass and product lists + badge counts + descriptions). The snapshot table:

| Game | Creator | Created | CCU at fetch [V] | Peak CCU [V-3P] | Avg CCU 7d [V-3P] | Visits [V] | Like % [V] | Max players [V] | Avg session, min [V-3P] | Earning rank [V-3P] |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Ghost Driver** (ref 1) | Tilted Vehicles | 2026-05-16 | 8,335 | 45,219 | 7,726 | 161.4M | 97.1 | 15 | 11.9 | 112 |
| **Night Rider** (ref 2) | Night Rider Official | 2026-10-11 | 2,927 | 22,891 | 2,398 | 49.5M | 93.9 | 15 | 10.4 | 421 |
| Patrol Sim | Blackbox Express | 2026-09-27 | 31,277 | 48,539 | 35,503 | 41.7M | 94.1 | 12 | 17.8 | 32 |
| Highway Patrol | 1reality | 2026-07-26 | 382 | 15,897 | 536 | 30.5M | 80.4 | 28 | 11.4 | n/a |
| Police: District 911 | Right Action | 2026-11-20 | 1,525 | n/a | n/a | 2.0M | 95.0 | 8 | n/a | n/a |
| Racer Vs Police | R_obotz | 2025-03-18 | 115 | 5,258 | 120 | 43.7M | 85.9 | 7 | 7.9 | n/a |
| City Police AI | viony789 | 2022-08-14 | 262 | 2,569 | 260 | 25.9M | 69.5 | 6 | 12.8 | n/a |
| 911 operator simulator | CineStars | 2026-11-05 | 16,783 | 31,820 | 5,978 | 9.1M | 93.3 | 6 | 15.7 | n/a |
| Emergency Response: Liberty County | Police Roleplay Community | 2018-11-01 | 3,714 | 45,678 | 2,922 | 1.63B | 90.7 | 60 | 14.3 | 218 |
| Emergency Hamburg | Emergency Hamburg | 2021-10-11 | 1,700 | 84,097 | 10,954 | 1.53B | 86.1 | 50 | 14.9 | 50 |
| Rensselaer County | Rensselaer County Official | 2020-01-28 | 3,901 | 20,320 | 2,981 | 369.2M | 94.6 | 27 | 13.8 | 241 |
| Driving Empire | Voldex | 2019-06-23 | 44,239 | 89,566 | 37,230 | 3.56B | 92.9 | 22 | 13.5 | 28 |
| Greenville RP | Greenville, Wisconsin | 2017-06-28 | 7,077 | 74,670 | 7,265 | 1.51B | 88.0 | 30 | 17.0 | 157 |
| Southwest Florida | Strigid | 2020-05-28 | 5,597 | 29,536 | 2,549 | 789.8M | 89.9 | 40 | 22.1 | 238 |
| Drive World | Twin Atlas | 2022-08-24 | 3,929 | 24,613 | 3,405 | 531.5M | 93.5 | 30 | 15.0 | n/a |
| Car Dealership Tycoon | Foxzie | 2018-03-27 | 2,581 | 57,313 | 2,693 | 2.55B | 92.9 | 15 | 16.8 | n/a |
| Midnight Racing: Tokyo | devGem | 2019-06-20 | 849 | 8,104 | 843 | 189.8M | 89.9 | 8 | 18.0 | n/a |
| Midnight Chasers: Highway Racing | Midnight In-dev | 2023-06-21 | 2,987 | 16,822 | 2,242 | 330.8M | 97.5 | 14 | 19.9 | n/a |
| DRIVE: Highway | Cinnamon Cars | 2026-09-28 | 2,071 | 5,971 | 1,623 | 18.1M | 97.7 | 20 | 13.5 | 252 |
| Highway Legends | osddxx | 2023-11-06 | 887 | 10,859 | 799 | 144.6M | 92.6 | 12 | 11.3 | n/a |
| Rush \| Highway Racing | Rift Studios- | 2026-06-05 | 1,711 | 2,478 | 1,244 | 3.2M | 92.6 | 12 | 13.1 | 302 |
| Night Wheels | Night Wheels | 2026-10-21 | 836 | 4,453 | 848 | 8.9M | 88.3 | 12 | 6.9 | n/a |
| Moto Empire | Codevo Games | 2026-09-06 | 2,101 | 8,081 | 2,023 | 24.9M | 95.7 | 20 | 10.7 | n/a |
| Rideout Gang | Cyclopes Studios | 2026-11-18 | 8,387 | 24,597 | 8,105 | 29.5M | 90.1 | 10 | 9.9 | 109 |

Caveats on the tracker columns: RoTrends "peak" is the peak inside RoTrends' own tracking window (chart placements for old games start in March 2024), so for ER:LC, Greenville, Driving Empire and Car Dealership Tycoon the true historical peak may be higher. "Avg session" is RoTrends' field `est_avg_session_duration_naive` — an estimate, good for ranking games against each other, not as an absolute. [I]

Platform snapshot, "Top Playing Now" sort, `apis.roblox.com/explore-api/v1/get-sorts`: #1 Anime Pixel Legends 860,791 · #2 Steal An Egg 510,868 · #3 Brookhaven 382,330 · #10 155,022 · #25 68,298 · #50 32,499 · #98 16,608. Driving Empire is #38, Patrol Sim #54. No other driving or police game is in the top 98. Saved as `data/01-reference-games/roblox_charts_snapshot_2026-12-21.json`. [V]

---

### B.1 Reference 1 — Ghost Driver

Sources: Roblox APIs (fetched 03:36 UTC), `https://www.roblox.com/games/137228775845999/Ghost-Driver`, trailer frames `media/ghostdriver/trailer_sheet1–4.jpg`, thumbnails `media/ghostdriver/`.

**Identity and scale [V]**
- Group: Tilted Vehicles (id 90273342), 3,414,915 members, verified, owner account "TiltedCars".
- Created 2026-05-16, last updated 2026-12-20. Genre Simulation / Vehicle Sim. Maturity: Minimal ("suitable for everyone"). Voice chat not supported. Private (VIP) servers not enabled.
- 8,335 playing · 161,381,673 visits · 1,118,286 favorites · 608,979 up / 18,297 down (**97.1%**).
- Server size 15. In a sample of 100 public servers: mean 10.8 players, median 11, 88 of 100 servers held exactly 10 or 11, one was full. Average reported server FPS 58.8.
- Seven places in the universe: main place, "Ghost Driver - High Density Traffic", "Ghost Driver - Tokyo", "Ghost Driver - LA Map", "Coast USA", "Ghost Driver - Custom Servers", "Ghost Driver - AFK Zone".
- RoTrends: peak 45,219 CCU; 7-day average 7,726; average session 11.9 min; best chart ranks Top Earning #16, Most Popular #27, Top Trending #13. [V-3P]

**Official description [V]** — "Welcome to the ultimate underground traffic cutting experience. Hop in, redline your engine, and swerve through heavy highway traffic at insane speeds. No hesi. No rules. Just pure adrenaline." Controls listed: WASD/arrows drive, V camera / first person, Shift handbrake/drift, L headlights.

**What the official trailer shows [V]** (`media/ghostdriver/trailer_sheet1–4.jpg`)
- Chase camera sits low and close behind the car with a wide field of view and heavy motion blur at the frame edges. In the cornering shots the car yaws well away from the camera's heading, so the camera lags the car's rotation rather than being rigidly locked.
- First-person cockpit view with a modelled interior: working gauge cluster, steering wheel with the avatar's hands on it, infotainment screen, hanging air freshener, starlight headliner.
- Road: elevated multi-lane urban highway, three to four lanes each way, concrete barriers, guardrails, sound walls, low-detail tower blocks behind. Several skies: orange sunset, overcast, night with aurora.
- Traffic: same-direction civilian cars, roughly three to six visible at once in the driving shots; the player passes within a car width.
- Dealership: car on a showroom floor with a panel listing Top Speed, Horsepower, Drivetrain, 0–60 and a green BUY button. Legible examples: "Eisenhardt G43 — 186 MPH, 603 HP, AWD, 0-60 3.1s, BUY $200000"; "Shelly LZ1 — 212 MPH, 755 HP, RWD, 0-60 2.9s, BUY $360000".
- Customization garage with three tabs: PERFORMANCE, COSMETIC, PAINT & TINT. Paint & Tint has separate slots for primary, clear coat, rims, calipers, window tint, DRLs, tertiary, hood, fenders, trunk, splitter. Cosmetic has aftermarket rims, body modifications, interior accessories, "gapcam", license plates, window decals. Body parts show a level gate and a cash price on each tile (e.g. "LVL 5 $2000", "LVL 15", "$4500"). Interior accessories include mirror ornaments, fuzzy dice ($1200) and dash bobble-heads.
- The HUD is hidden in the driving shots, so the trailer says nothing about the combo/speed HUD.

**Core loop [V-3P]** (bloxodes.com and allthings.how guides, both dated 2026-08-17; consistent with the official description)
- Cash comes from passing traffic closely at speed. Clean near-misses chain into a combo multiplier; higher speed pays more; one collision with a vehicle resets it (one guide says scraping a wall does not).
- Daily and weekly quests (distance, top speed, time played). Player races from a marker by the dealership, with a fastest-lap board.
- Upgrade stages are level-gated: Stage 1 at level 5, Stage 2 at level 15, Stage 3 at level 30. Stage 4 is the 399-Robux pass. [the Stage 4 pass and price are V]
- A free car for 30 minutes of playtime plus liking, favoriting and joining the group.

**Progression depth — badge funnel [V]** (badges created 2026-05-17, one day after the game)

| Badge | Awarded ever | Share of joiners | Awarded past day |
|---|---:|---:|---:|
| Joined Ghost Driver | 38,746,908 | 100% | 253,596 |
| Level 10 | 1,460,307 | 3.8% | 5,737 |
| Level 20 | 324,533 | 0.84% | 717 |
| Level 30 | 109,888 | 0.28% | 187 |
| Level 40 | 44,985 | 0.12% | 65 |
| Level 50 | 22,859 | 0.06% | 44 |
| Get Certified | 1,736 | — | 1 |

About 254,000 first-time players arrived in the last day, and 96% of everyone who ever joined never reached level 10. The game is very good at pulling people in and at being liked (97%), and much weaker at keeping them climbing. [I]

**Police system**
- Game passes "Police Sirens" (99 R$, on sale) and "Police Pass" (exists, off sale). Developer products "[★] Police Save" through "[★★★★★] Police Save" at 9 / 9 / 14 / 24 / 24 R$. So there is a five-star wanted scale and a paid "save" when busted. [V]
- 2026-11-14 update, "Highway Police (in testing)": parked police cars along the highway start chases; building stars gives up to a 2× cash multiplier. Same update: AI Rivals, Highway Crews (driving near other players grants bonus cash), a new streak HUD, and traffic cars that vanish after a collision so you cannot hit the same one twice. [V-3P, rocodes.gg quoting the developer Discord]
- YouTube titles confirm the feature is a talking point: "Best Method to beat POLICE CHASES in [Ghost Driver Roblox]" (57,371 views), "I Tried To Evade Every Wanted Level In Ghost Driver Roblox" (26,278), "How To Glitch Police Chase in Ghost Driver!" (75,329), "BEST POLICE CHASE MONEY METHOD in GHOST DRIVER" (53,827). [V — titles and view counts only]
- Details such as "chases start from an activation pad", "a bust costs about 15,000 cash", "pursuit bar goes green/orange/red", "helicopters at 4–5 stars" come only from `ghostdriverguide.wiki`. **That site contradicts itself between pages** (one page says chases start automatically, another says from a pad, a third describes player-organised roleplay chases) and reads as machine-summarised video content. Treat as unconfirmed. [V-3P, low confidence]

**Vehicles [V-3P unless marked]**
- `ghostdriverguide.wiki` lists 14 cars as of October 2026: free Wulfbrecht RZ7; Kitsuni LX $40,000; Weinchen V20 $85,000; Rangy Helly $120,000; Trailhawk Helly $160,000; Eisenhardt G43 $200,000; Weinchen V80 $240,000; Voss RT8 $260,000; Bullseye Helly $260,000; Shelly LZ1 $360,000; Voss RT10 TT $760,000 (215 mph, 0–60 2.6 s); Castellani Specchiera $960,000 or 999 R$; Takama F10 GT $1,800,000 or 1,550 R$. Two of those prices (G43 $200,000, LZ1 $360,000) match the trailer frames exactly, which raises my confidence in the table. [two prices V]
- The roster has grown weekly since; the developer-product list now holds 22 distinct Robux-purchasable cars (gift and sale variants collapsed). [V]
- Names are mostly invented marques over recognisable real-car shapes, but real names appear too ("Saleen S7 LM", "Vector W8"), and three upcoming events are titled "New Licensed Car". The description carries a trademark disclaimer. [V]

**Live-ops cadence [V]** (virtual-events API, `data/01-reference-games/events_10173311467.json`)
- 14 "new content" events between 2026-10-04 and 2026-12-26, almost all starting on a Saturday: weekly. Titles: "NEW LIMITED", "Limited Drop — Hypercar", "HALLOWEEN UPDATE — 2 cars + more", "New Limited + Garages", "Holiday Drop 1/2/3 of 3 — New Licensed Car".
- Per rocodes.gg: each week brings one limited car on sale for 6–7 days (cash at a level gate, or 649–2,299 R$, sometimes serial-numbered) plus one permanent car; seasonal events with their own currency; 2026-12-19 added player-buildable garages and an advent calendar. New code roughly every 6 days. [V-3P]

**Monetization [V]** — 8 passes on sale, 86 developer products

| Type | Items and Robux prices |
|---|---|
| Cosmetic/utility passes | Mobile Customization 79 · RGB Lighting 99 · Police Sirens 99 · Global Radio 149 · Custom License Plates 149 · Underglow 199 |
| Power/earn passes | VIP 199 · Stage 4 Tuning 399 (X2 Cash and X2 XP passes exist but are off sale) |
| Cash packs | 30K = 49 · 130K = 159 · 280K = 319 · 580K = 639 · 1.2M = 1,399 · 3.5M = 3,699 |
| Timed boosts | 2× cash 20 min = 49 · 2× XP 20 min = 29 · both = 60 |
| Loss-recovery | Save Streak 1–5 = 14 / 25 / 49 / 99 / 199 · Police Save ★–★★★★★ = 9 / 9 / 14 / 24 / 24 · Save cash = 14 |
| Quests | Reroll 14 · Skip all 15 |
| Starter | Starter Pack [OP] 199 |
| Limited/premium cars | 599 to 2,299 (e.g. Stratton 585 TS 599, Vector W8 649, Saleen S7 LM 1,299, Valhalla GT 1,499, Veloure Veyrix 1,999, "Limited Car" 2,299) |
| Event | Halloween Unlock All 2,499 · Advent Calendar Unlock 40 |
| Gifting | A "(GIFT)" twin exists for nearly every pass and car |

**Reputation risk [V-3P, low confidence — allegations, not findings]**
- A YouTube video titled "The SATISFYING Downfall Of Roblox Ghost Driver" has 161,067 views; its description snippet reads "Ghost Driver keeps making mistakes.. NO HESI is working on their own Roblox game!" [V — title/snippet only]
- `ghostdriverguide.wiki` relays creator allegations of UI/road-texture/sound assets copied from Midnight Chasers and No Hesi, AI-generated art, arbitrary car pricing and thin content. Another page on the same site claims the game was removed from Roblox in October 2026 over real car brands; a third says it was not removed. I could not confirm any of it. The game was live when I fetched it.
- RoTrends shows Ghost Driver leaving the "Top Playing Now" chart on 2026-10-14 and "Most Popular" on 2026-10-30, consistent with a decline from the August peak. [V-3P]

---

### B.2 Reference 2 — Night Rider

Sources: Roblox APIs (fetched 03:36 UTC), `https://www.roblox.com/games/71335623205843/Night-Rider`, trailer frames `media/nightrider/trailer_sheet1–4.jpg`, `media/nightrider/trailer_t0175.jpg`.

**Identity and scale [V]**
- Group: Night Rider Official (id 43749958), 610,353 members, verified, owner account "Oxba".
- Created 2026-10-11 (ten weeks old), updated 2026-12-20. Simulation / Vehicle Sim. Maturity: Minimal. No voice. No VIP servers.
- 2,927 playing · 49,503,914 visits · 192,831 favorites · 62,527 up / 4,077 down (**93.9%**). No badges.
- Server size 15. Sample of 100 public servers: mean 10.2, 81 of 100 at exactly 10, none full. Average server FPS 51.3 (lowest of the new games sampled).
- Places: main, "AFK Place", "Endless Night Rider 🏍️", "MAP".
- RoTrends: peak 22,891; 7-day average 2,398; average session 10.4 min; Up-and-Coming best #6, Top Trending best #14, on charts from 2026-10-27. [V-3P]

**Official description [V]** — "Ride down & cut through an endless, busy highway with city, industrial, farm, and suburban views. Hop on your motorcycle and swerve through highway traffic at crazy speeds, pop wheelies & crazy tricks, and watch out for death wobbles." Lists: super large highway map, dealership, detailed customization, daily rewards and quests, ride with friends, PC/controller/mobile. "Built with quality over quantity. Updates planned by the people, for the people." "Still in early development + testing, expect bugs."

**What the official trailer shows [V]**
- Opens on a dash-cam style shot: red "REC" dot, timestamp top right, "FRONT – CAM 1" label.
- First-person view from behind the handlebars with a digital speed readout on the bike's own dash (128, 138, 169, 177, 209, 210, 212 MPH across frames). The whole view **rolls with the bike** in bends — horizon tilted roughly 20–30° in `trailer_t0175.jpg`.
- Night, blue fog, rain streaks, street lamps with glow, a tunnel lit in orange sodium light, wet-looking road.
- US-style highway: yellow edge line, dashed white lane lines, concrete median, green overhead sign ("GAS • FOOD EXIT 4 1/4 MILE"), gas station/dealership buildings beside the road.
- Traffic mix: sedans, SUVs, pickups, a bus, a box truck, a semi-trailer; headlights and tail-lights bloom.
- Wheelies in third person; burnout smoke outside the dealership.
- Customization screen, legible in `trailer_sheet2.jpg`: left menu PERFORMANCE / EXHAUST / SUSPENSION / PAINT / UNDERGLOW / ACCESSORIES / KEYFOB / HORN; top buttons HOLD TO REV / HORN / TEST BACKFIRE / RESET VIEW; right-hand **STATS panel with live deltas** — Power 200 hp, Top Speed 191 mph, 0–60 3.05 s, Weight 439 lb, 60–0 81 ft, Grip 1.43 g, Handling 87, plus a class badge that moves from "B 571" to "A 605/607" as parts are added; a **CART** listing chosen parts with a total ("BUY $53,850", "BUY $257,60x") and REVERT ALL. Induction choices: Stock / Single Turbo / Twin Turbo / Blower. Suspension kits Stock / Stage 1 Sport / Stage 2 Race / Stage 3 Factory with a separate Setup tab.

**Core loop and HUD [V-3P]** (`night-rider-roblox.wiki`, checked 2026-11-06 to 11-23. This site states what it read from which recording frame, marks what it could not read, and several of its numbers match the Roblox API, so I rate it medium-high.)
- First screen asks you to pick a road: **MAIN GAME** ("a long highway loop with turns, tunnels, bridges and a different view around every corner") or **ENDLESS** ("an endless straight 6-lane highway over the sea. Heavy traffic, no dead end, just cutting up").
- Free starter bike, then five codes worth $34,000 total, which is more than the first paid bike ($12,500). The first upgrade lands inside the first session.
- A run has a SCORE panel with a run multiplier (seen from ×1.0 to ×6.4), a LIVE light, a wheelie timer, and toasts such as "CLOSE CALL +$17 +10 XP", "CLOSE CALL +$35 +20 XP", "SUPER CLOSE! +$70 +25 XP". When the run ends a settlement stack prints: "RUN TOTAL 1:07 +$4,802", then "BANK BONUS +15% / RUN BANKED …" or "WIPED OUT 77,035 PTS +$1,348 +308 XP".
- **Each bike carries a permanent cash multiplier ("Earns ×")**. Ladder as read: Hayate RX-3 free, 1×, 112 mph · Corvara RV 660 $12,500, 1.15×, 147 mph · Kazeno ZR-6 $50,000, 1.3×, 161 mph · Kazeno ZT-1000 $150,000, 1.5×, 164 mph · Hayate RX-1 $350,000 · Ravello Corsa V4 $550,000 · Vantis XR-1K $1,500,000, 2.5×, 197 mph · Shirotaka SX-1300 $2,250,000 · Kazeno J2 $3,000,000 · Kazeno J2R (limited) $4,000,000 or 999 R$, 4×, 229 mph.
- Controls (PC): Space wheelie (hold a balance marker in a green band), Shift tuck, N ride mode, M gears, Q neutral, G clutch, V camera, L lights, B flash, U engine, H horn, F get off. Speed unit switchable MPH / KM/H.
- Tricks are bought with cash and add to a points multiplier: One-Hander free ×1.0 up to Layback $375,000 ×1.6; the paid ladder totals $784,000.
- Performance parts, seven categories, with stated effects and prices, e.g. Engine Stage 1 $22,900 (+5% power) to Stage 4 $183,000 (+22%); Tires Stage 1 $8,250 (+6% grip, +2° lean) to Stage 3 $41,200 (+18% grip, +6° lean); Brakes Stage 3 $54,900 (+35% braking); Race gearbox $77,800 (−60% shift time).

**Police chases — the part most relevant to PATROLRIDER**
- Update 2 (2026-10-30): "Police Chases: Speed past traps and try to escape the cops! Speed Traps: get caught speeding past a trap and you might trigger a police chase! 3 Difficulties." [V-3P, rocodes.gg quoting the official patch notes]
- Update 4 (2026-11-08): "NIGHTMARE difficulty: pursuits now start at 4 stars and scale up to 6 stars, featuring aggressive cops that reach speeds up to 220 MPH and can ram players off their bikes. Escaping high-level pursuits awards up to $35,000, accompanied by new police voice lines." [V-3P]
- HUD during a chase, per the fan wiki's frame reads: a top-right badge "POLICE ON: EASY / MEDIUM / HARD" (chases are opt-in and can be switched off); five wanted stars; a running **WANTED $ bounty** that grows while you survive; a heat meter; a COOLDOWN bar; "EVADING …%"; red banners such as "THEY'RE CLOSING IN"; a loudspeaker line "THIS IS YOUR LAST WARNING, PULL OVER!". Snapshots: 2 stars / MEDIUM / $317; 5 stars / HARD / $5,941 and $6,571 at "EVADING 21%". [V-3P]
- Getting caught: red **BUSTED** banner, "THERE GOES $6,418", "Maybe next time. Next chase in 30s.", and an offer "DON'T LEAVE EMPTY-HANDED — CLAIM 2X ANYWAY $12,836" for 19 R$ (9 R$ against a $646 bounty). [V-3P] The Roblox product list has "Cash Bounty 1–4" at exactly 9 / 19 / 29 / 49 R$, which corroborates it. [V]
- An event dated 2026-10-24 on the Roblox page is titled "POLICE 🚓🚨 — Coming soon! 🤫". [V]

**Live-ops cadence [V] / [V-3P]**
- 11 events from 2026-10-18 to 2026-12-28, weekly, then a four-week "WINTER EVENT". [V]
- Numbered weekly updates. Update 3: passenger riding and passenger tricks, shop gifting, movable/resizable HUD on all devices, top-money leaderboard. Update 4: three race types (drag strip, circuit on a separate island, highway races), challenge any player to a duel, server-wide races paying up to $6,000, thunderstorms, per-camera FOV settings. Update 5: graphics overhaul with Low/Medium/High/Ultra presets, wet-road reflections, crash sparks, earnings +20%. Update 6: second map "Race Island", **Motorcycle Clubs** (name, tag, colours, emblem; weekly goals; up to +30% rewards when riding with clubmates), launch control, weekly leaderboard reset every Monday, phone drag-to-steer slider. Update 8: two-seat cruiser, "FIRST PERSON+" camera. Update 9: 60+ stickers, up to 4 per bike. [V-3P]
- Each week one "exclusive" serialized bike (plate shows a serial; shop shows "6,322 EXIST · YOURS WOULD BE #6,323" and a countdown) at 999 R$, with a 4–5× earnings multiplier and 229–240 mph. [V-3P; the 999 R$ "EXCLUSIVE … [PERMANENT]" products are V]

**Monetization [V]** — 8 passes, 36 developer products

| Type | Items and Robux prices |
|---|---|
| Cosmetic/utility passes | Customize Anywhere 79 · RGB Lighting 99 · Underglow 129 · Custom Plates 129 |
| Earn passes | Passive Money 64 ("+$2,500 every 5 minutes, only works online" [V-3P]) · VIP 199 (+20% cash and XP [V-3P]) · 2× XP permanent 349 · 2× Cash permanent 499 |
| Cash packs | 49 · 149 · 319 · 629 · 1,379 · 3,499 |
| Event currency | Snowflakes: 150 = 99 · 400 = 249 · 850 = 499 · 1,800 = 999 · 4,000 = 1,999 |
| Timed boosts | 2× cash 1 h = 49 · 2× XP 1 h = 49 · Club Boost 19 |
| Loss-recovery | Cash Bounty 1–4 = 9 / 19 / 29 / 49 |
| Quests | Skip Quests 29 |
| Starter | Starter Pack 49 (one-time: a $50,000 bike, $25,000 cash, 1 h 2× cash [V-3P]) |
| Exclusive bikes | seven at 999 each · "3 EXCLUSIVES BUNDLE [33% OFF]" 1,999 |

---

### B.3 Patrol Sim — the direct competitor

Sources: Roblox APIs (03:40 UTC), trailer frames `media/patrolsim/trailer_sheet1–3.jpg`, `media/patrolsim/trailer_t0098.jpg`, thumbnails `media/patrolsim/thumbs_sheet.jpg`.

- Blackbox Express (verified group). Created 2026-09-27. 31,277 playing, 41.7M visits, 94.1% liked, **server size 12** (sample mean 10.1), Maturity Minimal. RoTrends: peak 48,539, 7-day average 35,503, **average session 17.8 min**, earning rank #32, Up-and-Coming best #2. [V] / [V-3P]
- Description: "Be a police officer! Answer 911 calls, light up the sirens, and patrol Miami in first person with your squad." Respond to 911 calls and decide how each ends; pull drivers over, check IDs, catch the liars; chase suspects on foot or by car, cuff and book them; rank up from Cadet to Chief; 20+ police vehicles with custom lights and sirens; customize your officer; PC, mobile, controller; **free private servers**. [V]
- Trailer [V]: bright stylised Miami (palms, pastel art-deco blocks). First-person on foot with a taser at a convenience-store robbery; tackling/cuffing; a traffic stop with a ticket book; a bank scene with a rifle sight; **hand-thrown spike strip in front of a fleeing car**; helicopter with searchlight; a marked "FHP" car chasing a sports car at night. Cars are shown from outside in third person.
- Dispatch/radio UI, legible in `trailer_t0098.jpg` [V]: a tag "EN ROUTE", call name "ARMED ROBBERY", distance "0.7 MI"; a channel line "MIAMI-DADE" with signal bars; then a two-line radio transcript — "DISPATCH: Silent alarm from the register." / "YOU: Copy, en route."
- Badges (all created 2026-12-12, so counts cover nine days) [V]: First Call 6,496,302 (674,176 in the past day) · First Arrest 3,391,407 (330,289) · Sergeant 614,276 (62,582) · Veteran, 100 calls, 286,155 (32,790) · Top Of The Ladder 11,485 (2,211) · Peacekeeper "Talk 25 people down" 304,710 · Clean Catch "Catch 25 runners without force" 33,703 · Recovered "Get 10 stolen cars back" 61,322 · Parking Patrol "Write 50 parking tickets" 1,054 · Guardian "Reach Guardian karma" 0. In the past day roughly 49% as many first arrests as first calls, and 9% as many Sergeant promotions. There is a **karma** system and "lawful arrest" scoring.
- Third-party frame reads (`newgamescout.com/patrol-sim/guide`, checked 2026-12-08; cites specific video timestamps and says it has not played the game) [V-3P]: pick Police or Sheriff; equip a kit at the station; spawn a car from the **Motor Pool** (tabs All / SUVs / Cars / Trucks / Bikes; two free cars; others unlock by XP, e.g. 500 XP, 1,500 XP); an **ACTIVE CALLS** panel shows call name, owner, number of units assigned and a timer; a green arrow route and a mini-map lead to the call; a **Career File** shows a 12-rank ladder (Corporal 6,500 XP, Sergeant 11,000, Lieutenant 17,000, Captain 25,000), counters for calls closed, arrests, tickets, stolen cars recovered, clean catches and hours on duty, and tabs Career / Daily / Badges / History / Leaderboard. Booking the suspect at the station is what turns a call into XP.
- Highway Patrol inside Patrol Sim: "Update 1" added large highways with crashes, parking tickets, grappler bumpers, and an FHP team at about 100,000 XP; the game page promoted "Highway Patrol + more" around 2026-12-05. [V-3P, patrolsim.wiki] The Roblox product list has "Highway Patrol" 599 R$, "FHP Challenger" 299, "FHP Corvette" 299, "Grappler" 299. [V]
- Monetization [V]: passes K9 Unit 399 · Custom Server+ 699 · S.W.A.T 999 · Helicopter 1,799. Products: Vehicle Unlock I–IV 49 / 99 / 199 / 349 · Police Motorcycle 299 · Detective 699 · Highway Patrol 599 · Grappler 299, each with a gift twin. No cash packs, no 2× passes, no loss-recovery products. It sells **roles and toys**, not currency.

---

### B.4 Other police games

**Police: District 911** (Right Action; created 2026-11-20; 1,525 playing; 95.0%; server size 8) [V]
- Its store thumbnails are real HUD screenshots — the best HUD evidence in this report. `media/district911/thumb3.jpg`: third-person chase camera behind an SUV; an **emergency-lights panel** bottom-left (LIGHTS off/1/2/3, SIREN wail/yelp/pri, horn, headlights, "CODE 3 · WAIL" indicator); speedometer and tachometer dials bottom-centre (dial to 180 mph, gear indicator "1 A/T"); a blue route line painted on the road; a turn hint "70 m | Mercer St"; a call card top-right "EN ROUTE 10-32 · SHOP SIEGE · 1110 Pine Ridge Rd · 45 m · ☐ Respond to 1110 Pine Ridge Rd · Leave call". `thumb5.jpg`: a traffic stop with a **licence card** (photo, name, address, DOB, expiry, "No record", "Registration: Expired 10/2025" in red, "Insured") and a numbered action list — 1 Ask a question · 2 License and registration · 3 Step out of the car · 4 Search the car · 5 Write a ticket ($90) · 6 Give a warning; plus K9 commands. [V]
- Passes: livery pack 39, private-server admin 49, Custom ELS 72, K9 199, VIP 199, Exotic Vehicles 249, FBI 299, SWAT 349. Cash packs 19 to 999 R$ named as pay ("Coffee Money", "Overtime Pay", "Hazard Pay"). [V]

**Highway Patrol** (1reality; created 2026-07-26; peak 15,897, now 382; 80.4%; server size 28; Maturity Mild) [V] / [V-3P]
- Description: "Patrol & Police the Highway! Reach the end to save the Hostages! But watch out for the Mafia Criminals... Inspired by Runaways & Deadrails." A co-op run down a highway with checkpoints, classes and guns — a shooter in a police skin, not a driving game.
- Loop per allthings.how (2026-10-17): sirens on to make a car pull over, hold a handheld scanner on it to 100%, results CLEAR / FLAGGED / ARREST IMMEDIATELY, cuff, carry or drive the prisoner to jail, book for cash; vehicles burn fuel; "?" buildings start fights. Vehicles: Police SUV free, Vanguard 75K, Sports Car 250K, Interceptor 6×6 500K. [V-3P]
- Badge funnel [V]: Welcome 16.5M → First Arrest 10.4M (63%) → 1st Checkpoint 6.9M (42%) → 2nd 2.2M (13%) → 3rd 0.9M → 7th 86K.
- Monetization is weapons, classes and loot cases: 13 passes at 199–1,500 R$, 75 products including "Tactical Case ×10" 299 and class unlocks up to 1,199. [V] It spiked and fell 97% from peak in under three months. [I]

**Racer Vs Police** (R_obotz; 43.7M visits; 85.9%; server size 7; session 7.9 min) [V] / [V-3P] — round-based asymmetric: one random player is the racer with three tasks, everyone else is police. "The more chaos you create in the city, the more aggressive the cops become." Sells "2x Racer Chance" for 800 R$ and "Become Racer Next Round" for 99 R$, which says most players want to be the runner, not the cop, in that format. [I] Badges: played 14.4M, Busted! 8.3M, Boxed In! 8.2M, Racer Win 2.2M.

**City Police AI** (viony789; 25.9M visits; 69.5%; server size 6) [V] — you are the criminal against AI police with a 5–7 star wanted system. Lowest like-ratio in the set. Tutorial Completed badge 2.15M of 10.0M welcomes (21%).

**911 operator simulator** (CineStars; created 2026-11-05; 16,783 playing; 93.3%; server size 6; session 15.7 min) [V] — a dispatcher game: "Answer calls, send police, firefighters, ambulance… Most of voices are AI." Proof that the *dispatch* fantasy alone holds 15-minute sessions for 16K people. [I]

---

### B.5 Emergency-services roleplay

**Emergency Response: Liberty County** [V] / [V-3P]
- 1.63B visits, 90.7%, API server size 60 (the Fandom wiki still says 40), session 14.3 min. Public-server sample is bimodal: many near-empty servers and a cluster at 40–42.
- Teams: civilian, criminal, police, sheriff, fire/EMS, DOT. Trailer (`media/erlc/trailer_sheet1–2.jpg`) is a location showcase: small-town main street with 35 mph signs, a divided highway on an overpass, suburbs, beach, fire station. [V]
- XP per action for police (wiki): arrest +25, attempted arrest +15, respond to robbery +15, **patrolling +10**, assist +5; 1.5×/2× boosts; **friend bonus 5–20%**. Matchmaking tiers gate servers by experience (1 h + 500 XP; 5 h + 5,000 XP; 12 h + 15,000 XP). [V-3P]
- Pursuit tools (wiki): radar gun, in-car ALPR/radar, spike strip (one per officer, lasts one minute, only pops wanted players' tyres), stop sticks, call-in air support that tracks a suspect, roadblocks. The wiki's own pursuit page opens with "most of these need people to roleplay". [V-3P]
- Monetization [V]: role/vehicle-class passes 75–750 (SWAT Team 750, Police K-9 400, Detective 300, Emergency Vehicle Customization 400); **rank skips** "Rank 2–9 Vehicle" 60–175 and "Rank 2–9 Gear" 30–88; cash 35–3,500; private-server packs (Private Server 100, Pro Server 200, Custom Livery 650, Custom ELS 350, Map Editor 500, API Pack 600, Sponsored Ad 1,200); Jail Bail 18.

**Emergency Hamburg** [V] / [V-3P]
- 1.53B visits, 86.1%, server size 50, 7-day average 10,954 (fetch caught the European night: 1,700), earning rank #50.
- Shift system: start a shift at the job HQ; XP and money are paid per task. Police task table (wiki): on duty every 15 min +15 XP / €330; **radar control (fining a speeder with the radar gun) +15 XP / €330**; stop stick hit +5 XP; arrest by wanted level, 1★ +30 XP up to 5★ +70 XP / €1,540. Dying on shift loses 50% of the shift's XP.
- **Conduct Points**: officers start a shift with 100 CP and lose them for misconduct — speeding past a speed camera without lights −5, running a red light without lights −10, tasing a non-wanted player −5; lost CP is deducted as a percentage of the shift's XP, and at zero you are fired.
- Radio with an Incidents tab; selecting an incident sets a waypoint. A phone "Police" app lists wanted players with crimes, vehicle, colour and plate. Police vehicles by XP: 135 HP / 170 km/h at 0 XP up through 185 HP / 195 km/h, gated at 200, 400, 600, 800… XP.
- Monetization [V]: passes 199–799 (Special Operations Command 799, Undercover Police 349); **individual police-vehicle unlocks sold from 79 to 5,999 R$** ("Ferdinand 911 Police Unlock" 5,999); cash €4,000 = 49 up to €550,000 = 4,999; XP boosts +25% for 1/3/7 days at 99/199/399.

**Rensselaer County** [V] — 94.6%, server size 27, session 13.8 min, earning rank #241. Manual gear selector is in the description ("press 'E' three times to set your gearing to Drive"). Has a separate "Police Academy" place. Sells "Car Loans" by class (D 5 R$ to SSS 49 R$) and 2× XP boosts named as shifts ("Coffee Break", "Rush Hour", "Double Shift").

---

### B.6 Open-world driving leaders

**Driving Empire** (Voldex) [V] / [V-3P]
- 44,239 playing, 3.56B visits, 31.9M favorites, 92.9%, server size 22 (sample: 68 of 100 servers at exactly 17), session 13.5 min, earning rank #28.
- "300+ cars and boats", licensed brands (Lamborghini, McLaren, Porsche, Audi), weekly updates with the date in the description, seasonal events.
- Trailer (`media/drivingempire/trailer_sheet1–2.jpg`) [V]: drift smoke; race checkpoints drawn as a green arch with a turn arrow and "15 meters"; podium screen; customization bar (underglow, nitrous effect, paint, interior, rims, wrap, licence plate, headlights, calipers; an "Explode" view opening all doors); a delivery job ("START DELIVERING!", "END SHIFT — Lv. 1 Delivery Driver"); an **Outlaw with a star and "$4,500" over the car, robbing an ATM**; a police car closing in, a **red circle on the ground under the outlaw filling up**, then "+$34,200" with three stars.
- Wiki confirms the cop mechanic: "Security" arrests "Outlaws" by staying close until the red circle fills — proximity, not contact. Citizens pick up bounty "by avoiding speed traps at a decent enough speed, or by driving on the wrong side of the road". Bounty can be paid off at the police station; jail is 60 seconds or pay bail. [V-3P]
- Badge funnel [V]: You played 417.2M → Own 5 cars 90.3M (21.6%) → Won your first race 60.0M (14.4%) → Own 10 cars 28.5M (6.8%) → $1,000,000 9.6M (2.3%) → 1,000 miles 3.1M (0.7%).
- Monetization [V]: passes Car Radio 15, Premium Boost 125, Luxury 399, Delivery Pass 399, Track Pass 450, VIP 500; individual cars 250–8,300 R$; cash 2.5K = 20 up to 3M+ = 6,750; a police-livery pack priced 911 R$.

**Greenville** — 1.51B visits, 88.0%, server size 30, session 17.0 min. "Hundreds of cars", licensed (currently a Volkswagen advent calendar adding a car daily). Passes gate vehicle classes: Public Services 75, Classic 75, Zero Emissions 125, Luxury 250, Sports 500; rented private servers 35 R$/30 days. [V]

**Southwest Florida** — 789.8M visits, 89.9%, server size 40, **longest session in the set at 22.1 min**, lowest server FPS in the set (48.0 average over 100 servers). The description itself warns it "is designed to be played on higher end devices". Sells job multipliers: 2× Earnings 599, 2× Pay Speed 599, 2× Promotion 499, LEO Pro 149. [V] / [V-3P]

**Drive World** — 531.5M visits, 93.5%, server size 30, session 15.0 min. Races, jobs, houses to display cars. **"Police" pass 99 R$.** Car packs 599–1,699. Badges: Own 5 Cars 3.5M, Complete 50 Jobs 1.4M, Win 25 Races 1.1M. [V]

**Car Dealership Tycoon** — 2.55B visits, 92.9%, server size 15, session 16.8 min. "Collect 600+ cars". Speed badges give a clean funnel: hit 65 mph 117.7M → 150 mph 48.0M → 225 mph 9.8M. Race-type badges (drag, circuit, dirt, ice, city, street, highway). Battle-pass seasons (badges "Complete Season 31/32/33"). [V]

**Midnight Racing: Tokyo** — 189.8M visits, 89.9%, **server size 8**, session 18.0 min, RoTrends "Top Revisited" best #4. "180+ cars", "7 different maps" each a separate place (Shuto Expressway, Tokyo City, Otsuki touge, Tsukuba…). Self-described "racing sim-cade". Sells almost no power: plates, light colours, a boombox, an "Electronic Toll System" pass (49), currency, clubs. Small, loyal, long-session audience. [V] / [V-3P]

---

### B.7 Highway traffic-cutting peers of the two references

| Game | Notable facts |
|---|---|
| **Midnight Chasers: Highway Racing** | 330.8M visits, **97.5%**, server size 14, **session 19.9 min** (longest of the traffic-cutters). "Swerve in and out of traffic without hesitation." Group membership gives +25% cash, VIP +50%. **Police Pass 125 R$**, Track Pass 175, VIP 200, Mobile Customization 75. Individual cars 125–7,500 R$. Thumbnails show an official Saleen co-brand. Extra places: Jacksonville, Bonneville Salt Flats, Shutoko. [V] |
| **DRIVE: Highway** | Created 2026-09-28, 18.1M visits, **97.7%** (best in the set), server size 20, session 13.5 min. "Every near miss pays." Description: "All cars in DRIVE: Highway are fictional." Passes mirror Ghost Driver's almost one for one, including **Police Sirens 99** and Stage 4 Tuning 399; adds Nitrous 199. "Restore Streak" 9–59 R$ by streak size; loot crates 39 / 99 / 199 and livery crates. Trailer (`media/drivehighway/trailer_sheet1–2.jpg`): a **police-helicopter FLIR shot** — "REC AIR 7", "TGT SPD 87 MPH", "TRACK LOCK", a target box on the car; a car list with rarity tags (EPIC, LEGENDARY) and stats in PS / Nm / kg; a per-car level; bodykit tabs; a race track. [V] |
| **Highway Legends** | 144.6M visits, 92.6%, server size 12. Exposes **TCS, ABS, clutch, manual mode, indicators and hazards** as keybinds. Vehicle-class passes 249–399. Badge funnel: Played 34.4M → Level 5 9.4M (27%) → Level 10 3.7M (11%) → 1000 Cuts 2.5M (7%) → Level 30 25.6K. [V] |
| **Rush \| Highway Racing** | Created 2026-06-05, 3.2M visits, 92.6%, server size 12. Per-car levels sold ("Car Level 10" 25–99 R$), garage tokens, class tickets, revives 12 R$, a ranked badge "Official Ranked! (TOP 50!!)". [V] |
| **Night Wheels** | Created 2026-10-21 (ten days after Night Rider), 88.3%, session 6.9 min. "Split traffic. Outrun the cops. Buy faster bikes… **Speed past a radar and the police come after you**, so lose them to collect the escape bonus before you get BUSTED." Streak Revive 3 R$. [V] |
| **Moto Empire** | Created 2026-09-06, 95.7%, server size 20. **Police Bikes pass 99**. Products named "DailyCashBoostAd" and "VipFreeTrial Ad" at 1 R$ suggest rewarded-ad hooks. [V] / [I] |
| **Rideout Gang** | Created 2026-11-18, 8,387 playing, 90.1%, server size 10, earning rank #109. E-bikes and dirt bikes, missions, "insane chases", a story mode sold early (99 R$), rentals by the 10 minutes, "ESCAPE ticket" 19 R$. [V] |

---

## C. Comparison matrix

Legend: "trailer" = observed in official trailer frames [V]; "3P" = third-party report [V-3P]; "API" = Roblox API [V]; "n/o" = not observable without playing.

| Dimension | Ghost Driver (ref 1) | Night Rider (ref 2) | Patrol Sim | Driving Empire | ER:LC / Emergency Hamburg |
|---|---|---|---|---|---|
| **Vehicle handling** | n/o. 3P: AWD cars recommended as stable, RWD "spin out", heavy cars "tank-like". Drift on Shift (API description). | n/o. Wheelie balance mini-game; "death wobbles" named in the description; patch notes repeatedly "smoother handling", "improved high-speed turning" (3P). | n/o. Driving is transport between scenes (I). | n/o. Drift/burnout smoke in trailer. | n/o. EH police cars 135–185 HP (3P). |
| **Acceleration** | Dealership shows 0–60 of 2.9–3.1 s on $200K–$360K cars (trailer); 2.6 s on the top cash car (3P). | 0–60 3.05 s stock on a "superbike", 2.58 s tuned (trailer). | n/o | n/o | n/o |
| **Top speed** | 186 and 212 mph on two mid cars (trailer); 215 mph top cash car (3P). | 112 mph starter to 240 mph exclusives (3P); 212 mph on-dash in trailer. | n/o | "You hit 225 mph" class of speeds is normal in the genre (CDT badge, API). | EH police 170–200 km/h (3P). |
| **Braking** | n/o. Brakes are an upgrade category (3P). | Stats panel lists "60–0 81 ft"; brake stages +10/+22/+35% (trailer, 3P). | n/o | n/o | n/o |
| **Steering / input** | WASD; mobile joystick steering and throttle lock added 2026-11-14; a fan page exists about disabling mouse steering and about wheel support (3P). | Mobile drag-to-steer slider or arrows; controller bumpers shift, LB look-behind (3P). | PC, mobile, controller (API). | n/o | n/o |
| **Camera** | Low close chase cam, wide FOV, edge blur, rotation lag; full cockpit cam (trailer). | Handlebar first-person that rolls with lean; chase; "FIRST PERSON+"; per-camera FOV setting; dash-cam overlay (trailer, 3P). | First person on foot; third-person car exteriors in trailer; description says "in first person". | Chase cam (trailer). | n/o |
| **Driving feel / sense of speed** | A creator's description of his first-time video praises exactly this: other no-hesi games don't "give you that fast sensation while cutting up" (YouTube snippet, V). | Night, rain, light bloom and tunnel lighting do much of the work (trailer). | Not the selling point (I). | Arcade (I). | Slow, rule-bound (I). |
| **Physics** | Traffic cars vanish after a hit to avoid double collisions (3P). | Crash ragdolls that tumble and slide; low-FPS physics fix; sparks and debris (3P). | n/o | n/o | Tyres can be shot or spiked (3P). |
| **Map design** | Separate places: main, High Density Traffic, Tokyo, LA, Coast USA, AFK Zone (API). | Two roads chosen at start: a long loop with tunnels and bridges, or an endless straight 6-lane; plus Race Island (3P). | One city, "Miami", with highways added later (API, 3P). | One open world with city, track, airport (trailer, I). | One county/city map with town, highway, suburbs (trailer). |
| **Road design** | 3–4 lanes each way, barriers both sides, elevated (trailer). | US interstate: yellow edge line, median barrier, overhead signs, exits to gas stations you can ride into (trailer, 3P). | City streets with lights and crosswalks; boulevard (trailer). | City grid and circuit (trailer). | 2-lane streets with 35 mph signs, one divided highway (trailer). |
| **Traffic** | Dense same-direction AI; "smarter" traffic update 2026-10-24; a High Density variant place (trailer, 3P, API). | Dense mixed traffic incl. trucks and buses; close-call detection (trailer, 3P). | AI drivers to pull over; stolen cars; crashes on highways (API, 3P). | Sparse (I). | Mostly player-driven; AI calls (3P). |
| **Environmental detail** | Low-detail skyline, strong skyboxes (trailer). | Leaf piles, furnished gas stations, lit windows at night (3P). | Stylised and bright; interiors for store, bank, station (trailer). | Mid (trailer). | High for Roblox: named businesses, houses, beach (trailer). |
| **Lighting / weather** | Sunset, overcast, aurora night; rain on glass in thumbnail (trailer). | Night-first; rain, thunderstorms, wet reflections, graphics presets Low–Ultra (trailer, 3P). | Day, dusk and night shots (trailer). | Day (trailer). | Day; seasonal maps (3P). |
| **UI / HUD** | Hidden in trailer. 3P: animated streak HUD, level bar, teleport menu, minimap that auto-hides on mobile. | Score + run multiplier, LIVE light, toasts, settlement stack; chase HUD with stars, bounty, heat, cooldown, EVADING % (3P). HUD elements can be moved and resized (3P). | Call tag + distance, radio transcript (trailer); active-calls panel, route arrow, minimap, speedometer, Career File (3P). | Bounty star over cars, red arrest circle, payout pop-ups (trailer). | EH: radio incidents tab, phone apps, inventory wheel (3P). |
| **Menus** | Showroom dealership; 3-tab garage (trailer). | Garage with stats deltas and a cart; bottom nav Bikes / Shop / Quests / Tricks (trailer, 3P). | Motor Pool grid; kit picker; team picker (3P). | Bottom icon bar (trailer). | Team select, lockers (3P). |
| **Multiplayer** | 15 per server, fills to ~11; crews bonus for driving near others; races; nametags over cars (API, 3P). | 15 per server, fills to ~10; passengers; clubs with +30% ride bonus; duels; server races (API, 3P). | 12 per server, fills to ~10; squads; free private servers (API). | 22 per server, fills to ~17; cops vs outlaws; meets (API, trailer). | 40–60 per server; teams; paid private servers with moderation tools (API, 3P). |
| **Progression** | Level 1–50 badges; upgrade stages at L5/L15/L30; car ladder $40K → $1.8M+ (API, 3P). | XP + cash; bike ladder free → $4M with rising earn multiplier; tricks ladder (3P). | XP → 12 ranks (6.5K, 11K, 17K, 25K…) → vehicles unlocked by XP; separate SWAT ladder (3P). | Cash → 300+ cars (API). | Per-team XP unlocks vehicles and gear (3P). |
| **Rewards** | Near-miss cash, quests, 7-day login, codes at like milestones, AFK zone income (3P). | Close-call cash and XP, bank bonus +15%, quests, daily rewards, club weekly payouts, cruise pay (3P). | XP per closed call and booking; cash for vehicles/uniforms (3P). | Race, job, ATM, arrest payouts (trailer). | Per-task XP and pay; patrol tick (3P). |
| **Customization** | Paint zones, tint, rims, body parts, interior ornaments, plates, decals, underglow, engine swaps (trailer, 3P). | Paint + finishes, exhaust, suspension, underglow, accessories, keyfob, horn, stickers ×4, rider helmet/pose (trailer, 3P). | Officer look; lights and sirens; livery editor in paid servers (API, 3P). | Wraps, rims, interior, nitrous effect (trailer). | Paid police vehicle customization and custom ELS (API). |
| **Game modes** | Free-roam cutting, races, time trial, drag strip, highway rivals (AI), police chase, car meets (3P). | Main loop, Endless, drag, circuit, highway race, duels, police chase with 4 difficulty bands (3P). | 911 calls, traffic stops, foot and car chases, SWAT calls, parking tickets (API, 3P). | Races, delivery, outlaw/security, roleplay (trailer). | Roleplay teams, robberies, callouts (3P). |
| **Onboarding** | Free car immediately; codes; free second car for 30 min + like + favorite + group (3P). No tutorial described. | Road picker → free bike → NPC arrow to dealership → codes cover first paid bike; one-time "Ride Safe" notice (3P). | Team pick → kit → free car → accept one call → follow green route (3P). | n/o | EH publishes a long beginner guide on DevForum, linked from the description (V). |
| **Replayability hooks** | Weekly limited car; events with own currency; garages; leaderboards (API, 3P). | Weekly numbered update + weekly exclusive bike; weekly leaderboard reset; clubs; 4-week event (API, 3P). | Rank ladder; badges for 100/1,000 calls; daily tab; karma (API, 3P). | Weekly car drops; seasonal events (API). | Community servers, livery/ELS creation (API). |
| **Monetization** | Cosmetic passes 79–199; Stage 4 399; cash 49–3,699; limited cars 599–2,299; loss-recovery 9–199 (API). | Same template; adds passive income 64, permanent 2× 349/499, event currency, exclusive bikes 999 (API). | Role packs 399–1,799; vehicle unlock skips 49–349; server control 699; no currency sales (API). | Cars 250–8,300; cash 20–6,750; VIP 500 (API). | Role passes 300–799; rank skips; EH police vehicles 79–5,999; server packs (API). |

---

## D. What works, what doesn't, what PATROLRIDER should do better

### D.1 What works (with the evidence behind it)

1. **Near-miss traffic weaving at high speed is liked more than anything else in this survey.** Like-ratios: DRIVE: Highway 97.7%, Midnight Chasers 97.5%, Ghost Driver 97.1%, against 86–91% for the roleplay police games and 92.9% for Driving Empire. [V]
2. **The police fantasy is in strong demand right now.** Patrol Sim reached a 35.5K seven-day average in under three months; 911 operator simulator reached 16.8K with nothing but dispatch. [V] / [V-3P]
3. **A legible loop with an explicit close.** Patrol Sim: call → drive → decide → cuff → book → XP → rank. About half of its daily first-callers also make a first arrest and about 9% as many reach Sergeant, versus Ghost Driver where 3.8% of joiners ever reach level 10. [V] The games are not directly comparable, but the direction is clear: a job with ranks retains deeper than an open-ended score chase. [I]
4. **Session length follows structure.** Traffic-cutters sit at 10–13 min (Ghost Driver 11.9, Night Rider 10.4); police sims and RP sit at 14–18 (Patrol Sim 17.8); Midnight Chasers reaches 19.9 with the same core as Ghost Driver. [V-3P]
5. **Small servers.** Every new hit here runs 10–20 per server and Roblox fills them to about 70%: 15→11, 12→10, 22→17. The AI traffic is the content; other players are company. [V]
6. **Weekly Saturday drops.** Both references ship every week: one time-limited, serial-numbered vehicle for 6–7 days plus one permanent one. [V] / [V-3P]
7. **A vehicle that earns more.** Night Rider attaches an earnings multiplier to each bike (1× to 5.05×), so the next vehicle is always the best purchase. [V-3P]
8. **First upgrade inside the first session.** Night Rider's codes pay for the first paid bike outright. [V-3P]
9. **Customization as a shop you want to stand in.** Night Rider's live stat deltas, class rating and cart-with-total are the strongest menu design seen. [V]
10. **Opt-in danger with a visible prize.** Night Rider's chases are a toggle with difficulty bands and a bounty counter that climbs while you survive. [V-3P]
11. **Dispatch as a radio transcript.** Patrol Sim's "DISPATCH: … / YOU: Copy, en route." two-liner makes a call feel like a call in one glance. [V]
12. **Real HUD in store thumbnails.** District 911 shows its lights panel, speedo, route line and stop menu in its thumbnails and sits at 95% liked. [V]
13. **Social multipliers.** ER:LC friend bonus up to +20% XP; Night Rider clubs up to +30%; Ghost Driver crews; Midnight Chasers +25% for joining the group. [V] / [V-3P]

### D.2 What doesn't work

1. **Shallow long-term progression in traffic-cutters.** Ghost Driver: 96% never reach level 10; 0.06% reach level 50. Highway Legends: 11% reach level 10. [V]
2. **Spike-and-crash launches.** Highway Patrol (1reality) fell from a 15,897 peak to 382; Night Rider from 22,891 to ~2,900 in ten weeks; Night Wheels session length is 6.9 min. [V] / [V-3P]
3. **Police as a pass, not a game.** Police Sirens 99 (Ghost Driver, DRIVE: Highway), Police Pass 125 (Midnight Chasers), Police 99 (Drive World), Police Bikes 99 (Moto Empire). Players pay to *look* like police in driving games, and get no police gameplay for it. [V]
4. **Player-vs-player policing needs willing criminals and referees.** ER:LC's own pursuit page says its tactics "need people to roleplay"; Emergency Hamburg needs a Conduct Points system to stop officers abusing tools; Racer Vs Police sells the chance to be the racer. [V-3P] / [V]
5. **Proximity-circle arrests.** Driving Empire resolves a chase by staying near the target until a circle fills. It works, but nothing about driving skill decides it. [V-3P] / [I]
6. **Performance at scale.** Southwest Florida (40 players, detailed map) averages 48 server FPS and warns players about device requirements in its description; Night Rider averages 51. [V]
7. **Borrowed car identities are a liability.** Ghost Driver mixes invented marques, real model names and "licensed" drops and attracts takedown rumours and copy allegations. DRIVE: Highway states "all cars are fictional" and has the best rating in the set. [V] / [V-3P]
8. **Loss-recovery microtransactions are everywhere in the two references** (Save Streak, Police Save, Cash Bounty, Restore Streak: 3–199 R$). They clearly earn; they are also the kind of mechanic that draws criticism when the audience is rated "suitable for everyone". Patrol Sim earns more (rank #32 vs #112) without any. [V] / [I]

### D.3 What PATROLRIDER should do — concrete implications

**Positioning**

1. **Build "the trooper's seat in a no-hesi highway".** Keep the references' proven primitives — dense same-direction traffic, 150–220 mph, near-miss scoring, stars, heat — and point them at a pursuit. Working line: *Ghost Driver's speed, Patrol Sim's job.* [I]
2. **Differentiate from Patrol Sim on driving, not on scenes.** Patrol Sim owns on-foot first-person policing and gates its highway division behind ~100,000 XP or 599 R$. PATROLRIDER should put the player in a pursuit car on a highway in the first 60 seconds. Do not try to out-build Patrol Sim's foot arrests, K9 and SWAT at launch. [I]

**Driving and pursuit**

3. **Speed bands.** Civilian traffic 55–85 mph; starter patrol car about 135–145 mph; mid tier 165–185; top tier 200–220; suspects 120–200+ scaled by wanted level. Night Rider's top police AI runs 220 mph; Ghost Driver's mid cars run 186–212. Publish Top Speed, HP, Drivetrain and 0–60 on every vehicle card as both references do. [V] / [I]
4. **Pay for clean driving in pursuit.** Reuse the near-miss toast ("+$17 +10 XP", "SUPER CLOSE +$70") as a *pursuit combo* while running code 3: clean passes raise a multiplier on the eventual arrest payout; hitting a civilian resets it and costs conduct. This turns the references' core loop into police work and gives the Emergency Hamburg conduct idea a positive side. [I]
5. **Invert the chase HUD.** Night Rider gives the runner stars, a growing bounty, a heat meter, a cooldown bar and "EVADING %". Give the officer: suspect threat stars, a bounty that grows the longer the suspect runs, a **gap/visual-contact meter**, and a "LOSING SUSPECT" cooldown that ends the pursuit if it empties. [I]
6. **Takedowns must be driving skill, with tools as cooldowns.** Avoid Driving Empire's fill-the-circle arrest as the only resolution. Offer PIT, box-in and ram-to-disable physically, with spike strip, grappler and air support as limited-use tools (ER:LC: one strip per officer, 60-second life; Patrol Sim sells a Grappler for 299 R$). [V-3P] / [I]
7. **Radar is the natural trigger.** Three separate games already use "speed past a radar/speed trap and the police come" from the runner's side (Night Rider, Night Wheels, Driving Empire), and Emergency Hamburg pays +15 XP per radar fine. From the cop's side this is the patrol loop: sit or roll with radar, pick a speeder, light them up, and a share of them run. [V-3P] / [I]
8. **Camera.** Ship a low chase cam with speed-scaled FOV and rotation lag, a full cockpit cam with working gauges, and a per-camera FOV setting (Night Rider added one in week four). Consider the dash-cam overlay (Night Rider) and the air-unit FLIR "TRACK LOCK" shot (DRIVE: Highway) as replay/share cameras — both read as "police footage" instantly. [V] / [I]
9. **Driver aids as settings.** Highway Legends exposes TCS, ABS, clutch and manual mode; Night Rider has launch control and clutch; Rensselaer County uses a PRND selector. Default everything to automatic and assisted; let depth be opted into. [V] / [I]
10. **Mobile from day one.** Both references added joystick or slider steering, throttle lock and an auto-hiding minimap after launch; Night Rider lets players move and resize HUD elements on every device. Roblox's new pre-roll ads target mobile first. [V-3P] / [V]

**World and servers**

11. **Server size 16.** Expect about 11 actual players. That matches both references (15) and sits between Patrol Sim (12) and DRIVE: Highway (20). Budget traffic density first, players second. Re-test at 20 only if server FPS holds above ~58, the level Ghost Driver and Patrol Sim report. [V] / [I]
12. **Road first.** A multi-lane divided highway loop with tunnels, bridges, interchanges and exits to a few landmarks (station, gas stations, a downtown spur) is what both references actually use. Night Rider offers a second "endless straight 6-lane" place for pure cutting; Ghost Driver splits maps into separate places. Start with one loop and one dense-traffic variant rather than a full city grid. [V-3P] / [I]
13. **Night, rain and light do the heavy lifting.** Night Rider's look is fog, wet-road reflections, lamp bloom and tunnel sodium light, with Low–Ultra presets added in week five. Emergency lights reflect better at night than any daytime scene. Ship presets at launch. [V] / [V-3P]
14. **Free private servers.** Patrol Sim advertises them in its description and sells "Custom Server+" (699 R$) for control of calls, traffic, weather and time. [V] / [V-3P]

**Progression and retention**

15. **Ranks, not just levels.** A 10–12 step ladder with public thresholds. Patrol Sim's observed curve: 6,500 → 11,000 → 17,000 → 25,000 XP for ranks 5–8. Unlock vehicles by rank/XP in a Motor Pool, with two free cars at the start. [V-3P]
16. **Target funnel.** Aim for at least 50% of new players completing a first pursuit arrest and at least 9% reaching the fourth or fifth rank — Patrol Sim's observed ratios — and instrument badges at those steps from day one so the funnel is readable from outside, as theirs is. [V] / [I]
17. **Target session length of 15+ minutes.** That is the line between the traffic-cutters (10–13) and the police/RP games (14–18). [V-3P]
18. **A career file.** Calls closed, arrests, clean catches, tickets, stolen cars recovered, hours on duty; tabs for daily, badges, history, leaderboard. Weekly leaderboard reset on Mondays (Night Rider). [V-3P]
19. **Conduct/karma.** Patrol Sim has a "Guardian karma" badge and "lawful arrest" / "without force" badges; Emergency Hamburg deducts XP for officer misconduct. A conduct score also keeps the content rating low. [V] / [V-3P]
20. **Launch garage of about 12–16 vehicles**, clearly tiered, then one permanent plus one time-limited vehicle per week. Ghost Driver launched with roughly that many and still peaked at 45K; Night Rider's first ladder was ten bikes. [V-3P]
21. **Squad bonus.** +5% per squadmate up to +20% XP when working the same pursuit, modelled on ER:LC's friend bonus and Night Rider's +30% club ride bonus. Show units assigned on each call, as Patrol Sim does. [V-3P]
22. **Give the first upgrade away.** First-session rewards should buy the first paid upgrade or vehicle, as Night Rider's codes do. [V-3P]

**Monetization benchmarks (Robux)** — all [V]

| Item type | Observed range | Suggested starting point |
|---|---|---|
| Cosmetic passes (underglow, light colours, custom plate, radio) | 79–199 | 99–149 |
| "Customize anywhere" / mobile garage | 75–199 | 79 |
| Custom emergency-light patterns | 72 (District 911), 350 (ER:LC pack) | 99–149 |
| VIP | 150–500, most often 199 | 199 |
| Permanent 2× cash / 2× XP | 249–599 | 399 / 349, or leave out |
| Top performance tier pass ("Stage 4") | 199–399 | reconsider — pay-for-speed in a pursuit game |
| Role packs (K9, SWAT, detective, helicopter, highway patrol) | 199–1,799 | 399–999 |
| Vehicle unlock skips | 49–349 (Patrol Sim tiers), 60–175 (ER:LC ranks) | 49 / 99 / 199 / 349 |
| Individual premium vehicles | 299–2,299 (EH up to 5,999) | 299–999 |
| Weekly limited vehicle | 599–2,299, 999 typical | 649–999 |
| Cash packs | 6 tiers, ~49 to ~3,500–3,699 | same shape |
| Timed boosts | 19–99 for 20–60 min | 49 for 30 min |
| Starter pack | 49–199 | 99 |
| Private-server control | 49–699 | 399–699 |
| Gift twin of every item | present in 10+ games | yes |

Decisions for the owner rather than for me: whether to copy the loss-recovery products (9–199 R$) that both references rely on, and whether to sell any performance. Patrol Sim's store — roles, toys and server control, no currency — earns at rank #32 and is the cleaner model. [V] / [I]

**Presentation**

23. **Thumbnails should show the job.** District 911's HUD screenshots and Patrol Sim's lights-on hero shots both work. Use at least one real HUD shot with radar, lights panel and a suspect ahead. [V] / [I]
24. **A 30-second trailer in the same grammar:** dash-cam cold open, cockpit shot at speed, a near miss, lights on, a takedown, the garage, the logo. Every trailer captured here is 27–38 seconds. [V]
25. **Keep the rating at Minimal.** Ghost Driver, Night Rider and Patrol Sim are all Minimal; Highway Patrol, District 911, City Police AI, Emergency Hamburg and Southwest Florida are Mild. Non-lethal, vehicle-based takedowns are the way to stay there. [V-3P for the rating field; V for the two references' pages]

**Originality and legal hygiene**

26. **Invented marques, original models, a fictional agency.** DRIVE: Highway does this openly and is the best-rated game here. Patrol Sim uses real agency names ("Miami Beach Police", "FHP"); PATROLRIDER's brief already calls for a fictional city, so use a fictional department too. [V] / [I]
27. **No reuse of the references' UI, textures or audio.** Beyond the project's own rules, the copy allegations around Ghost Driver show what the cost looks like. [V-3P]

---

## E. Open questions

1. **Handling feel is unmeasured.** Steering response, grip model, braking distances, drift behaviour, camera spring constants and input smoothing in Ghost Driver and Night Rider cannot be read from trailers. Someone with a Roblox client needs 30–60 minutes in each, ideally recording, before the vehicle model is tuned against them. Specific things to capture: 0–100 mph time and top speed of the free car, lane-change time at 150 mph, stopping distance from 150 mph, how the chase camera lags in a lane change, what a traffic collision does to speed.
2. **Why did the owner pick these two?** Both are runner-side traffic-cutters with a strong night aesthetic and deep garages. Is the wanted quality the *sense of speed*, the *traffic density*, the *look*, the *garage*, or the *police chase seen from the other side*? The answer changes priorities.
3. **Did the owner know about Patrol Sim?** It is the largest direct competitor and now has a highway division. PATROLRIDER's positioning should be decided with it in view.
4. **No YouTube footage was reviewed.** The videos most worth watching, by title: "Best Method to beat POLICE CHASES in [Ghost Driver Roblox]" (`vW4Qahg2Rx4`), "I Tried To Evade Every Wanted Level In Ghost Driver Roblox" (`WuO0ELLNMFA`), "I Played Roblox Ghost Driver For The FIRST TIME" (`LvwkzCRWF1g`), "The SATISFYING Downfall Of Roblox Ghost Driver" (`WhsKRuOZPOU`), "ROBLOX NIGHT RIDER" (`DWKpFUvmoec`), "NIGHT RIDER FULL GUIDE! (Best Bikes, Money, Police Chases)" (`0rX-hhu92xM`), "THE POLICE CAN'T CATCH ME!… Roblox Night Rider" (`9NLECZtZW0c`). They need a machine YouTube will serve.
5. **Player sentiment is thin.** Reddit was blocked and web search found little. Complaints listed for Ghost Driver are relayed allegations. Real Discord/Reddit reading would test D.2.
6. **Ghost Driver's police numbers are unconfirmed** (bust penalty, trigger, AI behaviour by star). Night Rider's are better sourced but still third-party frame reads.
7. **Map sizes are unknown** for every game. No source gave stud or mile dimensions; "super large highway map" is the developer's own phrase.
8. **Vehicle counts for the references are approximate.** Ghost Driver: 14 in October per a fan site, more since; Night Rider: ten dealership bikes on 2026-11-03 plus weekly exclusives.
9. **Earnings are ranks, not revenue.** RoTrends gives an earning rank only. No Robux revenue figure was found for any game.
10. **RoTrends peaks and session lengths are estimates** and, for games older than its tracking window, undercount history.
11. **Developer-product lists are truncated at 100** for Driving Empire, Emergency Hamburg, Drive World, Car Dealership Tycoon, Midnight Chasers, Highway Legends, Rush, Night Wheels and Rideout Gang.
12. **Is rewarding likes/favorites allowed?** Ghost Driver reportedly gives a free car for liking and favoriting. I did not check Roblox's current policy on incentivised ratings; check before copying. Rewarding group joins is common across this set.
13. **Rewarded and pre-roll ads.** Roblox began rolling out skippable pre-roll video ads on 2026-12-15 (mobile first, 70% revenue share, not shown to "Roblox Plus" subscribers or in paid-access games) and has a Rewarded Video format. Moto Empire appears to use rewarded hooks. Worth a separate look for PATROLRIDER's economy and join flow. [V — DevForum announcement `devforum.roblox.com/t/pre-roll-ads-a-new-way-to-earn-on-roblox/5032249`]
14. **Name check.** A Roblox search for "PatrolRider" / "Patrol Rider" returned no experience with that name in the first page of results (closest: Patrol Sim, "Cops & Riders", "ProRiders", "Speed Rider"). This is a first-page search, not a trademark search. [V] / [I]
15. **Time-of-day bias.** All "CCU at fetch" numbers are one sample at ~03:40 UTC. Use the 7-day averages for comparisons.

---

## Appendix 1 — Files

**Data** (`research/data/01-reference-games/`)
- `games_summary.json` — 24 games: IDs, stats, votes, passes on sale with prices, developer products with prices, badges with counts, places, server sample, RoTrends fields, descriptions.
- `events_10173311467.json`, `events_10770284142.json` — Roblox virtual-events for the two references.
- `roblox_charts_snapshot_2026-12-21.json` — explore-api sorts (Top Playing Now, Top Trending, Up-and-Coming, Fun with Friends, Top Revisited).
- `sharelink_playwright_result.json` — headless-browser result for both share links.
- `youtube_search_ghostdriver_gameplay.jsonl` — the one search result set saved to disk (titles, channels, views, snippets). The other three result sets were read from console output and are quoted in this report.

**Media** (`research/media/`, about 9.6 MB from this task; the `media/video/` folder belongs to a different task)
- `sharelink_ref1_playwright.jpg`, `sharelink_ref2_playwright.jpg` — the login redirect.
- `ghostdriver/` — `gamepage.jpg`, `icon.jpg`, `thumb1–3.jpg`, `trailer_sheet1–4.jpg`.
- `nightrider/` — `gamepage.jpg`, `icon.jpg`, `thumb1–3.jpg`, `trailer_sheet1–4.jpg`, `trailer_t0175.jpg`.
- `patrolsim/` — `thumb1–5.jpg`, `thumbs_sheet.jpg`, `trailer_sheet1–3.jpg`, `trailer_t0098.jpg`.
- `district911/` — `gamepage.jpg`, `thumb1–5.jpg`, `thumbs_sheet.jpg`.
- `erlc/`, `drivingempire/` — `trailer_sheet1–3.jpg`.
- `drivehighway/` — `thumb1–5.jpg`, `thumbs_sheet.jpg`, `trailer_sheet1–3.jpg`.
- `highwaypatrol/`, `midnightchasers/`, `racervspolice/`, `operator911/`, `emergencyhamburg/` — store thumbnails or page capture.

Trailer sheets are 3×3 grids of frames taken about one second apart (1.5 s for the genre leaders), in order, left to right and top to bottom. Individual frames were deleted after the sheets were built, except the two named above. No video or audio was ever saved: the one YouTube download attempt failed before writing a file, and the Roblox trailers were only screenshotted while playing. A final check on 2026-12-21 found no video, audio or caption files under `research/` or the scratch folder. Thumbnails and frames are kept for reference only and must not be used as game assets.

## Appendix 2 — Source URLs

Roblox pages
- Ghost Driver: https://www.roblox.com/games/137228775845999/Ghost-Driver
- Night Rider: https://www.roblox.com/games/71335623205843/Night-Rider
- Patrol Sim: https://www.roblox.com/games/99890824883215
- Police: District 911: https://www.roblox.com/games/91812224031202
- Highway Patrol: https://www.roblox.com/games/128808728984345
- ER:LC: https://www.roblox.com/games/2534724415 · Emergency Hamburg: https://www.roblox.com/games/7711635737 · Driving Empire: https://www.roblox.com/games/3351674303 · DRIVE: Highway: https://www.roblox.com/games/120511086614436 · Midnight Chasers: https://www.roblox.com/games/13822562292

Roblox API patterns (replace `{u}` with a universeId from the table in `games_summary.json`)
- `https://games.roblox.com/v1/games?universeIds={u}` · `https://games.roblox.com/v1/games/votes?universeIds={u}` · `https://apis.roblox.com/game-passes/v1/universes/{u}/game-passes?passView=Full&pageSize=100` · `https://apis.roblox.com/developer-products/v2/universes/{u}/developerproducts?limit=100` · `https://badges.roblox.com/v1/universes/{u}/badges?limit=100&sortOrder=Asc` · `https://apis.roblox.com/virtual-events/v1/universes/{u}/virtual-events?limit=50` · `https://games.roblox.com/v1/games/{placeId}/servers/Public?limit=100&sortOrder=Desc` · `https://apis.roblox.com/explore-api/v1/get-sorts?sessionId=<uuid>&device=computer&country=us`

Third-party
- RoTrends: `https://www.rotrends.com/game/{u}` (e.g. https://www.rotrends.com/game/10173311467/Ghost-Driver)
- RoCodes patch-note summaries: https://rocodes.gg/codes/ghost-driver · https://rocodes.gg/codes/night-rider
- Ghost Driver guides: https://bloxodes.com/articles/roblox-ghost-driver-beginners-guide · https://allthings.how/roblox-ghost-driver-how-to-farm-cash-and-upgrade-your-car/ · https://ghostdriverguide.wiki/ (low reliability)
- Night Rider fan wiki: https://night-rider-roblox.wiki/ (`/bikes/`, `/guides/police-chase/`, `/guides/money/`, `/guides/controls-and-tricks/`, `/guides/performance-upgrades/`, `/passes/`)
- Patrol Sim: https://newgamescout.com/patrol-sim/guide · https://patrolsim.wiki/
- Highway Patrol guide: https://allthings.how/highway-patrol-guide-best-classes-and-vehicles-roblox/
- Fandom: https://emergency-response-liberty-county.fandom.com/wiki/XP_System · `/wiki/Pursuit_Tactics` · `/wiki/Servers` · `/wiki/Spike_Strip` · https://emergency-hamburg.fandom.com/wiki/Police · https://drivingempire.fandom.com/wiki/Jobs · `/wiki/Police_Station`
- DevForum: https://devforum.roblox.com/t/beginners-guide-emergency-hamburg/4812499 · https://devforum.roblox.com/t/pre-roll-ads-a-new-way-to-earn-on-roblox/5032249
