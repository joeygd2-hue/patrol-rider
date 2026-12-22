# 24 Animation

Animation is how a game communicates weight, intent and reaction. It is also
where an AI-written project most often has a button that does nothing: the
track loads on the wrong object, the priority is wrong, or the asset belongs to
the wrong account.

## The pipeline

1. A clip is a `KeyframeSequence`, uploaded as an `Animation` asset.
2. The Animation Editor saves work in progress to `ServerStorage`. That local
   copy is not what the game plays.
3. Playback goes through `Animator`, which lives under `Humanoid`.
   `Humanoid:LoadAnimation` is deprecated; use `Animator:LoadAnimation`.
4. The timeline runs at 30 frames per second by default. `0:15` means half a
   second.
5. Export and publish produces the asset id you reference. An animation owned
   by a personal account and used in a group game fails the ownership check.

## Rigs

- Default players use R15. A custom rig must match the joint names and
  hierarchy the engine expects, or the clip will not bind.
- R6 clips do not play correctly on R15 characters. Match the rig.
- Blender rigs need frozen transforms and a clean root before export. See
  chapter 21.

## Priorities decide what wins

Seven levels, highest first:

`Action4`, `Action3`, `Action2`, `Action`, `Movement`, `Idle`, `Core`.

A higher priority track overrides a lower one on the same joint. Most "my
animation gets overridden" bugs are a priority mistake, not a playback bug.

| Situation | Fix |
|---|---|
| Attack cancelled by walking | Attack on `Action`, walk on `Movement` |
| Emote overrides combat | Emote on `Action2` or lower, stopped explicitly |
| Two attacks fight | One `Action` track at a time; stop the previous one |
| Aim pose over a walk | Separate track at weight 0.5 to 0.7 |
| Breathing or facial layer | `Core` at low weight |
| Snaps back at the end | `Looped = false` plus an explicit idle track |

## Playback

```lua
-- client: for the local player's character
local Players = game:GetService("Players")

local character = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local animator = humanoid:WaitForChild("Animator")

local swing = Instance.new("Animation")
swing.AnimationId = "rbxassetid://<your_id>"

local track = animator:LoadAnimation(swing)
track.Priority = Enum.AnimationPriority.Action
track.Looped = false
track:Play(0.1)

track:GetMarkerReachedSignal("Hit"):Connect(function()
	-- tell the server the swing reached its hit frame
end)

task.wait(track.Length - 0.1)
track:Stop(0.1)
```

Rules:
- Load once, reuse the track. Loading on every click allocates and leaks.
- `:Play(fadeTime, weight, speed)` is usually the whole API you need.
- `:AdjustSpeed()` for hit-stop and slow motion.
- Markers fire where the track plays. Play the track where the logic lives:
  client for the local player's cosmetics, server for NPC attacks.
- A marker is a request, never a payout. The server validates range, cooldown
  and line of sight before applying damage.

## Markers are the gameplay interface

Animation events are `KeyframeMarker`s read with
`track:GetMarkerReachedSignal(name)`. Use them for hit windows, footstep
sounds, dust puffs, projectile release and combo input windows.

Name them by what happens (`Hit`, `Release`, `FootstepLeft`), not by frame
number. Never put authoritative damage in a client marker.

## Blending

Track weights blend. Two tracks at weight 0.5 give a mix, which is how you
layer an aim pose over a walk without authoring a new clip. Tween weights in
and out; snapping weight to 1 causes a visible pop.

## Inverse kinematics

`IKControl` bends a chain toward a target at runtime: head look, hand on a
grip, foot on uneven ground.

```lua
local ik = Instance.new("IKControl")
ik.Type = Enum.IKControlType.Position
ik.ChainRoot = character:WaitForChild("UpperTorso")
ik.EndEffector = character:WaitForChild("RightHand")
ik.Target = somePart
ik.Weight = 0.6
ik.SmoothTime = 0.1
ik.Parent = humanoid
```

- `Type`: `Position`, `Rotation`, `Transform` or `LookAt`.
- `Weight` blends 0 to 1. Tween it.
- `SmoothTime` hides target jitter.
- IK costs per frame per control. Two or three per character is normal; ten is
  a performance problem.
- IK runs after animation, so author the base pose roughly right first.

## Foot sliding

A walk cycle is authored at a speed. If `Humanoid.WalkSpeed` is different, the
feet slide. Scale playback:

```lua
local referenceSpeed = 16
walkTrack:AdjustSpeed(humanoid.WalkSpeed / referenceSpeed)
```

## Do this now

Animate one action with a marker, play it, and print inside the marker
callback. If the print fires before the visual contact, the marker is early:
move it, do not add a `task.wait` in gameplay code.

## Failure modes

- Loading on `Humanoid` instead of `Animator`.
- Playing a server-loaded track for a client-owned character, so nothing moves.
- Wrong priority, so the clip is overridden.
- `Looped = true` on an attack, freezing the character in the last pose.
- Animation owned by the wrong account, failing with "failed to load".
- Feet sliding because playback speed does not match walk speed.
- Ten IK controls per character.
- Damage applied in a client marker.

Handoff: `skills/roblox-animation` for the full reference, chapter 15 for hit
validation, chapter 21 for rigging in Blender.
