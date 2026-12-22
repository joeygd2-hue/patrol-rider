---
aliases: [RunContext, Script vs LocalScript, ModuleScript Types]
tags:
  - roblox-dev
  - engine/scripts
type: concept
last_updated: 2026-12-12
status: complete
---
# Script RunContext
> The three script classes and the `RunContext` property decide whether code runs on the server, the client, or as a shared module, and in which containers it is allowed to run.

Up: [[MOC_Engine_DataModel]]

## Overview
- **Script**: server-side by default.
- **LocalScript**: client-side only.
- **ModuleScript**: never runs on its own; runs once per environment when `require`d and returns a value ([[ModuleScripts_and_require]]).

`Script.RunContext` (an enum) makes a `Script` explicit: `Legacy`, `Server`, `Client`, or `Plugin`. This lets you keep client code in a plain `Script` object, avoiding the need for `LocalScript` and allowing placement in shared containers such as ReplicatedStorage.

## How it works
- **Legacy**: behaves by the old rule. A Script runs on the server only when it is in `Workspace` or `ServerScriptService`.
- **Server**: runs on the server wherever it sits within a container where server scripts can execute, including ReplicatedStorage descendants.
- **Client**: runs on each client when parented in a container that clients load (such as ReplicatedStorage, Workspace, or character/PlayerGui locations).
- **LocalScripts** run only inside the player's `Backpack`, `PlayerGui`, `PlayerScripts`, character, or `ReplicatedFirst`.
Check current docs for the exact list of allowed locations, which has changed over time ([[Storage_Containers]]).

## Example
```lua
-- A Script with RunContext = Client placed in ReplicatedStorage/Systems
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
assert(RunService:IsClient(), "client-only system")

local player = Players.LocalPlayer
print("Client system started for", player.Name)
```

## Gotchas and best practices
- RunContext replaces nothing about security. Client code is always readable and modifiable by exploiters; see [[Server_Authority]] and [[Exploit_Taxonomy]].
- A ModuleScript's cached return value is per environment: the server and each client have separate copies. State does not cross over without remotes ([[RemoteEvents]]).
- Keep shared modules free of `Players.LocalPlayer` and server-only services ([[Services_Overview]]); branch on `RunService:IsServer()` only when unavoidable.
- A Script in the wrong container silently doesn't run; this is the top cause of "my script does nothing". Check the output and the container.
- In a [[Single_Script_Architecture]], one Script and one LocalScript bootstrap everything else; RunContext is another way to achieve it.
- Order between scripts is not guaranteed; use `require` and explicit init functions, not load order. Frame ordering is covered in [[Task_Scheduler]].
- Toolchains like [[Rojo]] map `.server.luau`, `.client.luau`, and plain `.luau` file suffixes to Script RunContext Server, Client, and ModuleScript.

## Related
- [[Storage_Containers]] — which containers run which scripts.
- [[ModuleScripts_and_require]] — module caching rules.
- [[Single_Script_Architecture]] — bootstrapping pattern.
- [[Server_Authority]] — why the split matters for security.
- [[Rojo]] — file suffix mapping.
- [[Exploit_Taxonomy]] — client tampering.
- [[Services_Overview]] — environment-specific services.
