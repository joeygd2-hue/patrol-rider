---
aliases: [Animator, AnimationTrack, Animation Priority, KeyframeSequence]
tags:
  - roblox-dev
  - engine/animation
type: api
last_updated: 2026-12-12
status: complete
---
# Animation System
> Animations are loaded onto an `Animator` as `AnimationTrack`s that blend by priority and weight, with markers for gameplay sync.

Up: [[MOC_Engine_DataModel]]

## Overview
An `Animation` instance holds an asset id. You load it on an `Animator` (a child of a `Humanoid` or `AnimationController`) to get an `AnimationTrack` you can play, stop, and adjust. Animators evaluate during the frame at `PreAnimation` ([[RunService_and_Frame_Events]]). The animated rig is usually a character ([[Humanoid_and_Characters]]), joined by `Motor6D`s.

## Key API
- `Animator:LoadAnimation(animation)` returns a track. `Humanoid:LoadAnimation` is deprecated.
- Track control: `Play(fadeTime, weight, speed)`, `Stop(fadeTime)`, `AdjustWeight`, `AdjustSpeed`, `Looped`, `TimePosition`, `Length`, `IsPlaying`.
- `Priority`: `Core`, `Idle`, `Movement`, `Action`, `Action2`, `Action3`, `Action4`. Higher priority overrides lower for the joints they animate; equal priority blends by weight.
- Signals: `Stopped`, `Ended`, `DidLoop`, `KeyframeReached`, and `GetMarkerReachedSignal(name)` for named markers authored in the animation editor.
- `Animator:GetPlayingAnimationTracks()` lists active tracks.

## Example
```lua
local animation = Instance.new("Animation")
animation.AnimationId = "rbxassetid://0" -- replace with your asset id

local function playSlash(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false

	track:GetMarkerReachedSignal("Hit"):Once(function()
		-- apply the hit check on this marker
	end)
	track.Stopped:Once(function() track:Destroy() end)
	track:Play(0.1)
	return track
end
```

## Gotchas and best practices
- **Replication**: tracks played by a script on the client who owns the character replicate to the server and others. Tracks played from the server replicate to clients. For responsiveness, play on the owning client and have the server decide the outcome ([[Server_Authority]], [[Combat_Framework_Design]]).
- Animations must be owned by the creator or group that owns the experience, or they fail to load for others.
- Load tracks once and reuse them; reloading every use leaks tracks and CPU ([[Memory_Leaks]]).
- Use markers, not `task.wait(duration)`, to time effects; speed and lag change durations ([[Cooldowns_and_Abilities]]).
- Tool and weapon rigs need correct `Motor6D` handles; see [[Assemblies_and_Anchoring]].
- Many animated NPCs are expensive. Cull far ones or animate on the client only ([[Level_of_Detail]]).
- Anything the client plays can be exploited; the server must verify hit timing independently ([[Hitbox_Systems]]).
- Check the Studio docs for current Animation Editor and `AnimationClipProvider` workflows.

## Related
- [[Humanoid_and_Characters]] — the rig being animated.
- [[Combat_Framework_Design]] — markers drive hit windows.
- [[Cooldowns_and_Abilities]] — animation-aware ability timing.
- [[Hitbox_Systems]] — markers trigger hit checks.
- [[RunService_and_Frame_Events]] — `PreAnimation` stage.
- [[Server_Authority]] — who decides outcomes.
- [[Level_of_Detail]] — culling animations.
