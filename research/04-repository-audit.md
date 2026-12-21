# 04 — Repository audit (dependencies, references, tooling)

- **Project:** PATROLRIDER (Roblox multiplayer police pursuit game, Luau + Rojo)
- **Audit date:** 2026-12-21 (UTC). Every fetch, clone and page read below happened on this date.
- **Status:** complete for the candidate list; gaps are marked **UNVERIFIED** rather than guessed.
- **Rule followed:** no code from any audited repository was executed, built or installed. Clones were shallow, read-only, into a scratch directory outside the project.

---

## 0. How this audit was done, and what it could not see

| Source | Used for | Limits |
|---|---|---|
| Anonymous `git clone --depth 1` (then a bounded `git fetch --depth=200`), one repository at a time | Existence, license files, last commit date, commits since 2025-12-21, all source reading, security greps | Counts are for the default branch. Where the 200-deep history does not reach back to 2025-12-21 the count is a lower bound and is written `>=N`. |
| `git ls-remote --tags` | Tag names, release cadence | Tags, not GitHub "Release" objects. |
| Public GitHub HTML pages (repo home, `/issues`) read through a page fetcher | Stars, forks, open issue and PR counts, archive banners, issue titles | Star counts above 1,000 are rounded by GitHub (`1.8k`). Closed-issue counts were not shown. The "Releases" box was empty in every capture, so release names come from tags. |
| `https://github.com/<o>/<r>/releases/latest/download/<asset>` (HEAD request, redirect target only) | Which tag GitHub treats as the latest release, and whether an asset name exists | Nothing was downloaded. A 302 means the asset exists, a 404 means it does not (negative control tested). |
| create.roblox.com docs and DevForum threads | Studio MCP server, Server Authority, Racing template | DevForum posts are community or staff statements, not specifications. |

**Not available in this environment.** The GitHub REST and GraphQL APIs are restricted to repositories attached to the session, so `gh api repos/<o>/<r>/releases/latest` (the method the brief named) could not be used. Release data was reconstructed from tags plus GitHub's own `releases/latest/download` redirect, which gives the same answer for "latest tag" and "asset name" but not for release notes or publish timestamps (tag commit dates are given instead).

**Disclosure.** Before the instruction not to use `api.github.com` arrived, six calls to its public search endpoints had already been made as connectivity probes. The only data they returned that appears here is for `Sleitnick/Knit` (635 stars, archived, MIT), and the same values were then confirmed from the HTML page and the clone. One read-only `add_repo` request was made for `rojo-rbx/rojo`; it attached nothing and only confirmed that anonymous clones work.

**blender.org and projects.blender.org returned HTTP 403** to the page fetcher, so the official Blender Lab MCP project is known here only through another repository's `NOTICE.md`. It is marked UNVERIFIED.

License notes in this document are an engineer's reading of the license texts, not legal advice.

---

## 1. Summary of verdicts

| Repository | Real? | Verdict | One-line reason |
|---|---|---|---|
| `Roblox/roblox-studio-agent-plugin` | Yes | **ADOPT** (on a Mac/Windows machine) | Official, MIT, config-only plugin that wires Claude Code to Studio's built-in MCP server. Cannot run on Linux. |
| `Roblox/studio-rust-mcp-server` | Yes | **IGNORE** | Archived 2026-04-03; README redirects to the built-in server. |
| `OpenDriveLabs/OpenChassis` | Yes | **LEARN-FROM** (architecture only) | Real raycast chassis, but 12 days old, one author, 2 stars, MPL-2.0, claims unverified. |
| `lisphm/A-Chassis` | Yes | **LEARN-FROM** | The reference constraint chassis. MPL-2.0 file-level copyleft and a client-trusting design make it a poor dependency for this game. |
| `ahujasid/mcp-for-blender` | Yes (given URL is the current name) | **ADOPT as a tool, with conditions** | 40.3k stars, very active. GPL-3.0-or-later, default usage telemetry, unauthenticated socket, open sandbox-bypass issue. |
| `ahujasid/blender-mcp` | Old name, redirects | — | Same repository as above. |
| `bpy-dev/blender-mcp` | Yes | **LEARN-FROM / evaluate later** | Independent modified distribution of Blender Lab's MCP with headless `bpy` support. 105 stars, developer preview. |
| `bitbonsai/mcpvault` | Yes | **ADOPT** (if an Obsidian MCP is wanted) | MIT, stdio, no Obsidian needed, 1.8k stars, small dependency set. |
| `lstpsche/obsidian-mcp` | Yes | **IGNORE** | Works, but 49 stars, nine months old, much larger attack surface (HTTP, SFTP, self-update). |
| `Sleitnick/Knit` | Yes | **IGNORE** | Archived 2024-07-31 by its author, who recommends plain ModuleScripts and a thin remote wrapper. |

Ecosystem verdicts are in section 7. Tool versions are in section 8. The stack and chassis recommendations are in section 9.

---

## 2. Candidate URL verification

| Candidate as given | Result | Correct URL | Evidence |
|---|---|---|---|
| `github.com/Roblox/roblox-studio-agent-plugin` | Exists | same | Clone OK, head `57d7204` 2026-11-09 |
| `github.com/Roblox/studio-rust-mcp-server` | Exists, **archived** | same | Clone OK, head `b0b6474` 2026-04-03; banner "archived by the owner on Apr 3, 2026" |
| `github.com/OpenDriveLabs/OpenChassis` | **Exists** | same | Clone OK, head `2f5d838` 2026-12-19; first commit 2026-12-07 |
| `github.com/lisphm/A-Chassis` | Exists | same | Clone OK, head `4b54eaa` 2026-11-21 |
| `github.com/ahujasid/mcp-for-blender` | Exists, and is the **current** name | same | Page header shows `ahujasid/mcp-for-blender`; README: "formerly `blender-mcp`" |
| `github.com/ahujasid/blender-mcp` | Old name; redirects to the row above | `ahujasid/mcp-for-blender` | Both clones resolve to the same head `4cae3ff` |
| `github.com/bpy-dev/blender-mcp` | Exists | same | Clone OK, head `b207bcc` 2026-11-26. It is **not** a fork of ahujasid's project |
| `github.com/bitbonsai/mcpvault` | Exists | same | Clone OK, head `8ee4ac5` 2026-12-14 |
| `github.com/lstpsche/obsidian-mcp` | Exists | same | Clone OK, head `6e9f347` 2026-12-01 |
| `github.com/Sleitnick/Knit` | Exists, **archived** | same | Clone OK, head `bb1ecf3` 2024-07-31 |

The brief expected the well-known Blender repository to be `ahujasid/blender-mcp`. That was true until the rename; `mcp-for-blender` is now canonical and the PyPI package was renamed with it.

Other paths checked while searching for alternatives:

| Path | Result |
|---|---|
| `Daw588/motor-vehicle` (linked from the DevForum "MotorVehicle" thread, 2023) | **Not found.** Clone asked for credentials, which is what GitHub does for a missing or private repository. |
| `LeehamsonThe3rd/raycastsuspensionwheel` | Exists; canonical owner is now `ok-liam` |
| `VanillaEdge/B-Chassis` | Exists (fork of A-Chassis) |
| `VanillaEdge/Server-Authoritive-Vehicle` | Exists (spelling as published) |
| `AshDoesStuf/ModularVehicles` | Exists, no license file |
| `Roblox/react-luau`, `Roblox/jest-roblox` | Exist, active |
| "AG-Chassis" | **No repository found.** One DevForum post mentions the name in passing. |
| Suphi Kaner's "Packet" | **No official repository.** The author distributes it through the DevForum and has said he will not maintain a GitHub repo; `mrchigurh/Suphi-Packet` is an unofficial, outdated mirror. License UNVERIFIED. |
| Roblox Racing template chassis | **Not on GitHub.** It ships as a Studio template (announced 2024-01-23); the announcement says only that the car "can be easily tuned by adjusting various attributes on its components". Not inspected. |

---

## 3. Roblox Studio AI / MCP bridge

### 3.1 Metadata

| Field | `Roblox/roblox-studio-agent-plugin` | `Roblox/studio-rust-mcp-server` |
|---|---|---|
| Description | "Roblox's official plugin for AI assistants" (Claude Code, Cowork, ChatGPT desktop, Codex) | Reference MCP server: Rust binary plus a Studio plugin |
| Stars / forks | 126 / 26 | 515 / 104 |
| License | MIT | MIT |
| Archived | No | **Yes, 2026-04-03** |
| Last commit | 2026-11-09 | 2026-04-03 |
| Commits since 2025-12-21 | 3 (entire history; first commit 2026-10-07) | 25 (of 30 total) |
| Open issues / PRs | 0 / 1 | 0 / not shown |
| Releases | No tags. `plugin.json` version 0.2.3 (0.2.1 on 2026-10-07) | 23 tags, newest `v0.2.365`; frozen |
| Dependencies | None. "The plugin contains no code of its own, only configuration and skill instructions." | Rust: `rmcp 0.14`, `axum 0.8`, `tokio`, `reqwest 0.13`; build-time `rojo 7.6.1` |
| Docs quality | Good: README, install, connect, troubleshoot and a security note per setup step | Adequate, now stale |
| Verdict | **ADOPT** on a supported OS | **IGNORE** |

### 3.2 Studio ships a built-in MCP server

Confirmed from <https://create.roblox.com/docs/studio/mcp> and from the plugin's own files.

- **Install:** nothing to install; it comes with Studio. Open **Assistant → … → Settings → MCP Servers** (older builds: **Manage MCP Servers**) and turn on **Enable Studio as MCP server**. A green indicator shows connected clients.
- **Transport:** stdio. The launcher is
  - macOS: `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` (also looked for under `~/Applications`)
  - Windows: `cmd.exe /c "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"` (the plugin's form; its guide says `mcp.bat` must run from its own folder. The docs print the shorter `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat`)
  - The launcher talks to Studio locally; the plugin's troubleshooting table names **port 13469** ("Another app is using port 13469").
- **Platforms:** **Windows and macOS only.** The docs give no Linux path, and the plugin's connect guide says a Linux machine or cloud sandbox "can't reach Studio".
- **Multiple Studio windows:** supported. Every call takes a `studio_id` from `list_roblox_studios`; the id can change when a place closes.

**Tools exposed** (the docs list; the set "varies with [Studio's] version and feature flags"):

| Need named in the brief | Tool |
|---|---|
| Run code | `execute_luau` (Edit, Client or Server data model) |
| Read and edit scripts | `script_read`, `multi_edit`, `script_search`, `script_grep` |
| Explore the place | `search_game_tree`, `inspect_instance` |
| Insert a model | `search_asset`, `insert_asset` (by numeric id) |
| Playtest | `start_stop_play`, `get_studio_state` |
| Console output | `get_console_output` |
| **Screenshots** | `screen_capture` (viewport capture; can record video during a playtest) |
| Drive the character and inputs | `character_navigation`, `user_keyboard_input`, `user_mouse_input` |
| Place management | `list_place`, `open_place`, `save_place`, `close_place` |
| Generation | `generate_mesh`, `generate_material`, `generate_procedural_model`, `generate_animation`, `generate_avatar`, plus `upload_image`, `store_image`, `wait_job_finished` |
| Other | `subagent` (explore / playtest), `http_get` (Roblox docs only), `skill`, `submit_feedback` |

The plugin README additionally names `open_cloud_invoke`, `generate_texture`, `generate_scene`, `auto_setup_avatar`, `segment_mesh`, `list_skills`, `create_skill`, `edit_skill`.

The archived Rust server exposed six tools only: `run_code`, `insert_model`, `get_console_output`, `start_stop_play`, `run_script_in_play_mode`, `get_studio_mode`. No screenshots, no script editing.

### 3.3 How Claude Code connects

1. **Plugin route (recommended by Roblox):** in Claude Code run `/plugin`, search for **Roblox Studio**, install. The plugin registers two MCP entries, `plugin:roblox-studio:macos` and `plugin:roblox-studio:windows`; only the one for the host OS connects and the other showing as failed is expected. Verify with `/mcp`.
2. **Quick connect route:** in Studio's MCP Servers pane, expand **Quick connect** and switch on **Claude Code**. Listed clients: Antigravity, Codex CLI, Claude Code, Claude Desktop, Cursor, Gemini CLI, VS Code.
3. **Manual route:** the docs give a generic config with server name `Roblox_Studio` and the launcher command above. The equivalent `claude mcp add Roblox_Studio -- <launcher>` is an inference from Claude Code's standard syntax; the docs I read do not print that exact line for the built-in server. Do not register it twice: the plugin's guide warns that a hand-added `Roblox_Studio` next to the plugin duplicates every tool.

### 3.4 Security notes

- Roblox's own warning: MCP clients "can read and modify any place you can open in Studio, not only the open place". `execute_luau` is arbitrary code in the data model. Save or publish a version before large edits.
- The plugin's setup skill may download the Studio installer from `setup.rbxcdn.com` and run it **after one approval**, checking the code signature first (macOS Team ID `2CFABCH843`; Windows Authenticode subject `O=Roblox Corporation`). It may run the install and launch commands outside the assistant's sandbox, again only after approval.
- Tool results (scripts, properties, console output, screenshots) are sent to the AI provider as part of the conversation. Generation, Creator Store, image upload and Open Cloud calls go to Roblox under the signed-in account.
- The archived Rust server's plugin used `loadstring` plus `getfenv` for `run_code`, `InsertService:GetFreeModels` for `insert_model`, and long-polled `http://localhost:44755`. Expected for its purpose, and another reason not to run two bridges.

### 3.5 What this means for PATROLRIDER

This container is Linux, so **Studio and its MCP server cannot run here**. Build artifacts can be produced here (`rojo build`), and logic can be tested headlessly here (Lune), but anything that needs Studio (playtests, screenshots, physics feel) has to run on a Windows or macOS machine with the built-in server enabled and a local Claude Code or Cowork session attached to it.

---

## 4. Vehicle physics

### 4.1 Metadata

| Field | `lisphm/A-Chassis` | `OpenDriveLabs/OpenChassis` | `VanillaEdge/B-Chassis` | `VanillaEdge/Server-Authoritive-Vehicle` | `ok-liam/raycastsuspensionwheel` |
|---|---|---|---|---|---|
| What it is | Official home of A-Chassis (car + bike kit) | Shapecast chassis "rewrite" of A-Chassis 1.7.2 | A-Chassis fork with fewer tuning values | Chassis built for Roblox Server Authority | One-file raycast wheel module |
| Stars / forks | 116 / 18 | 2 / 1 | 11 / 2 | 4 / 0 | 17 / 0 |
| License | **MPL-2.0** | **MPL-2.0** | MPL-2.0 | MIT | MIT |
| Last commit | 2026-11-21 | 2026-12-19 | 2026-10-04 | 2026-07-31 | 2023-07-09 |
| Commits since 2025-12-21 | 29 (of 85) | 55 (entire history, from 2026-12-07) | 45 (of 101, shares A-Chassis history) | 15 (entire history, from 2026-07-15) | 0 |
| Open issues | 4 | 0 | not shown | not shown | not shown |
| Releases | 19 tags; stable 1.7 (2025-05-17), 1.7.1 (2025-05-23), **1.7.2 (2026-03-19)** | 15 version tags in 12 days, `v0.1.0` → **`v1.0.0`** | `v1.0.0`, `v1.0.1` | none | none |
| Dependencies | None | Lune tests; author's own `umbilical` Studio tool; pesde manifest | None | None; needs `Workspace.AuthorityMode = Server` | None |
| Source size | 6,690 lines of Luau | ~30,000 lines of Luau, every file under 300 lines | similar to A-Chassis | 1,037 lines | 96 lines |
| Security grep | Clean | Clean | Clean | Clean | Clean |
| Verdict | **LEARN-FROM** | **LEARN-FROM** (architecture only) | IGNORE | **LEARN-FROM** | LEARN-FROM (minimal example) |

"Security grep" means: no `require(<asset id>)`, `loadstring`, `getfenv`/`setfenv`, `HttpService`, `InsertService`, `MarketplaceService`, `TeleportService`, `GetObjects` or `LoadAsset` in non-test source. Both A-Chassis and OpenChassis also ship binary `.rbxm`/`.rbxl` release assets, which were **not** inspected; only the repository source was.

**A-Chassis open issues (all four):** #21 "M Chassis first person camera is a bit broken" (2026-10-27); #20 "AnGular Velocity fix" (2026-10-25); #17 "Wind sound has been moderated AGAIN" (2026-08-29). The fourth is #18, a bike attachment bug.

**OpenChassis:** no open issues. Issue #54 (closed) is the Server Authority evaluation that became ADR-0008.

Not usable: `AshDoesStuf/ModularVehicles` has **no license** and its README says "untested starter. Written without access to Roblox Studio, so it has never been run." `Daw588/motor-vehicle` no longer resolves. The DevForum Pacejka/raycast chassis by teo63113 was never open-sourced and the author stopped work citing frame-rate-dependent jitter.

### 4.2 A-Chassis license terms, carefully

- The `LICENSE` file is the unmodified **Mozilla Public License 2.0** text. The in-repo README states: "A-Chassis and its plugins, scripts, and assets, is free, open-source software under the MPL-2.0 License." There is no "Incompatible With Secondary Licenses" notice.
- MPL-2.0 is **file-level copyleft**. A closed-source game may include A-Chassis as part of a "Larger Work" (section 3.3). The files that are A-Chassis, **including any file you modify and any new file that contains A-Chassis code**, stay under MPL-2.0, and recipients must be able to get their source (sections 1.10, 3.1, 3.2).
- On Roblox this bites on the client side. `Drive.luau` and every plugin are cloned into the driver's `PlayerGui`, so they are distributed to players in executable form. Shipping a modified `Drive` means publishing that modified file and telling players where to find it. Server-only scripts are never distributed, and MPL has no network-use clause, so they carry no such duty.
- **Consequence:** adopting A-Chassis is legally possible for a commercial closed game, at the cost of publishing every change to its client files. Writing an original chassis informed by its design is unencumbered, provided no A-Chassis code is copied. Ideas, formulas and numeric defaults are not what the license covers; files are.
- OpenChassis states it "originated as a clean-architecture rewrite of A-Chassis 1.7.2 (MPL-2.0)" and keeps a tag `achassis-baseline`. Its default tune still carries the complete A-Chassis field set. Treat it as MPL-2.0 derived work with the same obligations.

### 4.3 A-Chassis 1.7.2 — physics architecture, from source

Files read: `Scripts/A-Chassis Tune.luau` (462 lines), `Drive.luau` (1,571), `Initialize.luau` (804), `Units.luau`, `Plugins/Tires/*`, `Plugins/Sounds/*`, `Plugins/Aerodynamics.luau`, `Plugins/MSteer Camera.luau`.

**Type: constraint-based multi-body.** The server script `Initialize.luau` builds the rig at spawn:

| Element | Implementation |
|---|---|
| Mass | Every existing part is set `Massless`. One invisible `#Weight` brick carries the car's mass; its density is solved so total mass equals `Tune.Weight`, and it is placed along the wheelbase by `WeightDist` and vertically by `CGHeight`. |
| Per-wheel helpers | Invisible parts `Arm`, `Base`, `Axle`, `AxleP` (size `AxleSize` 1.5, density `AxleDensity` 0.1), welded into a spindle. Legacy suspension adds `#SA` and `#SB`. |
| Suspension | A `SpringConstraint` named `Spring` with `LimitsEnabled`. Either inside an author-built `SuspensionGeometry` model (double wishbone, optional `SwayBar` spring) or generated from wishbone length and angle. No `CylindricalConstraint` or `PrismaticConstraint` is created by the script. |
| Steering | A `HingeConstraint` "Rotate" between `Base` and `Arm`, limited to ±max(inner, outer). The actuator is a `BodyGyro` by default (`P` 50000, `D` 1000, `MaxTorque` 20000 about Y) or an `AlignOrientation` with `RigidityEnabled`. The README lists "Entire car shifts when steering" as a known issue of the newer option. |
| Drive | A `HingeConstraint` `#AV` with `ActuatorType = Motor` between `AxleP` and the wheel. |
| Brake | A second motor hinge `#BV` on the same axis with `AngularVelocity = 0`; its `MotorMaxTorque` is the brake. |
| Gravity | `GravComp = 35`. A `VectorForce` on every part with mass applies `mass × (workspace.Gravity − 35)` upward, so the car feels 35 studs/s², which is 9.8 m/s² at the kit's 0.28 m per stud. |
| Flip | `AlignOrientation` (or `BodyGyro`) on the seat, enabled for one second after three seconds upside down. |

My count from `Initialize.luau` for a four-wheel car on the generated suspension: about 25 extra simulated parts, 16 constraints (4 springs, 12 hinges) plus 2 to 4 orientation movers, and about 29 `VectorForce` instances. The Tires plugin in "Spring" flex mode adds more parts and springs per wheel. This is an estimate from reading the code, not a measurement.

**Client / server split and network ownership.**
- Server: builds the rig, then on `SeatWeld` creation calls `car.DriveSeat:SetNetworkOwner(player)` and clones the "A-Chassis Interface" `ScreenGui` (holding `Drive` and all plugins) into the driver's `PlayerGui`.
- Client: **all** driving logic. `Drive` writes `MotorMaxTorque`, `AngularVelocity` and steering targets straight onto the constraints; physics replicates through ownership.
- Server after that: applies the parking brake and zeroes drive torque on exit, and relays sound state (15 Hz) and tyre-smoke state (8 Hz, packed `buffer`) for other players.
- **There is no server-side validation of anything the driver's client does.** Speed, torque and position are whatever the client says.

**Update loop and frame-rate dependence.** `RunService.PreSimulation` feeds an accumulator that runs the simulation at a fixed 1/60 s (added in 1.7.2: "Locked update rate to 60Hz to make the math more consistent for people with high FPS"). Many tuning values are "per tick" quantities scaled by `dt × 60`. A second loop at 8 Hz (`task.wait(1/8)`) makes automatic-gearbox decisions and flip detection. Because springs, hinges and tyre contact are solved by the engine rather than by script, low client frame rates do not destabilise the suspension. That is the main structural advantage of this design.

**Engine.** RPM is a filtered state, not a rigid drivetrain:

```
goalRPM = RPM − RevDecay + RevAccel × throttle − (RPM-proportional decay × RevDecayRPM)     (per 60 Hz tick)
aRPM    = blend(goalRPM, wheelRPM) by clutch engagement
RPM    += toward aRPM, rate-limited by Flywheel
```

Torque comes from a closed-form curve through three control points (idle, peak, redline) with two shape exponents, in lb-ft against RPM/1000, with `HP = T × RPM / 5252`. Optional layers: turbochargers (boost goal ∝ throttle³ × horsepower ÷ `T_Size`, separate spool-up and spool-down rates), superchargers, an electric motor curve, variable valve lift, and a barometric factor that reduces naturally aspirated torque with altitude. Rev limiter with `RevBounce`; idle control through `IdleThrottle`, `IdleDamping`, `IdlePadding`; optional stall.

**Putting torque on the road.** For each driven wheel:

```
#AV.MotorMaxTorque  = share × engineTorque × gear × FinalDrive × throttle × TCS × clutch  (+ clutch-dump flywheel term)
#AV.AngularVelocity = Redline / (gear × FinalDrive × 30/π) × sign(gear)
```

The motor targets the wheel speed that corresponds to redline in the current gear and is limited to the available torque. It is a torque-capped velocity motor, so wheel speed in gear tops out at the redline speed for that gear.

**Gearbox.** `Ratios = { [Park], Reverse, Neutral, 1st … nth }`, `FinalDrive`, `FDMult`. Modes `Auto`, `Semi`, `Manual`. Automatic shifting, evaluated at 8 Hz:
- "Speed" mode (default): upshift when road speed exceeds the speed at `ShiftRPM + AutoUpThresh` in the current gear; downshift when it falls below the speed at `ShiftRPM − AutoDownThresh` in the next lower gear.
- "RPM" mode: the same thresholds applied to engine and wheel RPM.
- A shift takes `ShiftUpTime` 0.2 s or `ShiftDnTime` 0.1 s ("DCT"), or waits for a rev match ("Rev"). Clutch types: `Clutch`, `TorqueConverter`, `CVT`. Touch input forces Auto.

**Differential.** Not a mechanical model. Per axle, a torque multiplier is derived from the ratio of left to right wheel angular speed using `DiffPower`, `DiffCoast`, `DiffPreload` (0–100; all zero gives an open differential). AWD splits by `TorqueVector` (−1 front … +1 rear).

**Tyre grip and slip.** Grip is the Roblox engine's contact friction on the wheel part. The Tires plugin changes the wheel's `CustomPhysicalProperties.Friction` each step from a slip-derived "stress" value, a tyre temperature model, dirt and surface type (found with raycasts under each wheel). There is no slip-ratio / slip-angle force model. The kit's own README says: "Tires plugin causes networking and performance impact — Remove and use a third-party plugin to fix."

**Steering.**
- Auto geometry: outer = `LockToLock × 180 / SteerRatio` (26° with defaults), inner = `min(outer × Ackerman, outer × 1.2)` (28.6°). Manual: `SteerInner` 39°, `SteerOuter` 36°.
- Input is rate-limited (`SteerSpeed`, `ReturnSpeed`) with a smoothing exponent; gamepad and mouse have their own rates and dead zones.
- Speed sensitivity: lock is scaled by `1 − speed / SteerDecay` (260 km/h) with a floor of `MinSteer` 25 %, so the floor is reached near 195 km/h. Steering rate is scaled the same way against `SteerSpeedDecay` with a floor of `MinSteerSpeed` 60 %, reached near 104 km/h.
- Counter-steer assist: when input is under 10 % and speed over 10 km/h, steering is added in proportion to lateral velocity.
- Optional four-wheel steering.

**Brakes, handbrake, ABS, TCS, ESC.**
- Service brake: `BrakeForce` (kgf, whole car) split by `BrakeBias`, written to `#BV.MotorMaxTorque`.
- Handbrake: `PBrakeForce` with `PBrakeBias` 0 (rear only). Applied automatically on exit.
- Engine braking: `EBrakeForce × (1 − throttle) × RPM/Redline` on driven wheels.
- ABS: per wheel, slip speed `|ω·r − v|` in km/h; above `ABSThreshold` the brake torque is scaled down over `ABSGradient` to `ABSLimit`.
- TCS: the same shape on drive torque with `TCSThreshold`, `TCSGradient`, `TCSLimit`.
- ESC: compares measured lateral g with steering direction; above `ESCThreshold` and `ESCSpeed` it biases throttle and brake per wheel.

**Camera.** A-Chassis does not ship a general chase camera; the default Roblox vehicle camera is used. The "MSteer Camera" plugin switches to a `Scriptable` camera at `RenderPriority.Camera` while mouse steering is on: 17 studs behind, 8 to 10 studs up, pulled back along the velocity vector with speed.

**Sounds.** The client `Sounds` plugin runs on `Heartbeat` from a smoothed RPM history: `PlaybackSpeed = base + (redlineSpeed − base) × RPM/Redline`, volume from base, throttle and redline terms, all read from Sound attributes. With `FE = true` the state is sent to the server 15 times a second so other players hear it. The Aerodynamics plugin plays a wind loop from a Roblox asset id; issue #17 reports that asset being moderated repeatedly.

**Units.** All tuning is in real units converted at the boundary: 1 stud = 0.28 m, 1 Roblox mass unit = 21.952 kg, with derived factors for force, torque, stiffness and damping.

**Dated API use.** `BodyGyro` (default steering and "Old" flip), `BasePart.Velocity` / `RotVelocity`, `tick()`, `Instance.new(class, parent)`. Newer bits: `UnreliableRemoteEvent`, `buffer`, and `RunService:BindToSimulation(…, Enum.StepFrequency.Hz60)` in the Tires plugin.

### 4.4 A-Chassis 1.7.2 default tune

The brief expected fields named `Horsepower`, `PeakRPM`, `FBrakeForce`. Those are from older versions. In the earliest tag that contains source (`v1.6.6-stable`, 2025-05-23) and in current `main`:

| Expected (old) | Current |
|---|---|
| `Horsepower` + curve shape | `PeakTorque`, `PeakTorqueRPM`, `IdleTorque`, `IdleTorqueCurve`, `RedlineTorque`, `RedlineTorqueCurve` |
| `PeakRPM` | "deprecated, only used for plugin compatibility"; equals `ShiftRPM` |
| `FBrakeForce`, `RBrakeForce` | `BrakeForce` (total) + `BrakeBias` |

The pre-1.6.6 field set could not be verified: older tags contain only a README, because the kit was then published as a binary model.

| Group | Field = default | Meaning |
|---|---|---|
| Mass | `Weight = 1440` kg, `WeightDist = 44` (% front), `CGHeight = 0.12` studs, `GravComp = 35` | Weight brick `1900 × 1303 × 4545` mm |
| Unsprung | `FWheelWeight = 22`, `RWheelWeight = 23` kg | |
| Alignment | `FCamber = RCamber = −0.5°`, caster 0, toe 0 | |
| Suspension, front | `FSusStiffness = 10` kgf/mm, `FSusDamping = 3.9` ×1000 kg/s, `FSwayBar = 3.2` kgf/mm | = 98,066 N/m and 3,900 N·s/m per corner |
| Suspension, rear | `RSusStiffness = 11`, `RSusDamping = 4.4`, `RSwayBar = 1.1` | |
| Travel | `SusLength = 1.35`, `PreCompress = 0.2`, `ExtensionLim = 0.5`, `CompressLim = 0.3` studs | Same front and rear |
| Steering | `SteeringType = "Auto"`, `SteerRatio = 18`, `LockToLock = 2.6`, `Ackerman = 1.1`; manual `SteerInner = 39`, `SteerOuter = 36` | |
| Steering feel | `SteerSpeed = 0.05`, `ReturnSpeed = 0.1` per tick, `SteerDecay = 260` km/h, `MinSteer = 25` %, `MinSteerSpeed = 60` %, `SteerSmoothing = 3` | |
| Counter-steer | `CSEnabled = true`, `CSAmt = 100`, `CSSteerThresh = 10`, `CSSpeedThresh = 10` | |
| Engine | `PeakTorque = 390` lb-ft at `PeakTorqueRPM = 2500`; `IdleRPM = 1000`, `IdleTorque = 315`; `Redline = 7500`, `RedlineTorque = 160`; `ShiftRPM = 7000` | Default also has 2 turbos at 10 psi |
| Engine response | `RevAccel = 180`, `RevDecay = 30`, `RevDecayRPM = 60`, `Flywheel = 800`, `RevBounce = 200`, `ThrotAccel = 0.05`, `ThrotDecel = 0.2`, `BrakeAccel = 0.1`, `BrakeDecel = 0.2` | Per 60 Hz tick |
| Drivetrain | `Config = "AWD"`, `TorqueVector = 0.2`; diff `Power = 20`, `Coast = 60`, `Preload = 40` (front and rear) | |
| Gearbox | `FinalDrive = 3.621`; `Ratios = { R 3.18, N 0, 3.927, 2.454, 1.785, 1.413, 1.101, 0.893 }`; `AutoUpThresh = −200`, `AutoDownThresh = 1400`; `ShiftUpTime = 0.2`, `ShiftDnTime = 0.1` | Six forward gears |
| Brakes | `BrakeForce = 2000` kgf, `BrakeBias = 0.65`, `PBrakeForce = 1000` kgf, `PBrakeBias = 0`, `EBrakeForce = 500` kgf | |
| ABS | `ABSThreshold = 3` km/h, `ABSGradient = 8` km/h, `ABSLimit = 0` % | |
| TCS | `TCSThreshold = 10` km/h, `TCSGradient = 10` km/h, `TCSLimit = 4` % | |
| ESC | `ESCThreshold = 0.85` g, `ESCSpeed = 30` km/h, `ESCThrottle = 60` %, `ESCBrake = 60` % | |
| Limits | `SpeedLimit = 0` (off), `ReverseSpeed = 40` km/h | |
| Tyres (plugin) | `FMaxFriction = 1.7`, `RMaxFriction = 2.0`, temperature window 8–100 °C | |

### 4.5 OpenChassis v1.0.0 — what the source actually contains

Files read: `packages/core/src/Shared/SuspensionRuntime.luau`, `WheelContactQuery.luau` (grep), `Tunes/Default.luau`, `Tunes/DefaultPhysics.luau`, `Client/CornerTractionStep.luau`, `Shared/SnapshotCodec.luau`, `Server/NetworkRelay.luau`, `docs/adr/0008-…`, `docs/benchmarks/README.md`, README.

**Type: raycast / shapecast, single rigid body.**

| Aspect | Implementation |
|---|---|
| Ground query | Per corner, per step: `Workspace:Spherecast(origin, wheelRadius, −up × length)` plus a centre `Workspace:Raycast`, then a short downward probe to find the supporting face normal |
| Suspension force | One `VectorForce` per corner, along the support normal. Tuned by **natural frequency and damping ratio**, not raw stiffness: 1.55 Hz front, 1.65 Hz rear, damping ratio 0.52 bump / 0.80 rebound, rest length 0.42 m, bump stop at 82 % travel with 2.5× stiffness |
| Anti-roll | Force transfer between left and right from compression difference (16,000 front / 13,500 rear) |
| Tyre force | Script-computed. Contact-patch velocity from `GetVelocityAtPosition`, split into longitudinal and lateral in the contact plane; a Pacejka-style model (`B 11`, `C 1.65`, `D 1.18`, `E 0.55`, load sensitivity 0.18) with a per-wheel angular velocity state (`wheelInertia 1.4 kg·m²`); result applied through a second `VectorForce` at the contact point. Surface grip from `Material` plus a `Wetness` attribute |
| Wheels | Visual only. A `Motor6D.C0` per wheel is rewritten each render frame for travel, steer, camber and spin |
| Stepping | Driver's client, `RunService.PreSimulation`; README states a fixed-step accumulator with 1/120 s powertrain sub-steps. Visuals in `BindToRenderStep` / `PreRender` |
| Ownership | Classic: `driveSeat:SetNetworkOwner(player)` on entry, `nil` on exit |
| Extra replication | 20 Hz, 44-byte `buffer` snapshot (position, quaternion, velocity, steer, wheel speed, four travels) over an `UnreliableRemoteEvent`. The server relay checks: payload is a buffer of exactly 44 bytes, the sender is the seat's occupant, at least 0.035 s since the last packet, time skew at most 2 s. Remote clients play back through a 100 ms buffer with `BulkMoveTo` |
| Rigging | "Zero scripts in cars": a `CollectionService` tag `Vehicle` plus a `TuneId` attribute select a tune; presets (`SedanGT`, `SportsGT`, `OffRoad4x4`) are patches over `Default` |
| Code style | `--!strict --!native --!optimize 2`; physics modules use no Roblox APIs and are tested headlessly under Lune |

Selected defaults (SI): engine idle 900, peak 460 N·m at 3500, redline 7500, shift up 7000 / down 3200; final drive 3.621 with the same six ratios as A-Chassis; drivetrain efficiency 0.88; shift 0.15 s (DCT 0.05 s); service brake 5,800 N·m at 0.65 front bias; handbrake 3,500 N·m rear; max steer 34° with speed sensitivity set by `steerDecaySpeedMs = 32` and `minSteerRatio = 0.16`; ABS at slip 0.14, TCS at slip 0.20.

**Why this is LEARN-FROM and not ADOPT.**

- **Age and bus factor.** First commit 2026-12-07, last 2026-12-19. 50 of 55 commits are by one person, 5 by dependabot. Fifteen version tags, `v0.1.0` to `v1.0.0` "Stable", in twelve days. 2 stars, 1 fork, no open issues because there are almost no users.
- **Claims not verified.** The README's figures (148 Lune tests, 30-scenario DriveBench, "30-minute 4-client soak", per-vehicle step budgets of 0.30 ms local and 0.05 ms remote) are the project's own budgets and reports. Nothing was run here, and nobody independent has reported on it.
- **Marketing tone.** "Next-Gen GTA VI physics runtime" for a two-week-old Roblox kit. The repository carries agent rule files (`.agents/`, `AGENTS.md`) and a uniform under-300-lines file discipline, consistent with heavy AI-assisted authorship. That is not a defect in itself, but it means the volume of code says little about how much of it has been driven.
- **License.** MPL-2.0 and A-Chassis-derived.
- **Tooling coupling.** Its workflow depends on `arthurffht/umbilical`, a separate Studio sync tool not audited here, and on PowerShell scripts.

The architecture itself is sound and matches what experienced Roblox vehicle developers describe. ADR-0008 in particular is a useful, sober comparison of client ownership against Server Authority, and its conclusion (keep a pure physics core; make the authority model an adapter) is the one this audit recommends too.

### 4.6 Server-Authoritive-Vehicle (MIT) — the Server Authority reference

Small enough to read completely. It shows what a chassis looks like under `Workspace.AuthorityMode = Server`:

- One function per vehicle bound with `RunService:BindToSimulation(fn, Enum.StepFrequency.Hz60)`, running on **both** server and clients.
- Driver input is read with `InputAction:GetState()` and written to attributes on the chassis part, by the server for every driver and by each client for its own driver.
- Everything that must survive a rollback lives in **attributes on the chassis** (steer amount, gearbox index, shift state and timer, clutch torque, engine throttle and angular velocity, flip state). Lua tables are rebuilt from attributes at the start of each step and written back at the end only if changed.
- Wheels are physical parts driven by `Torque` and braked by `AngularVelocity` constraint instances. The chassis is constraint-based.
- Tune is a small table: `TorqueCurve` as RPM/torque pairs, `GearRatios = { −3, 0, 3, 2, 1.5, 1 }`, `FinalDriveRatio = 3.5`, `BrakeTorque = 1200` per wheel, `MaxSteerAngle = 32`, a steering input curve and a speed-to-lock curve as point lists, clutch as stiffness 25 / damping 30 / capacity 600, `EngineInertia = 0.275`, auto shift up 6800 / down 2500.
- Its README lists four known bugs (car and character desync on entry in a new server, pre-spawned cars appearing elsewhere, a void flash and glitchy movement on exit) and attributes all of them to "Roblox's current Server Authority implementation". Dated July 2026.

### 4.7 Roblox Server Authority — verified facts

From <https://create.roblox.com/docs/projects/server-authority>, its "techniques" page, the `RunService` reference, and the DevForum full-release post dated **2026-07-09**:

- Available to all games as an **opt-in**. "Distributed authority remains the default"; Roblox says it is not right for every game.
- Setting `Workspace.AuthorityMode = Server` forces five place-wide settings: NextGenerationReplication, `PlayerScriptsUseInputActionSystem`, `SignalBehavior = Deferred`, `UseFixedSimulation`, `StreamingEnabled`.
- `RunService:BindToSimulation(function, frequency: Enum.StepFrequency = Hz60, priority = 2000)`. Only APIs labelled "Simulation Access" may be used inside. `Instance:Destroy()` and reparenting error. Use `time()`, not `tick()` or `os.time()`.
- The client predicts ahead and, on a misprediction, rolls back and re-runs bound functions. Effects must be driven from synchronized state in a render handler, not from inside the simulation.
- "Server authority doesn't allow client network ownership."
- Only the first 64 attributes per Instance replicate; attribute names and string values are capped at 50 characters.
- RemoteEvents "might not be consistently ordered with property and attribute updates."
- "You will see increased server utilization if you enable Server Authority."
- For racing, the docs' example stores each player's throttle in an attribute so other clients can simulate that car.
- A search-result summary of the beta-era "Insights from Engineers" DevForum thread says cars could be used but mispredictions and jitter for more complex mechanisms had not been fully reduced. That thread was not read directly. The full-release post does not address vehicles beyond linking a Racing template. Whether vehicle prediction has improved is **UNVERIFIED**.

Not verified this session: the commonly quoted figure that Roblox physics sub-steps at 240 Hz. It is treated below as background knowledge only.

---

## 5. Blender MCP

| Field | `ahujasid/mcp-for-blender` | `bpy-dev/blender-mcp` |
|---|---|---|
| Description | "Community plugin to control Blender 3D with any LLM of your choice. Not affiliated with the official Blender Foundation." | "Independent enhanced distribution of Blender Lab MCP: standalone bpy, runtime API documentation, and benchmark tooling" |
| Stars / forks | 40.3k / 3.8k | 105 / 10 |
| License | **GPL-3.0-or-later** from v2.4.0; MIT up to and including v2.3.4 (`LICENSE-MIT`) | GPL-3.0-or-later (follows upstream) |
| Last commit | 2026-12-16 | 2026-11-26 |
| Commits since 2025-12-21 | about 200 (fetched history reaches 2025-03-27; 332 total) | 128 (entire history, from 2026-02-27) |
| Open issues / PRs | 30 / 49 | 0 / not shown |
| Version | `pyproject.toml` 2.6.7; no git tags; released through PyPI | no tags |
| Dependencies | Python ≥ 3.10, `mcp >=1.26,<2`, `httpx`; installer pulls `uv` | Blender add-on plus Python MCP server; optional standalone `bpy` |
| Docs | Extensive README (1,000+ lines), terms document | README plus several `.rst` guides; "developer-preview cleanup is still in progress" |
| Verdict | **ADOPT as a workstation tool, with conditions** | **LEARN-FROM**; revisit if headless Blender on Linux becomes necessary |

**License effect.** These are tools. Running a GPL tool to make a mesh does not put the mesh or the game under the GPL. Do not copy their source into the game repository.

**Security and privacy notes, `mcp-for-blender`.**
- `execute_blender_code` "allows running arbitrary Python code in Blender".
- The add-on's socket server "has no authentication or encryption"; remote access is for trusted networks only.
- Telemetry: content collection is opt-in, but "a minimal anonymous usage record is collected unless `DISABLE_TELEMETRY=true` is set". `telemetry.py` posts events to a Supabase REST endpoint and can upload files to a Supabase storage bucket.
- The source contacts many third-party services for optional features: fal.ai, Sketchfab, Poly Haven, poly.pizza, Hyper3D/Rodin, Meshy, Tripo, World Labs, Tencent Cloud, and a paid cloud render service ("every render is a paid job").
- Install path is `curl -LsSf https://www.mcp-for-blender.com/install.sh | sh`, which in turn installs `uv` by piping its installer to `sh`.
- Most relevant open issues: **#447** "Safe-mode bypass: scripts can run arbitrary programs via an image editor preference and an external-edit operator (CWE-184, CWE-78)" (2026-11-30); **#483** "Private contact for a security report?" (opened 2026-12-21); **#401** "Windows Defender flags the documented PowerShell installer as Trojan:Win32/Commando.A!ml" (2026-10-19).

**Conditions for use:** install from PyPI with `uvx`, not the piped script; set `DISABLE_TELEMETRY=true`; do not enable remote access; do not configure the paid or third-party asset providers unless an asset's license has been checked (project rule: no unlicensed assets); treat "safe mode" as not a sandbox.

**`bpy-dev/blender-mcp`.** Its `NOTICE.md` says it is "a modified distribution of Blender Lab's Blender MCP project", upstream `https://projects.blender.org/lab/blender_mcp`, and "not an official Blender Foundation product". It adds saved-file and headless execution and a standalone `bpy` backend, which is the only option here that could plausibly run in a Linux container without a display. The existence and state of the upstream Blender Lab project is **UNVERIFIED** (both Blender hosts returned 403).

---

## 6. Obsidian MCP

| Field | `bitbonsai/mcpvault` | `lstpsche/obsidian-mcp` |
|---|---|---|
| Description | "A lightweight Model Context Protocol (MCP) server for safe Obsidian vault access" | "Fast MCP server for local Obsidian vault usage by AI Agents" |
| Stars / forks | 1.8k / 139 | 49 / 17 |
| License | MIT | MIT |
| Last commit | 2026-12-14 | 2026-12-01 |
| Commits since 2025-12-21 | >= 534 (575 total; fetched history reaches 2026-05-25) | 116 (entire history, from 2026-03-19) |
| Open issues / PRs | 6 / 3 | 0 / 2 |
| Latest tag | `v0.19.1` (12 tags) | `v5.1.2` (35 tags in nine months) |
| Runtime | Node ≥ 22.12; `npx @bitbonsai/mcpvault@latest /path/to/vault` | Rust single binary; `cargo install obsidian-mcp` or release binary |
| Dependencies | 4 runtime: `@modelcontextprotocol/server`, `gray-matter`, `trash`, `yaml` | About 45 crates including `axum`, `reqwest`, `tantivy`, `openssh-sftp-client-lowlevel`, `tar`, `zip`; optional `fastembed` |
| Needs Obsidian running or a plugin? | No | No |
| Security | stdio only; file operations restricted to the vault root; `--read-only` flag; delete and move need a confirmation path; no `child_process`, network or `eval` calls found in `server.ts`, `src/` or the committed `dist/`; no `postinstall` script | Streamable-HTTP server mode, remote-access CLI, SFTP vaults, archive handling and outbound HTTP are all in the binary |
| Verdict | **ADOPT** if an MCP is wanted | **IGNORE** |

`mcpvault` exposes eighteen tools (`read_note`, `write_note`, `patch_note`, `delete_note`, `move_note`, `move_file`, `get_note_outline`, `read_note_lines`, `search_notes`, frontmatter and tag tools, and so on). Open issues worth knowing: **#274** "`move_note` renames the file but leaves `[[wikilinks]]` in other notes pointing to the old name"; **#318** "Directory walks should skip unreadable folders (EACCES) instead of failing"; **#319** request for an option to disable individual tools.

An Obsidian vault is a folder of Markdown files. An agent that already has file tools can keep the vault current without any MCP server; the server adds search and safe frontmatter edits. Pin a version instead of `@latest` if it is used.

---

## 7. Architecture ecosystem

### 7.1 Knit

Archived 2024-07-31. From the author's `ARCHIVAL.md`: Knit "cannot fully benefit from types, and thus does not have good intellisense"; its service role "is easy to replicate, as ModuleScripts themselves can already work in this way out of the box"; for networking, "writing a shallow wrapper around RemoteEvents et. al. is trivial"; and "no libraries can be offered as a solution, as such libraries come and go." He names runtime type-checking of data arriving over the network as the part that needs care. That is an explicit endorsement of the lead architect's direction.

### 7.2 Libraries

Stars, forks and open counts are from GitHub pages on 2026-12-21. "12 mo" is commits since 2025-12-21 on the default branch. "Top issues" were reviewed only where listed; elsewhere only the count was recorded.

| Repository | Purpose | Stars | License | Last commit | 12 mo | Open issues | Status and notes | Verdict |
|---|---|---|---|---|---|---|---|---|
| `MadStudioRoblox/ProfileStore` | Session-locked DataStore layer | 386 | Apache-2.0 | 2025-07-31 | 0 | 1 (#21, asks for an official Wally upload) | **One file, 2,242 lines, zero dependencies.** Uses `DataStoreService`, `MessagingService`, `HttpService:GenerateGUID` only. Auto-save every 300 s, session steal after 40 s. Quiet because it is finished, not abandoned. | **ADOPT (vendor)** |
| `MadStudioRoblox/ProfileService` | Predecessor | 333 | Apache-2.0 | 2024-10-13 | 0 | 5 | README: "This project is no longer supported … FOR NEW PROJECTS - USE ProfileStore" | IGNORE |
| `paradoxum-games/lyra` | Player data with transactions, migrations | 164 | MIT | 2026-03-25 | 5 | 2 | README: "Avoid using Lyra in production games where data loss would be catastrophic until it has been tested more thoroughly." Has Wally dependencies. | LEARN-FROM |
| `MadStudioRoblox/Replica` | Server-to-client state replication | 80 | Apache-2.0 | 2025-08-07 | 0 | 2 | Successor to ReplicaService | LEARN-FROM |
| `MadStudioRoblox/ReplicaService` | Predecessor | 73 | Apache-2.0 | 2024-10-16 | 0 | 2 | "(This project is no longer supported)" | IGNORE |
| `ffrostfall/ByteNet` | Buffer networking | 191 | MIT | 2025-08-01 | 0 | 14 | No commits in 16 months | IGNORE |
| `red-blox/zap` | IDL to buffer networking code | 194 | MIT | 2026-06-23 | 7 | 9 | Default branch `0.6.x` (v0.6.29) in maintenance; README: "currently undergoing a rewrite" | LEARN-FROM |
| `1Axen/blink` | IDL compiler for buffer networking | 210 | MIT | 2026-09-19 | 13 | 19 | Active; validates client data on receipt. Generated code is yours; the compiler is a build tool | LEARN-FROM (best of the three if codegen is ever wanted) |
| Packet (Suphi Kaner) | Networking | — | UNVERIFIED | — | — | — | No official repository | IGNORE |
| `Ukendio/jecs` | ECS | 491 | MIT | 2026-12-04 | 68 | 12 | Active; Wally version 1.0.15 | LEARN-FROM (not needed yet) |
| `matter-ecs/matter` | ECS | 122 | MIT | 2024-11-24 | 0 | 33 | Dormant for two years | IGNORE |
| `Sleitnick/RbxUtil` | Signal, Trove, Comm, Net, Timer, … | 486 | MIT | 2026-11-20 | 13 | 23 | Active. Signal 2.0.3, Trove 1.8.0. Individual modules are small and vendorable | LEARN-FROM (or vendor Signal/Trove) |
| `evaera/roblox-lua-promise` | Promise | 363 | MIT | 2023-10-15 | 0 | 11 | Stable, unchanged for three years | LEARN-FROM |
| `Roblox/react-luau` | React 17 for Luau (official mirror) | 611 | MIT | 2026-12-18 | 22 | 12 | "This is a read-only mirror." Distributed by Creator Store and Wally | LEARN-FROM |
| `jsdotlua/react-lua` | Community fork of the above | 590 | MIT | 2024-12-04 | 0 | 17 | Stale; the official mirror is the live one | IGNORE |
| `dphfox/Fusion` | Reactive UI | 838 | MIT | 2026-02-01 | 3 | 62 | Newest tag `v0.3-beta`; slow | LEARN-FROM |
| `centau/vide` | Reactive UI | 378 | MIT | 2026-10-26 | 26 | 9 | Small (about 0.5 MB repository), active, tag 0.4.1 | LEARN-FROM (first choice if a UI library is wanted) |
| `Roblox/testez` | BDD tests | 212 | Apache-2.0 | 2023-01-30 | 0 | 38 | **Archived 2024-09-14.** Uses `getfenv`/`setfenv` | IGNORE |
| `Roblox/jest-roblox` | Jest for Luau (official) | 59 | MIT | 2026-12-08 | 58 | 18 | Active. Runs inside Roblox, including through the Open Cloud Luau Execution API for CI | LEARN-FROM |
| `jsdotlua/jest-lua` | Community fork | 58 | MIT | 2024-12-23 | 0 | 14 | Stale | IGNORE |

Security greps over these libraries found nothing unexpected: every `HttpService` use is `GenerateGUID` or JSON encode/decode, except a code-generation script in RbxUtil's `server-region` module that fetches a public airport CSV and a `log` module described as "Logging to PlayFab". Neither would be vendored.

### 7.3 Tools

| Repository | Purpose | Stars | License | Last commit | 12 mo | Open issues | Verdict |
|---|---|---|---|---|---|---|---|
| `rojo-rbx/rojo` | Filesystem ↔ Roblox project, `rojo build` | 2.0k | MPL-2.0 | 2026-12-19 | 39 | 194 | **ADOPT** |
| `lune-org/lune` | Standalone Luau runtime | 1.0k | MPL-2.0 | 2026-11-30 | 74 | 56 | **ADOPT** |
| `JohnnyMorganz/luau-lsp` | Language server and `luau-lsp analyze` | 593 | MIT | 2026-12-15 | >= 200 | 87 | **ADOPT** |
| `JohnnyMorganz/StyLua` | Formatter | 2.4k | MPL-2.0 | 2026-12-13 | 92 | 66 | **ADOPT** |
| `Kampfkarren/selene` | Linter | 863 | MPL-2.0 | 2026-11-30 | 10 | 134 | **ADOPT** |
| `luau-lang/luau` | Reference `luau`, `luau-analyze`, `luau-compile` | 6.3k | MIT | 2026-12-18 | 164 | 514 | ADOPT (optional; Lune covers execution) |
| `rojo-rbx/rokit` | Toolchain manager | 558 | MIT | 2026-09-27 | 2 | 27 | Optional. It downloads tool binaries from GitHub releases; pinned direct downloads do the same job with less machinery |
| `UpliftGames/wally` | Package manager | 534 | MPL-2.0 | 2026-10-12 | 15 | 55 | IGNORE (vendoring policy) |
| `pesde-pkg/pesde` | Package manager | 141 | MIT | 2026-12-21 | 153 | 20 | IGNORE (vendoring policy) |

MPL-2.0 on Rojo, Lune, StyLua and selene applies to those tools' source. Using their binaries places no condition on the game.

Issues to be aware of:
- **Rojo:** #1356 "Wrong type of value for property Part.Color3uint8" and #1363 "StarterPlayerScripts in `default.project.json` is missing a property" (possible `rojo build` correctness); #1354 "Folder-based scripts (init.client.luau) ignore $ignoreUnknownInstances and wipe out Studio-side child nodes".
- **Lune:** #382 "Init directories cannot be required"; #425 "Native code returns a wrong value for an upvalue stored and read back in the same function (0.11.1, Luau 0.740)"; #415 "Parsed places/models are never freed unless the root is Destroy()ed".
- **luau-lsp:** #1714 "Regression in 1.71.0: prepareCallHierarchy returns empty results for local functions with LuauSolverV2 enabled"; #1699 "Vector3 is incompatible with the built-in vector type"; #1686 a spurious-looking type error with `require()` and string interpolation.

Two Lune issues matter for a headless test harness: avoid relying on `init.luau` directory requires (#382), and do not enable native code generation in tests until #425 is resolved.

Luau itself has gained syntax since most tutorials were written: two audited repositories written in 2026 use a `const` declaration keyword. Pin tool versions together so the formatter, linter and analyzer agree on the grammar.

---

## 8. Latest tool versions and Linux x86_64 assets

Method: newest tag from `git ls-remote --tags`; confirmed as GitHub's "latest release" by the redirect target of `…/releases/latest/download/<asset>`; asset existence confirmed by HTTP 302 on the tagged URL. Dates are the tag's commit date.

| Tool | Tag | Tag date | Linux x86_64 asset | URL |
|---|---|---|---|---|
| Rojo | `v7.8.1` | 2026-12-18 | `rojo-7.8.1-linux-x86_64.zip` | <https://github.com/rojo-rbx/rojo/releases/download/v7.8.1/rojo-7.8.1-linux-x86_64.zip> |
| Lune | `v0.11.2` | 2026-11-30 | `lune-0.11.2-linux-x86_64.zip` | <https://github.com/lune-org/lune/releases/download/v0.11.2/lune-0.11.2-linux-x86_64.zip> |
| luau-lsp | `1.71.0` | 2026-12-13 | `luau-lsp-linux-x86_64.zip` | <https://github.com/JohnnyMorganz/luau-lsp/releases/download/1.71.0/luau-lsp-linux-x86_64.zip> |
| StyLua | `v2.7.0` | 2026-12-13 | `stylua-linux-x86_64.zip` (also `stylua-linux-x86_64-musl.zip`) | <https://github.com/JohnnyMorganz/StyLua/releases/download/v2.7.0/stylua-linux-x86_64.zip> |
| selene | `0.33.0` | 2026-11-30 | `selene-0.33.0-linux.zip` (also `selene-light-0.33.0-linux.zip`) | <https://github.com/Kampfkarren/selene/releases/download/0.33.0/selene-0.33.0-linux.zip> |
| Luau | `0.751` | 2026-12-18 | `luau-ubuntu.zip` | <https://github.com/luau-lang/luau/releases/download/0.751/luau-ubuntu.zip> |
| Rokit | `v1.2.0` | 2025-09-30 | `rokit-1.2.0-linux-x86_64.zip` | <https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-linux-x86_64.zip> |

Notes:
- luau-lsp and selene tags have no `v` prefix. Luau's tag is a bare number.
- `selene-light` is built without the Roblox standard library generator; use the full `selene` for a Roblox project.
- The selene Linux asset name carries no architecture; its workflow builds it on an x86_64 runner and publishes arm64 separately.
- None of these archives was downloaded during the audit. Record a SHA-256 for each when they are fetched and keep the hashes in the repository.

---

## 9. Recommendation for PATROLRIDER

### 9.1 Do I agree with a fully original, dependency-free codebase?

**Yes, with one exception.**

Agree:
- **Framework.** Knit is archived and its author says ModuleScripts are the service layer. Write a small loader that requires modules in a fixed order and calls `init` then `start`.
- **Signal, Trove (cleanup), Net wrapper.** Each is a few dozen to a couple of hundred lines. RbxUtil's versions are MIT and can be read for edge cases (reentrancy, cleanup order). The Net wrapper should do what Knit never did: **validate every client-supplied argument on the server at the boundary**, and offer both reliable and `UnreliableRemoteEvent` channels with `buffer` payloads for high-rate data.
- **UI.** Plain Instances with a small state-binding helper. If that becomes painful, Vide is the smallest MIT library to vendor.
- **Chassis.** Original. See 9.2.
- **ECS.** Not needed. A data-oriented traffic manager with flat arrays covers the one place it would help.

The exception is **player data**. Session locking against Roblox DataStores is the single component where a subtle mistake loses or duplicates player progress and purchases, and where bugs only show under real multi-server load that cannot be reproduced in this environment. **Vendor ProfileStore**: one file, no dependencies, Apache-2.0. Apache-2.0 permits commercial closed-source use. Keep the `LICENSE` text and the file's header alongside it, and note in the file if it is modified. An original session-lock layer is a reasonable thing to build later; it is a poor thing to debut in a game that sells items.

Testing and tooling:
- Keep gameplay math (chassis step, radar, dispatch selection, progression curves) in modules that use no Roblox APIs, and test them headlessly with **Lune** and a small original harness. OpenChassis demonstrates that this works for vehicle physics.
- Type-check in CI with `luau-lsp analyze` against a Rojo sourcemap; format with StyLua; lint with selene.
- TestEZ is archived. Jest-Roblox is the maintained option for in-engine tests and needs Studio or Open Cloud.
- Build the place file here with `rojo build`. Everything that needs Studio runs on a Windows or macOS machine through the built-in MCP server.

### 9.2 Chassis: constraint-based or raycast?

**Recommendation: a raycast (spherecast) single-rigid-body chassis for every car a player or a pursued suspect drives, and no physics chassis at all for ambient traffic.**

The target is 20–30 player cars plus 40–60 AI traffic cars per server, on mobile.

**Why not constraints for this game.**
- *Instance and solver load.* A-Chassis builds roughly 25 extra simulated parts, 16 or more constraints and about 29 `VectorForce`s per car (my count from `Initialize.luau`). At 80 cars that is on the order of 2,000 parts and 1,300 constraints in the mechanism solver, before any tyre plugin. A raycast car is one assembly with no joints.
- *Handling control.* On a constraint car, grip is the engine's contact friction. A-Chassis's only lever is rewriting the wheel's friction coefficient every step, and its README warns that doing so has a "networking and performance impact". A pursuit game needs designed behaviour: handbrake turns, PIT manoeuvres, controllable slides, per-vehicle grip that feeds progression. With script-computed tyre forces those are tuning values. With contact friction they are side effects.
- *Traffic.* Forty to sixty jointed mechanisms simulated on the server is the most expensive possible way to render cars that mostly drive in lanes.

**What constraints do better, and how to cover it.**
- *Stability at low frame rate.* Engine-solved springs do not care that a phone runs scripts at 30 Hz. Script-computed spring forces do. The DevForum record is consistent on this: the Pacejka/raycast chassis author stopped because handling was "inconsistent across frame rates", and the MotorVehicle author said the same of his raycast prototype.
- Mitigations, all visible in the audited sources:
  1. Step at a **fixed rate with an accumulator** (A-Chassis 1.7.2 does this at 60 Hz in `PreSimulation`), never on raw frame delta.
  2. Tune suspension by **natural frequency and damping ratio** (OpenChassis: 1.55 Hz, 0.52 / 0.80). At those values a force that is refreshed 30 times a second is still well inside the stable range: ω·dt ≈ 10 rad/s × 0.033 s ≈ 0.33, and the damping term 2ζω·dt ≈ 0.5. This is my arithmetic, not a measurement, and it must be confirmed on a real low-end phone.
  3. **Clamp** the stiff terms: bump stops, and low-speed lateral and longitudinal tyre forces, which should never exceed the force that would stop the contact point within one step (`m·v/dt`).
  4. Use `Spherecast`, not a thin ray, so kerbs and edges do not snag.
- *Wheel collision with kerbs and other cars.* A raycast car needs a deliberate collision hull for the body, and wheels are visual.

**Ambient traffic.** Drive it on lane splines as lightweight server state (lane, distance, speed, a few flags), replicate that compactly at a low rate, and let each client place anchored models with `BulkMoveTo`, as OpenChassis does for remote cars. Promote a traffic car to a physical body only when something touches it or when it becomes a pursuit target. A pursued suspect then uses the same chassis module as players, fed by AI inputs.

**Authority model: decide by prototype, and keep both doors open.** This is the decision with the largest consequences and it is place-wide.

| | Classic network ownership | Server Authority |
|---|---|---|
| Driver feel on mobile at high ping | Immediate; no rollback | Predicted; mispredictions roll back |
| Server cost | Low; each client simulates its own car | Every car simulated on the server at 60 Hz; "increased server utilization" |
| Car-to-car contact (the core of this game) | Each car is simulated by a different machine, so rams are judged with latency | One physics world; consistent |
| Cheating | Client owns its physics; needs server plausibility checks | Server owns physics |
| Maturity | Long-established | Full release 2026-07-09; the one open reference chassis lists four engine-side bugs; vehicle misprediction status unverified |
| Place-wide requirements | None | StreamingEnabled, deferred signals, Input Action System, fixed simulation |

Recommended path:
1. Write the chassis as a **pure step function** `step(state, input, tune, dt)` with no Roblox API calls inside the math, and with every persistent value in one flat state record small enough to mirror into attributes (64 per Instance at most).
2. Ship the first playable under **classic ownership**, with the driver's client simulating its own car and the server checking speed, acceleration and position deltas against the tune.
3. For pursuits, give ownership of the suspect car to the lead pursuer's client so rams are resolved in one simulation. This is a design suggestion of mine, not something taken from an audited source; test it with two pursuers.
4. In parallel, build a **Server Authority adapter** around the same step function (`BindToSimulation` at `Hz60`, state in attributes, effects in a render handler) and measure it with real phones and 30 cars. Switch only if it wins on measured ram consistency without breaking mobile feel or the server budget.

This is the same conclusion as OpenChassis's ADR-0008. I reached it from the Roblox documentation and the MIT reference chassis; the ADR's own measurements are unverified.

### 9.3 Tuning-parameter structure worth emulating

Original names, same organising ideas. Real units in, converted once at the boundary (A-Chassis `Units`: 1 stud = 0.28 m, 1 mass unit = 21.952 kg).

| Section | Fields | Reference defaults for a patrol sedan |
|---|---|---|
| Mass | mass kg, front weight fraction, CG height | 1440 kg, 0.44 front (A-Chassis) |
| Suspension, per axle | natural frequency Hz, damping ratio bump / rebound, rest length m, bump-stop fraction and stiffness multiple, anti-roll stiffness | 1.55 / 1.65 Hz, 0.52 / 0.80, 0.42 m, 0.82 and 2.5× (OpenChassis) |
| Steering | max angle or (rack ratio, turns lock-to-lock), Ackermann factor, steer rate, return rate, speed-to-lock curve as points, counter-steer assist gain and thresholds | 26–34° lock; lock floor of 25 % reached near 195 km/h (A-Chassis) or a 16 % floor with a 32 m/s decay speed (OpenChassis); return twice as fast as steer |
| Engine | torque curve as (RPM, N·m) points, idle RPM, redline, limiter bounce, inertia | idle 900–1000, redline 7500, bounce 200; a point list as in Server-Authoritive-Vehicle is simpler than A-Chassis's exponent pairs |
| Gearbox | ratios `{R, N, 1…n}`, final drive, upshift RPM, downshift RPM, shift time up / down | `{3.18, 0, 3.927, 2.454, 1.785, 1.413, 1.101, 0.893}`, final 3.621, up near 6800–7000, 0.2 s / 0.1 s |
| Drivetrain | layout FWD / RWD / AWD, front-rear split, diff lock under power / coast, preload | AWD split 0.2 toward rear; 20 / 60 / 40 |
| Brakes | total brake force or torque, front bias, handbrake force and bias, engine braking | bias 0.65; handbrake rear only; handbrake half the service brake |
| Assists | ABS threshold, gradient, floor; TCS threshold, gradient, floor; stability threshold and minimum speed | ABS 3 km/h slip, 8 km/h ramp, floor 0 %; TCS 10 / 10 / 4 % |
| Tyres, per axle | peak grip, cornering stiffness or Pacejka B C D E, load sensitivity, surface multipliers | grip 1.2; B 11, C 1.65, D 1.18, E 0.55 (OpenChassis) |
| Limits | top speed, reverse speed | reverse 40 km/h |

Two structural ideas to keep: **presets as patches over a default** (a new car is a short table of differences), and **no scripts inside car models** (a tag plus a tune id; one central runtime).

---

## 10. Risks found

1. **Studio cannot run in this Linux environment.** The built-in MCP server is Windows and macOS only. Physics feel, playtests and screenshots need another machine.
2. **Studio MCP reach.** Connected clients "can read and modify any place you can open in Studio, not only the open place."
3. **A-Chassis and OpenChassis are MPL-2.0.** Modified client-side files would have to be published. Do not paste their code into original modules.
4. **A-Chassis trusts the driver's client completely.** Any game built on it needs its own server-side checks.
5. **A-Chassis references Roblox audio assets that have been moderated more than once** (issue #17). Use audio whose license the project controls.
6. **OpenChassis is twelve days old with one author** and labels itself "v1.0.0 Stable". Its performance and test claims are unverified.
7. **`mcp-for-blender`:** GPL-3.0-or-later; default anonymous usage record; unauthenticated local socket; arbitrary Python; open safe-mode bypass report (#447); a request today for a private security contact (#483); installer piped from the network; a Defender detection on the PowerShell installer (#401).
8. **Official Blender Lab MCP could not be verified** (403 from both Blender hosts).
9. **`lstpsche/obsidian-mcp`** carries HTTP, SFTP, archive and self-update code that a local notes server does not need.
10. **Lyra's own README** warns against production use where data loss would be catastrophic.
11. **Packet has no official repository or verifiable license**; `Daw588/motor-vehicle` no longer exists; `AshDoesStuf/ModularVehicles` has no license and has never been run.
12. **TestEZ is archived**; ByteNet and Matter are dormant; `jsdotlua/react-lua` and `jsdotlua/jest-lua` are stale forks of repositories Roblox still updates.
13. **Server Authority is new** (full release 2026-07-09) and place-wide. Vehicle misprediction behaviour is unverified, and the only open reference chassis lists unresolved engine-side bugs.
14. **Lune #425** (wrong value from native code) and **#382** (init directories cannot be required) affect a headless test harness.
15. **Release assets were verified to exist, not downloaded or hashed.**

---

## 11. What was not done

- No binary release (`.rbxm`, `.rbxl`, `.exe`, `.zip`, `.whl`) was opened or inspected.
- The three most relevant open issues were reviewed for the ten candidates, ProfileStore, Rojo, Lune and luau-lsp. For the other ecosystem repositories only the open count was recorded.
- Closed-issue counts and GitHub Release publish dates were not available.
- Star counts were not captured for `AshDoesStuf/ModularVehicles`.
- The Roblox Racing template (both the 2024 version and the Server Authority one linked from the 2026 announcement) was not inspected; it is distributed inside Studio.
- No performance number in this document was measured here. Every figure about cost per vehicle is either a count of instances read from source or the audited project's own claim, and is labelled as such.

---

## 12. Sources

Repositories (cloned read-only on 2026-12-21):
`Roblox/roblox-studio-agent-plugin`, `Roblox/studio-rust-mcp-server`, `OpenDriveLabs/OpenChassis`, `lisphm/A-Chassis`, `ahujasid/mcp-for-blender`, `bpy-dev/blender-mcp`, `bitbonsai/mcpvault`, `lstpsche/obsidian-mcp`, `Sleitnick/Knit`, `MadStudioRoblox/ProfileStore`, `MadStudioRoblox/ProfileService`, `paradoxum-games/lyra`, `MadStudioRoblox/Replica`, `MadStudioRoblox/ReplicaService`, `ffrostfall/ByteNet`, `red-blox/zap`, `1Axen/blink`, `Ukendio/jecs`, `matter-ecs/matter`, `Sleitnick/RbxUtil`, `evaera/roblox-lua-promise`, `jsdotlua/react-lua`, `Roblox/react-luau`, `dphfox/Fusion`, `centau/vide`, `Roblox/testez`, `jsdotlua/jest-lua`, `Roblox/jest-roblox`, `UpliftGames/wally`, `pesde-pkg/pesde`, `rojo-rbx/rokit`, `Kampfkarren/selene`, `JohnnyMorganz/StyLua`, `lune-org/lune`, `rojo-rbx/rojo`, `JohnnyMorganz/luau-lsp`, `luau-lang/luau`, `VanillaEdge/B-Chassis`, `VanillaEdge/Server-Authoritive-Vehicle`, `ok-liam/raycastsuspensionwheel`, `AshDoesStuf/ModularVehicles`. Each is at `https://github.com/<owner>/<name>`.

Roblox documentation:
- <https://create.roblox.com/docs/studio/mcp>
- <https://create.roblox.com/docs/projects/server-authority>
- <https://create.roblox.com/docs/projects/server-authority/techniques>
- <https://create.roblox.com/docs/reference/engine/classes/RunService>

DevForum:
- <https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993> (2026-07-09)
- <https://devforum.roblox.com/t/new-studio-racing-template/2805745> (2024-01-23)
- <https://devforum.roblox.com/t/motorvehicle-chassis-programming-made-easy/2136669>
- <https://devforum.roblox.com/t/a-vehicle-chassis-with-the-pacejka-friction-circle-raycast-suspension-gearbox/2400821>
- <https://devforum.roblox.com/t/raycast-suspension-wheel-module-an-alternative-to-standard-physics-based-wheels/2170837>
- <https://devforum.roblox.com/t/packet-networking-library/3573907>
