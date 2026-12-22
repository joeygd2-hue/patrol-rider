# 01 The Roblox platform model

Before Luau, before MCP, before any prompt: understand what a Roblox game
actually is, because every AI mistake traces back to getting this wrong.

## A place is a tree of instances

A Roblox game is a `DataModel` called `game`, containing services and objects.
Everything is an `Instance`: parts, scripts, UI, sounds, folders. Instances
have properties, children, and events.

```lua
-- anywhere
local Workspace = game:GetService("Workspace")
print(Workspace:GetChildren())
```

The tree is the architecture. Where you put a script decides whether it runs
on the server, the client, or both:

| Location | Runs on | Use for |
|---|---|---|
| `ServerScriptService` | Server | Game logic, data, validation |
| `StarterPlayerScripts` | Client | Input, camera, HUD |
| `ReplicatedStorage` | Both | Shared modules, remotes, config |
| `ServerStorage` | Server only | Server-only assets, secrets |
| `Workspace` | Both | The visible world |

`ServerStorage` is not shown to clients. Do not treat that as a secret vault
for keys: a determined client can still observe a lot. Keep API keys off the
client entirely, in a server script or an Open Cloud caller.

## Client and server are two programs

The server owns the truth. Each player's client sees a copy of the world and
talks to the server through remotes.

- **Replication flows down.** The server changes a part, clients see it.
- **Input flows up.** The client sends a request; the server decides.
- **The client is untrusted.** Every exploit in Roblox starts with the
  assumption that a player can run any code on their own machine.

This is why the rule "the server validates every remote" appears in eleven
chapters. It is not paranoia. It is the platform's security model.

## What replicates and what does not

| Thing | Replicates to clients |
|---|---|
| `BasePart` position, size, colour | Yes |
| Server-created instances in `Workspace` | Yes |
| Instances in `ServerStorage` | No |
| `ModuleScript` source | No, but loaded behaviour is observable |
| `StringValue` holding an API key | Yes, if it is in `ReplicatedStorage` |
| Server-side `print` | No, server console only |

If it is in `ReplicatedStorage` or `Workspace`, assume the client can read it.

## The frame budget

Roblox runs the server at a heartbeat capped at 60 FPS and the client at 60 by
default. 60 FPS is 16.67 ms per frame. Anything the server must do every frame
is competing with physics, replication and every one of your systems.

Practical consequence: the server should react to events, not scan the world
every frame. Chapter 26 covers the tools; chapter 04 covers the structure that
makes it possible.

## Units and coordinates

- One stud is roughly one decimetre at avatar scale. Walk speed is measured in
  studs per second; the default is 16.
- Y is up. `CFrame` combines position and rotation; `Vector3` is a point or a
  direction.
- Every part has a `CFrame`, `Size` (in studs), `AnchorPoint` is UI only.
- UI uses `UDim2` with `Scale` (fraction of parent) and `Offset` (pixels).
  Chapter 20 explains why Scale wins.

## Assets are ids, not files

An uploaded asset becomes an id, referenced as `rbxassetid://123`. Scripts,
images, meshes, sounds, animations and animations all follow this.

- The id is not a licence. Uploading someone else's file is still their file.
- Animations must be owned by the account or group that owns the experience.
- An asset can be moderated after upload, and then your game breaks at runtime.
  Upload early, keep a record, do not rely on one copy.
- Never ship a placeholder id. It either fails silently or renders something
  unrelated.

## A universe contains places

The unit players join is a **place**; the thing that owns game passes, badges,
and analytics is the **universe**. One universe can hold several places: lobby,
match, tutorial. `TeleportService` moves players between them.

Consequences an agent gets wrong:
- A gamepass is owned per universe, not per place.
- DataStores are scoped to the universe. Two places in one universe can read
  the same store, which is how cross-place progression works, and how
  cross-place corruption works if you are careless.
- `MessagingService` is for cross-server messages inside a universe.

## The Studio versus live boundary

Studio runs a local server and a local client on your machine. Live runs on
Roblox servers.

Differences that bite:
- `RunService:IsStudio()` is true in Studio. Production paths should skip
  test-only behaviour there.
- Studio can have API access off, so DataStores silently fail locally unless
  you enable it for that place.
- Latency is zero in Studio. Network Simulation (`Alt+S`) exists because your
  players do not have zero latency.
- Team Create changes replication behaviour between editors. Do not judge
  performance in a Team Create session.

## Do this now

In Studio, create a `Script` in `ServerScriptService` that prints
`game:GetService("Players"):GetPlayers()`, and a `LocalScript` in
`StarterPlayerScripts` that prints the same thing. Press Play. Note that the
server sees players and the client sees one. That difference is the whole
architecture in one experiment.

## Failure modes this chapter prevents

- Putting server logic in a `LocalScript` and wondering why it can be bypassed.
- Putting a key in `ReplicatedStorage`.
- Assuming `workspace` changes on the client are visible to others. They are not.
- Assuming a DataStore works in Studio without enabling API access.
- Assuming a gamepass is per place.

Handoff: `skills/luau-scripting`, `skills/roblox-project-setup`, and for the
data consequences, `skills/datastore-profileservice`.
