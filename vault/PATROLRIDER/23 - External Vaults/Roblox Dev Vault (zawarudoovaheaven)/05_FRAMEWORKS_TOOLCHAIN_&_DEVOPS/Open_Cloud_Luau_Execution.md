---
aliases: [Luau Execution API, Open Cloud Luau Execution, cloud Luau tasks]
tags:
  - roblox-dev
  - toolchain/cloud
type: api
last_updated: 2026-12-12
status: complete
---
# Open Cloud Luau Execution
> The Luau Execution API runs a Luau script against a place version in Roblox's cloud and returns its output, enabling headless tests, data jobs and tooling with no Studio session.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Part of [[Open_Cloud]], this API creates a **task**: you submit a script plus a target universe, place and optionally a place version. The cloud loads that place in an engine instance, runs the script (with access to the DataModel and many services), and records the outcome, returned values and logs. It fills the gap that [[Lune]] cannot: running real engine code, such as instance creation or physics queries, in automation. It is the modern route for CI engine tests ([[Testing_Frameworks]]) and bulk place edits. Availability, quotas and feature coverage evolve; read current docs before relying on specifics.

## Key API
- **Create task**: POST to the universe/place (and version) endpoint with a JSON body containing the script source, an optional timeout and return behaviour. Authenticate with an API key that has the Luau execution scope for that experience.
- **Get task**: poll the returned task path until its state is complete or failed; fetch **logs** from a related endpoint for printed output.
- **Results**: the script's `return` values are serialized into the task output, so return a table summarizing test results.
- **Edit persistence**: a script may modify the place, but whether changes save as a new version depends on the version type and API behaviour; use it for read and validate flows first.
- Scripts run server-side, so client-only APIs (UserInputService, GUI) are unavailable.

## Example
```bash
# create a task (sketch; confirm endpoint and body in current docs)
curl -s -X POST \
  "https://apis.roblox.com/cloud/v2/universes/$UNIVERSE_ID/places/$PLACE_ID/luau-execution-session-tasks" \
  -H "x-api-key: $ROBLOX_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"script": "local n = 0\nfor _, d in game.Workspace:GetDescendants() do n += 1 end\nreturn n"}'
```
```lua
-- test entry script returned to CI
local failures = {}
local Workspace = game:GetService("Workspace")
if not Workspace:FindFirstChild("SpawnLocation") then
	table.insert(failures, "Missing SpawnLocation")
end
return { passed = #failures == 0, failures = failures }
```

## Gotchas and best practices
- Keep the script small; load larger test suites from modules inside the place built by [[Rojo]] and published first by your pipeline.
- Tasks have time and memory limits and are rate limited; run them on pull requests sparingly and cache where possible.
- Guard against unintended writes: use a copy place or read-only flows for validation. Never point automated jobs at production DataStores without safeguards ([[Data_Loss_Prevention]]).
- Treat the API key like any other credential and scope it to the one experience.
- Do not depend on services that behave differently without players, such as [[Players_Service]] events; seed your own fixtures.
- Output is the contract with [[GitHub_Actions_CI_CD]]; fail the job when `passed` is false.

## Related
- [[Open_Cloud]] — authentication, keys and sibling APIs.
- [[Testing_Frameworks]] — suites that run here.
- [[GitHub_Actions_CI_CD]] — orchestrates tasks.
- [[Lune]] — off-engine alternative.
- [[Rojo]] — builds the place the task runs against.
