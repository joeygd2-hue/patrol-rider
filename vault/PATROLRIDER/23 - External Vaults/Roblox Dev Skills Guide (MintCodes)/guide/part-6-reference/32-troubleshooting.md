# 32 Troubleshooting

Find the symptom, rule out the most likely cause with the cheapest check, then
follow the handoff. The first move is deliberately small: a print, a console
line, a setting, a file. Do not rewrite the system to explain a bug you have not
reproduced.

## The first five minutes of any bug

1. Reproduce it once, deliberately. Write the steps down.
2. Read the Output window and the server console, not just the client.
3. Get the exact error and the line it names. "It doesn't work" is not a symptom.
4. Ask what changed since it last worked. Diff, version history, new asset.
5. Bisect: disable half the recent change, test, repeat.

## Studio and toolchain

| Symptom | Likely cause | First move |
|---|---|---|
| File changes do not appear in Studio | Rojo is not serving that path, or the plugin is disconnected | Check the Rojo server output and reconnect the plugin; confirm the file is inside the project tree |
| `require` returns nil, then "attempt to index nil" at startup | Circular require, or the module never returned a value | Print the require chain; move shared code into `shared` and break the cycle |
| Selene reports unknown globals on valid Roblox code | `selene.toml` is missing the Roblox standard library | Set the standard library to Roblox in the config and rerun |
| luau-lsp shows type errors after adding files | Stale Rojo sourcemap | Regenerate with `rojo sourcemap default.project.json -o sourcemap.json` |
| Studio runs old code after a file edit | Sync paused or the place was built from an old model | Reconnect Rojo, check Output for sync errors, rebuild the place |
| DataStore calls fail in Studio only | Studio API access is off for that place | Game Settings, Security, enable Studio access to API services; use a test store |
| Team Create feels laggy and replication looks wrong | Team Create changes replication between editors | Judge performance in a normal Play session, not in Team Create |
| Play starts only one client | The test mode is set to a single player | Use the Test tab's Clients and Servers mode for multiplayer checks |

## Scripting and runtime

| Symptom | Likely cause | First move |
|---|---|---|
| "attempt to call a nil value" | Function name typo, or the module or instance was never loaded | Read the traceback line and print the table before the call |
| "attempt to index nil with 'X'" | Wrong parent, wrong service name, or `FindFirstChild` returned nil | Print the full instance path; use `WaitForChild` at load boundaries |
| A script does nothing at all | `Disabled` is true, it is in the wrong container, or it errored before its first print | Check `Disabled`, the parent, and the server console |
| A client change disappears for other players | The client changed its local copy of the world | Make the change on the server; the client is a view, not the truth |
| A remote fires but the server handler ignores it | Argument type mismatch, or validation returns early | Log the received arguments and each validation branch on the server |
| A remote works in Studio but fails live | Zero Studio latency hid a race, or the live client lacks an asset | Reproduce with Network Simulation and read the live server log |
| `Touched` fires many times per contact | Several contact points, with no debounce | Debounce per humanoid with a timestamp before acting |
| A tool will not equip | Tool is not in `StarterPack` or the player's `Backpack`, or it has no handle | Check the parent and `RequiresHandle`; test with a fresh character |
| A ClickDetector never fires | It is not parented to a `BasePart`, or the player is out of range | Parent it to the part and check `MaxActivationDistance` |
| An animation does not play | Animation id not owned by the experience owner, wrong `Animator`, or played before loading | Check ownership, load the track on the character's `Animator`, then play |
| A sound is silent | Asset not loaded, a `SoundGroup` is muted, or the asset lacks permission | Check `IsLoaded`, the volume chain, and the asset's permissions |
| A particle effect is invisible | Emitter disabled, `Rate` is zero, or lifetime was clamped | Check `Enabled` and `Rate`; keep lifetime under 20 seconds (`effects/particle-emitters`) |
| A part falls through the floor | `CanCollide` is false, the part is unanchored with no support, or it is too thin | Anchor static geometry; check `CanCollide` and part thickness |
| A player spawns inside geometry | SpawnLocation is blocked or facing the wrong way | Move or rotate the spawn, and test with a fresh character |
| A GUI does not appear | `ScreenGui` in the wrong container or `Enabled` is false | Put templates in `StarterGui`; at runtime check `PlayerGui` and `Enabled` |
| UI is off screen on a phone | Offset-only sizing designed on a desktop window | Convert to `Scale`, add size constraints, test on the phone preset |

## Data, economy and purchases

| Symptom | Likely cause | First move |
|---|---|---|
| Data does not save | A swallowed error, or the save uses a different key than the load | Log the key and result of every save; compare load and save keys |
| Some players lose all data | Load failed, then the code saved defaults over the real record | Kick on failed load instead of overwriting; add retries and backoff |
| Items or coins duplicate | Two servers wrote the same profile, or a receipt granted twice | Add session locking; check `PurchaseId` records |
| DataStore errors under load | Request budget exceeded | Save on leave and on a timer, not per action; check the request budget API |
| Saving works in Studio, fails live | Different store name, scope or key between environments | Print all three on boot and compare |
| Purchases grant nothing | `ProcessReceipt` returned `NotProcessedYet`, or the handler was never assigned | Search server logs for the receipt and `ProductId`; confirm one handler |
| A second product stopped granting | A later `ProcessReceipt` assignment replaced the first | Search the codebase for every assignment; keep one dispatcher |
| A player is charged twice or granted twice | No `PurchaseId` idempotency record | Record `PurchaseId` in the profile before acknowledging |
| Shop prices do not match the dashboard | Hardcoded prices in the UI | Fetch with `GetProductInfo`, cache, and format from the result |
| A player sees a buy button but cannot purchase | Policy restriction, or the product is not for sale in that region | Check `PolicyService` and the product's dashboard status |

## Performance and publishing

| Symptom | Likely cause | First move |
|---|---|---|
| FPS is low everywhere | Instance count, overdraw, or expensive lighting | Open the MicroProfiler (`Ctrl+Alt+F6`) and Scene Analysis; fix the biggest bar |
| FPS falls over a session | Leaked connections or instances | Count instances and connections over ten minutes; disconnect on cleanup |
| Server heartbeat is below 60 | Per-frame loops, too many Humanoids, or physics | Profile the server, cache descendant lists, cap active NPCs |
| Mobile clients crash | Memory: textures, particles, instances | Lower texture sizes, enable `StreamingEnabled`, pool effects |
| Load time is long | Asset count and large unique textures | Reduce unique assets, atlas textures, stream the world |
| Stutter when moving fast | Streaming pop-in or physics waking up | Preload key areas, anchor static parts, simplify collision |
| UI lags when values change | Rows rebuilt on every update | Pool rows and update `Text` only |
| Players cannot join a full server | Max players reached, or a teleport target is full | Check max players and handle `TeleportService` failure with a retry |
| Teleport fails | Target place is private or the place id is wrong | Join the destination directly first; then read the teleport result |
| A published update is not visible | Moderation pending, or players are in old servers | Check the dashboard version status; new servers pick up the new version |
| A thumbnail is rejected | Policy violation, wrong dimensions, or misleading content | Read the spec and rules, fix the image, re-upload, allow moderation time |
| The game is not searchable | It is private, new, or the name is too generic | Confirm public status and search by exact name; give indexing time |

## What a bug report needs

Version and place, device and platform, steps to reproduce, expected versus
actual, and a screenshot or clip with no personal information. A report without
a version sends support to the wrong build, which wastes the one thing the
player gave you: a reproducible case.

Handoff: [33 Checklists](33-checklists.md) for the gates that prevent these,
[31 Glossary](31-glossary.md) for terms, and the skill named by the system:
`skills/datastore-profileservice` for data, `skills/monetization-gamepasses` for
purchases, `skills/roblox-performance-budget` for frame rate,
`skills/publishing-launch-checklist` for visibility and moderation.
