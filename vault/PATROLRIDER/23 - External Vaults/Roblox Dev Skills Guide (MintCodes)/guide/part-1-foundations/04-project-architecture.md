# 04 Project architecture

Most Roblox projects do not fail because of Luau. They fail because nothing
has a home: three scripts own the same state, remotes are named `RemoteEvent1`,
and the config lives in six files.

This chapter is the structure that survives contact with a second developer
and an AI agent editing your files.

## The layout

```
src/
  server/
    Main.server.lua          bootstrap, in order
    services/
      PlayerData.lua
      Economy.lua
      Combat.lua
  client/
    Main.client.lua
    controllers/
      HudController.lua
      InputController.lua
  shared/
    Config.lua
    Remotes.lua
    Types.lua
    Util/
      Signal.lua
```

Rules:
- `server` and `client` never require each other.
- `shared` is required by both, so it must never touch `LocalPlayer` or a
  server-only service.
- One module, one job. If the name needs "and", split it.
- Files are the source of truth. Studio is a build target.

## The bootstrap

One script starts everything, in dependency order. This is the file an agent
reads first to understand the game.

```lua
-- server/Main.server.lua
local Players = game:GetService("Players")

local PlayerData = require(script.services.PlayerData)
local Economy = require(script.services.Economy)
local Combat = require(script.services.Combat)

PlayerData.start()
Economy.start()
Combat.start()

Players.PlayerAdded:Connect(function(player)
	PlayerData.load(player)
end)
```

Why a bootstrap: order is explicit, side effects are visible, and there is one
place to look when "nothing works". Avoid modules that start themselves on
require; hidden startup order is the most expensive kind of bug.

## Services, not scripts

A service is a table with `start()`, and functions the rest of the game calls.
State is local to the module.

```lua
-- server/services/Economy.lua
--!strict
local Config = require(game:GetService("ReplicatedStorage").shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Economy = {}

function Economy.awardCoins(player: Player, amount: number): boolean
	if amount <= 0 or amount ~= math.floor(amount) then
		return false -- never trust a caller, including your own future self
	end
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	data.coins += amount
	PlayerData.markDirty(player)
	return true
end

function Economy.start() end

return Economy
```

The function signature is the contract: it returns a boolean, it validates its
own input, and it does not reach into another service's state.

## Remotes are an API boundary

Name remotes after the action, define them in one module, and validate on the
server every time.

```lua
-- shared/Remotes.lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function remote(name: string): RemoteEvent
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing then
		return existing :: RemoteEvent
	end
	local instance = Instance.new("RemoteEvent")
	instance.Name = name
	instance.Parent = ReplicatedStorage
	return instance
end

return {
	requestPurchase = remote("RequestPurchase"),
	scoreChanged = remote("ScoreChanged"),
}
```

The server handler is where architecture and security meet:

```lua
-- server/services/Shop.lua
local Remotes = require(game:GetService("ReplicatedStorage").shared.Remotes)

Remotes.requestPurchase.OnServerEvent:Connect(function(player, itemId)
	if typeof(itemId) ~= "string" then
		return
	end
	if not ITEMS[itemId] then
		return
	end
	-- check cooldown, ownership, price, then grant
end)
```

## Config is one file

Every tunable number in one module, typed, with comments explaining the unit.
An agent can then change balance without hunting through services, and you can
read the whole game's feel in one screen.

```lua
-- shared/Config.lua
return {
	walkSpeed = 16, -- studs per second
	roundSeconds = 120,
	coinsToWin = 20,
	coinRespawnSeconds = 3,
	saveIntervalSeconds = 60,
}
```

## Types are documentation the compiler checks

```lua
-- shared/Types.lua
export type PlayerData = {
	coins: number,
	wins: number,
	inventory: { [string]: number },
	version: number,
}
```

A typed module makes an agent's mistake show up as a type error instead of a
runtime nil three hours later.

## Dependency direction

```
client controllers -> shared -> (nothing)
server services    -> shared -> (nothing)
server services    -> other server services (one direction only)
```

If two services need each other, extract the shared piece into `shared`, or
pass a callback. Circular requires in Roblox are a silent source of nil.

## What not to do

- **Knit**: archived. Do not start new projects on it.
- **One giant `GameService`**: becomes the file nobody dares edit.
- **Framework worship**: a small game needs a bootstrap and modules, not an
  entity component system.
- **State in two places**: pick an owner per value. Replicated copies are
  views, not truth.
- **Magic strings**: remote names, item ids, attribute names go in one place.

## Do this now

Take your current project and answer three questions in writing:
1. Which file starts the game?
2. Where is the single source of truth for coins?
3. Which remotes exist, and where is each validated?

If any answer takes more than ten seconds, that is your next refactor.

## Failure modes

- Service requires service requires service: nil on start.
- Client requires a server module: works in Studio, fails live.
- Config duplicated in two files: balance changes half-apply.
- Remote named `Event`: no one knows what it does in a stack trace.
- Bootstrap order wrong: data loads after gameplay reads it.

Handoff: `skills/luau-scripting` for the code patterns,
`skills/roblox-project-setup` for the toolchain, `templates/project/` for the
files.
