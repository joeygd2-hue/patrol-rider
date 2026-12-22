---
aliases: [ReplicatedStorage, ServerStorage, ServerScriptService, Containers]
tags:
  - roblox-dev
  - engine/containers
type: concept
last_updated: 2026-12-12
status: complete
---
# Storage Containers
> The non-world containers (ReplicatedStorage, ServerStorage, ServerScriptService, StarterPlayer, ReplicatedFirst and friends) decide what the client can see and where scripts run.

Up: [[MOC_Engine_DataModel]]

## Overview
Placement is a security and loading decision. The client downloads everything in replicated containers, including module source, so secrets and server logic must never live there. See the [[Replication_Engine]] for the exact sync rules and [[Server_Authority]] for why this matters.

## How it works
| Container | Visible to client | Typical contents |
|---|---|---|
| `ServerScriptService` | No | Server Scripts, server-only modules |
| `ServerStorage` | No | Templates, maps, loot tables, server assets |
| `ReplicatedStorage` | Yes | Shared modules, remotes, config, assets both sides need |
| `ReplicatedFirst` | Yes, loaded first | Loading screen LocalScripts, minimal assets |
| `StarterPlayer/StarterPlayerScripts` | Copied to each player | Client LocalScripts and modules |
| `StarterPlayer/StarterCharacterScripts` | Copied on each spawn | Per-character client scripts |
| `StarterGui` | Cloned into PlayerGui | ScreenGuis ([[GUI_Fundamentals]]) |
| `StarterPack` | Cloned into Backpack | Starting Tools |
| `Workspace` | Yes (streamed if enabled) | The 3D world ([[Workspace]]) |

## Example
```lua
-- ServerScriptService/Main.server.luau
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = require(ReplicatedStorage:WaitForChild("Shared"))
local template = ServerStorage.Templates.Enemy

local function spawnEnemy(cf: CFrame)
	local e = template:Clone()
	e:PivotTo(cf)
	e.Parent = workspace
end
```

## Gotchas and best practices
- A server-only module required from a client script fails or leaks nothing useful; keep secrets, prices and validation logic in `ServerScriptService` or `ServerStorage`.
- Anything in `ReplicatedStorage` is readable by exploiters. Treat it as public. Remotes created there are the interface; see [[RemoteEvents]] and [[Remote_Architecture_Patterns]].
- Scripts only run in specific places. A classic `Script` in `ReplicatedStorage` will not run under `RunContext` Legacy; see [[Script_RunContext]].
- `ReplicatedFirst` runs before the rest of the game loads; keep it tiny so it doesn't delay the load screen.
- Instances in `StarterPlayerScripts` are copied per player on join; character scripts are re-copied on every respawn, so state must not live there.
- Large replicated asset folders cost join time and memory; consider streaming or lazy loading ([[StreamingEnabled]]).
- Backdoored free models often drop scripts into these containers; audit them ([[Backdoors_and_Malicious_Models]]).
- Use [[Rojo]] project files to mirror this layout on disk.

## Related
- [[Replication_Engine]] — why visibility differs.
- [[Script_RunContext]] — where scripts execute.
- [[Services_Overview]] — the container services among others.
- [[Server_Authority]] — keeping logic server-side.
- [[Rojo]] — mapping folders to containers.
- [[Single_Script_Architecture]] — bootstrapping modules from these containers.
- [[Backdoors_and_Malicious_Models]] — a threat that targets containers.
