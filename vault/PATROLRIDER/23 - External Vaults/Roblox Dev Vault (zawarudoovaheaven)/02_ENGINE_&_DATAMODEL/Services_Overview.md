---
aliases: [Roblox Services, GetService, Service List]
tags:
  - roblox-dev
  - engine/services
type: concept
last_updated: 2026-12-12
status: complete
---
# Services Overview
> Services are singleton Instances parented directly under `game` that expose engine subsystems; knowing which ones exist on server versus client avoids a whole class of nil-and-error bugs.

Up: [[MOC_Engine_DataModel]]

## Overview
Use `game:GetService("Name")` to retrieve a service. It returns the same object every time and creates lazily-loaded services on first use. The name is stable even if the Explorer shows a different label, which is why `game.Workspace` or `game.Players` is discouraged. Each service owns a feature area, and many are available on only one side of the client/server boundary. See [[DataModel_Hierarchy]] for where they sit.

## How it works
Commonly used services and where they apply:
- **Containers**: `Workspace`, `ReplicatedStorage`, `ServerStorage`, `ServerScriptService`, `ReplicatedFirst`, `StarterGui`, `StarterPlayer`, `StarterPack` ([[Storage_Containers]], [[Workspace]]).
- **Core loop**: `RunService` ([[RunService_and_Frame_Events]]), `Players` ([[Players_Service]]), `Debris`, `TweenService` ([[TweenService]]), `CollectionService` ([[CollectionService_and_Tags]]).
- **Server only**: `DataStoreService`, `MemoryStoreService`, `MessagingService`, `TeleportService` callers, `ServerStorage`, `ServerScriptService`. `HttpService` requests work only on the server ([[HttpService_and_External_APIs]]).
- **Client only**: `UserInputService`, `ContextActionService`, `GuiService`, `StarterGui` calls such as `SetCore`, and `Players.LocalPlayer` ([[Input_Handling]]).
- **Both**: `ReplicatedStorage`, `SoundService`, `Lighting`, `PhysicsService`, `MarketplaceService` (prompts are client, receipts are server).

## Example
```lua
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if RunService:IsServer() then
	local DataStoreService = game:GetService("DataStoreService")
	-- safe: server only
else
	local UserInputService = game:GetService("UserInputService")
	-- safe: client only
end
```
Cache services in module-level `local` variables at the top of each script.

## Gotchas and best practices
- Getting a client-only service on the server (or the reverse) does not always error immediately, but its members do nothing or throw. Guard with `RunService:IsServer()` / `IsClient()`.
- Do not parent your own code into services you do not own; use containers meant for it.
- A service call that hits the network (DataStore, Http, Marketplace) can yield and fail; wrap in `pcall` ([[Error_Handling_pcall_xpcall]]).
- The deprecated `wait`, `spawn`, `delay` globals are replaced by [[Task_Library]]; see [[Deprecated_APIs_and_Migrations]].
- Which scripts see which services is also governed by [[Script_RunContext]].

## Related
- [[DataModel_Hierarchy]] — services are its top-level children.
- [[Storage_Containers]] — the container services in detail.
- [[Players_Service]] — the most-used service.
- [[RunService_and_Frame_Events]] — frame hooks.
- [[Script_RunContext]] — where code runs.
- [[Error_Handling_pcall_xpcall]] — guarding yielding services.
- [[Server_Authority]] — why some services must stay server-side.
