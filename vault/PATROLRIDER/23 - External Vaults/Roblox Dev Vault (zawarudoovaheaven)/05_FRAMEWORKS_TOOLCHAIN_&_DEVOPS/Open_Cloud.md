---
aliases: [Open Cloud, Roblox Open Cloud, Roblox Cloud API]
tags:
  - roblox-dev
  - toolchain/cloud
type: api
last_updated: 2026-12-12
status: complete
---
# Open Cloud
> Open Cloud is Roblox's public REST API surface for accessing experience data and operations from outside the engine, authenticated with scoped API keys or OAuth 2.0 apps.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Open Cloud lets external services, CI jobs and tools interact with experiences without running inside a game server. Typical uses: publishing place versions from [[GitHub_Actions_CI_CD]], reading and writing DataStore entries for support tooling, publishing messages to live servers, managing assets, and running Luau in the cloud ([[Open_Cloud_Luau_Execution]]). Endpoints are versioned (v1 and v2 coexist); consult the docs at https://create.roblox.com/docs for the current list and quotas.

## Key API
- **API keys** are created in the Creator Hub under Credentials. Each key has an owner (user or group), a list of **permissions/scopes** per API (e.g. `universe-datastores:read`), optional experience restriction, an IP allowlist and an expiry. Send as the `x-api-key` header.
- **OAuth 2.0** apps let third-party users grant your app scoped access to their resources; use it when acting on other creators' behalf rather than your own.
- **Place Publishing**: upload an `.rbxl` or `.rbxlx` binary body to a universe and place, choosing `Saved` or `Published` version type.
- **DataStores and OrderedDataStores**: list, get, set, increment and delete entries, plus versioning, with the same data model as in-game [[DataStoreService]]. Limits apply separately from in-engine budgets.
- **Messaging**: publish a message to a topic that live servers receive through [[MessagingService]].
- **Assets, Universes, Users, Inventory, Subscriptions**: further endpoints, availability changing over time; check current docs.
- Most mutating or long operations return an operation ID you poll.

## Example
```lua
-- Run under Lune ( @lune/net ) to publish a place
local net = require("@lune/net")
local fs = require("@lune/fs")
local process = require("@lune/process")

local universeId = process.env.UNIVERSE_ID
local placeId = process.env.PLACE_ID
local apiKey = process.env.ROBLOX_API_KEY

local response = net.request({
	url = `https://apis.roblox.com/universes/v1/{universeId}/places/{placeId}/versions?versionType=Published`,
	method = "POST",
	headers = {
		["x-api-key"] = apiKey,
		["Content-Type"] = "application/octet-stream",
	},
	body = fs.readFile("build/game.rbxl"),
})
print(response.statusCode, response.body)
```

## Gotchas and best practices
- Treat keys as secrets: store them in CI secrets or a secret manager, never in the repository, and restrict scope, experience and IP. Compare [[Secrets_Store]] for in-game secrets.
- Rate limits are per key and API; implement retries with backoff and respect `429` responses.
- Use a dedicated key per pipeline so you can revoke without breaking everything.
- Writing player data externally bypasses [[Session_Locking]]; a live server may overwrite or be overwritten. Prefer [[MessagingService]] to ask the server to change the data.
- Calls from inside games use [[HttpService_and_External_APIs]] and cannot target `roblox.com` hosts directly; use the engine-side APIs instead.
- Scripts and tools in [[Lune]] make a convenient client.

## Related
- [[Open_Cloud_Luau_Execution]] — run Luau tasks with a key.
- [[GitHub_Actions_CI_CD]] — publish pipeline user.
- [[DataStoreService]] — in-engine equivalent.
- [[MessagingService]] — cross-server channel.
- [[Secrets_Store]] — secret handling in games.
