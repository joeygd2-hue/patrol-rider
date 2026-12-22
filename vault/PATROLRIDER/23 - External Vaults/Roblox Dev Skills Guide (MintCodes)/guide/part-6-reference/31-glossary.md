# 31 Glossary

Roblox has its own vocabulary, and most of it is load-bearing. A place is not a
universe, a gamepass is not a developer product, and a `Script` is not the same
thing as a script. This glossary defines the terms as this handbook uses them.
API names are exact; verify any signature with `skills/roblox-docs-retrieval`
before writing code.

Numbers below are copied from the Roblox pages named in the row, with the fetch
date and full source table in
[`references/platform-limits.md`](../../references/platform-limits.md).

| Term | Meaning |
|---|---|
| `--!strict` | Luau type-checking mode that turns type mistakes into editor errors instead of runtime nils. |
| Actor | Instance used to run Luau in parallel with `task.desynchronize`; for heavy computation, not ordinary game logic. |
| AnalyticsService | Service for custom, economy, funnel and progression events. |
| AnimationTrack | A playing instance of an `Animation`, with speed, weight, priority and markers. |
| Animator | Instance that loads and plays animation tracks on a character. |
| Asset id | The number in `rbxassetid://` that identifies an uploaded Roblox asset. Not a licence. |
| Attachment | A point and orientation in space; parent for beams, trails, particles and constraints. |
| Attribute | A typed value stored on an `Instance`; replicates and is readable from code. |
| BasePart | The physics-backed class behind `Part`, `MeshPart`, `WedgePart` and unions. |
| Beam | A ribbon rendered between two attachments. |
| BindableEvent | Same-side messaging between scripts; does not cross the client and server boundary. |
| BindToClose | Callback that runs before server shutdown; use it to flush saves. |
| CanCollide / CanQuery / CanTouch | Per-part switches for physical collision, raycast hits and touch events. |
| CFrame | Coordinate frame: a position plus a rotation, used by parts and cameras. |
| Client | The player's machine and program; untrusted, and where input and UI live. |
| Cohort | A group of players defined by a shared start date, used for retention comparison. |
| CollectionService | Tag-based registry of instances; lets you cache a group without scanning the tree. |
| Creator Dashboard | Web surface for configuring an experience: places, icon, products, versions, analytics. |
| Creator Hub | Roblox's documentation site at create.roblox.com/docs. |
| Creator Store | Roblox's marketplace for models, audio, images and plugins; check every licence. |
| DataModel | The root object `game`; contains services and everything else. |
| DataStore | Persistent key-value storage scoped to a universe. |
| Developer Console | In-game and Studio console (`F9`) for errors, memory tags and server heartbeat. |
| Developer product | A consumable purchase, granted through `ProcessReceipt`. |
| DMCA | Copyright takedown process; an unlicensed asset can remove your game from sale. |
| Draw call | One render submission; more unique materials, meshes and textures means more of them. |
| Economy sink / source | Where currency leaves the economy and where it enters. |
| Experience | The published product: a universe plus its places, passes, badges and settings. |
| Frame budget | The time one frame has: 16.67 ms at 60 FPS (`performance-optimization/identify`). |
| Funnel | An ordered set of steps players pass through, measured by drop-off at each step. |
| Gamepass | Permanent ownership, bought once and checked per player, scoped to a universe. |
| GetProductInfo | `MarketplaceService` call that returns a product's current name and price. |
| Heartbeat | `RunService` event fired each frame after physics, on server and client. |
| HttpService | Server-side HTTP and JSON; used for webhooks and Open Cloud calls. |
| Humanoid | Character controller instance that handles health, movement and states. |
| HumanoidRootPart | The primary part of a character and the reference point for movement. |
| IKControl | Instance that drives inverse kinematics on a rig. |
| Instance | The base class of everything in the tree: parts, scripts, UI, sounds. |
| Instance count | How many instances exist; a primary driver of client and server cost. |
| Kill switch | A config flag that turns a system off without shipping a release. |
| LocalScript | Script that runs on the client; never authoritative. |
| Luau | Roblox's typed, faster dialect of Lua. |
| luau-lsp | Language server that provides types and autocomplete from a Rojo sourcemap. |
| MarketplaceService | Service for passes, products, prices, prompts and `ProcessReceipt`. |
| Maturity questionnaire | The dashboard form declaring violence, fear, gambling-like content and other age-relevant material. |
| MemoryStore | Ephemeral cross-server storage for queues and matchmaking; not a save system. |
| MeshPart | A part with a custom mesh; not automatically cheaper than the parts it replaces. |
| MessagingService | Cross-server messages within one universe. |
| MCP | Model Context Protocol; the Studio MCP server exposes tools to an AI agent. |
| MicroProfiler | Frame timing capture tool (`Ctrl+Alt+F6`) that names the expensive task. |
| Moderation | Roblox review of assets, text and experiences; also your own community enforcement. |
| ModuleScript | Reusable code that returns one value; required by another script, not run on its own. |
| Motor6D | Joint used by animation rigs to connect parts. |
| Network Simulation | Studio setting (`Alt+S`) that adds latency, jitter and packet loss to a playtest. |
| Open Cloud | Roblox's external HTTP APIs, authenticated with API keys. |
| OrderedDataStore | DataStore variant with integer values and sorted reads, used for leaderboards. |
| Overdraw | Cost from stacking transparent surfaces; the classic mobile frame killer. |
| Paid random items | Purchases with a random outcome; odds must be disclosed and restrictions checked. |
| ParticleEmitter | Instance that emits particles; maximum lifetime is 20 seconds (`effects/particle-emitters`). |
| pcall | Protected call that returns success plus a result or error instead of throwing. |
| Place | A single Roblox level or scene; the unit a player joins. |
| Play mode | A Studio test run with a local server and client. |
| PolicyService | Per-player policy checks, including paid random item restrictions. |
| Premium payout | Engagement-based payout to experiences that Premium members play. |
| ProcessReceipt | The single server callback that grants developer product purchases. |
| ProfileStore | Community library for session-locked player data; the successor to ProfileService. |
| PurchaseId | Unique identifier for a purchase, used to make grants idempotent. |
| RemoteEvent | One-way message across the client and server boundary; validate on the server. |
| RemoteFunction | Two-way call across the boundary; it yields, and is easy to misuse. |
| ReplicatedFirst | Container replicated before anything else; used for loading screens. |
| ReplicatedStorage | Container replicated to both sides; shared modules, remotes and config. |
| Replication | The server sending state down to clients; it flows one direction. |
| Retention (D1 / D7) | Share of a first-join cohort that returns on day 1 or day 7. |
| Rojo | Tool that syncs a filesystem project into Studio. |
| Rokit | Toolchain version manager for Rojo, Wally and related tools. |
| Rollback | Reverting to a previous published version after a bad release. |
| RunService | Service for frame events and context checks such as `IsServer`, `IsClient` and `IsStudio`. |
| Scale and Offset | The two `UDim2` components: a fraction of the parent versus fixed pixels. |
| Scene Analysis | Studio tool that shows which instances own resource usage. |
| Scene budget | The written limits for one scene: parts, NPCs, particles, remotes per second. |
| Script | A script that runs on the server when placed in a server container. |
| Selene | Luau linter. |
| Server | The authoritative program; owns state, validation and saves. |
| Server heartbeat | The server's per-frame step, capped at 60 FPS (`performance-optimization/identify`). |
| ServerScriptService | Server-only container for scripts. |
| ServerStorage | Server-only container for assets; not a vault for secrets a determined client cannot observe. |
| Session locking | Ensuring one server owns a player's data at a time, preventing dupes and wipes. |
| ShadowMap | Lighting technology that is cheaper than `Future` and sufficient for most games. |
| StreamingEnabled | Streams parts to clients by distance and focus, reducing memory and load time. |
| Stud | Roblox's unit of length; roughly a decimetre at avatar scale. |
| StyLua | Luau formatter. |
| Subscription | Recurring purchase with its own APIs; do not fake it with a pass or product. |
| Tag | A string attached to an instance and indexed by `CollectionService`. |
| Team Create | Collaborative Studio session; not a valid environment for performance judgement. |
| Terrain | Voxel terrain system for landscapes. |
| Throttling | Hitting a platform request limit; DataStore calls then error or queue. |
| Trail | A ribbon rendered behind a moving attachment. |
| TweenService | Service that interpolates properties over time. |
| UDim2 | UI position or size made of `Scale` and `Offset` pairs. |
| Universe | The container that owns places, passes, badges and analytics. |
| UpdateAsync | Atomic read-modify-write DataStore operation; preferred when the new value depends on the old. |
| UserOwnsGamePassAsync | `MarketplaceService` ownership check; `pcall` it and cache the result per session. |
| WalkSpeed | Humanoid movement speed in studs per second. |
| Wally | Package manager for Luau projects. |
| Workspace | The visible 3D world, replicated to clients. |
| xpcall | `pcall` with a custom error handler. |

If a term you need is missing, search the Roblox docs rather than guessing a
definition. The API name is usually the fastest query.

Handoff: [32 Troubleshooting](32-troubleshooting.md) for symptoms,
[33 Checklists](33-checklists.md) for gates, and
[34 Where to go deeper](34-further-reading.md) for the source files.
