---
aliases: [Tween, TweenInfo, Easing]
tags:
  - roblox-dev
  - engine/animation
type: api
last_updated: 2026-12-12
status: complete
---
# TweenService
> `TweenService` interpolates numeric-like properties over time with easing, handling the per-frame update for you.

Up: [[MOC_Engine_DataModel]]

## Overview
Use tweens for UI transitions, doors, lights, camera moves and any one-shot property animation. They run on the engine side rather than in your Lua loop, so they are cheaper than manual `Heartbeat` interpolation. For springs and continuous following, see [[UI_Animation_and_Springs]]. For character animation use [[Animation_System]].

## Key API
- `TweenService:Create(instance, tweenInfo, goals)` returns a `Tween`.
- `TweenInfo.new(time, easingStyle, easingDirection, repeatCount, reverses, delayTime)`.
- Tween methods: `Play`, `Pause`, `Cancel`; signal `Completed` (passes `Enum.PlaybackState`); `PlaybackState`.
- `TweenService:GetValue(alpha, easingStyle, easingDirection)` returns an eased alpha for custom interpolation of anything (CFrames, your own tables).
- Tweenable types include numbers, `Vector3`, `Vector2`, `UDim2`, `CFrame`, `Color3`, and similar; booleans and enums are not interpolated.

## Example
```lua
local TweenService = game:GetService("TweenService")

local info = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tween = TweenService:Create(door, info, {
	CFrame = door.CFrame * CFrame.new(0, 8, 0),
	Transparency = 0.3,
})
tween.Completed:Once(function(state)
	if state == Enum.PlaybackState.Completed then
		tween:Destroy()
	end
end)
tween:Play()

-- custom lerp: ease a CFrame along a path using GetValue
local function easedLerp(a: CFrame, b: CFrame, t: number): CFrame
	local alpha = TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	return a:Lerp(b, alpha)
end
```

## Gotchas and best practices
- Tweens on the same property of the same instance override each other; starting a new tween cancels the earlier one. Keep a reference and `Cancel` explicitly when you manage lifetimes.
- Tweening an anchored part's CFrame from the server replicates each step; for many moving things, tween on clients and let the server hold the end state ([[Network_Performance]]).
- A tween holds a reference to its instance. `Destroy` tweens you will not replay, and disconnect `Completed` ([[Instance_Lifecycle_and_Destroy]]).
- Tweening unanchored, physics-simulated parts fights the solver; anchor them first ([[Assemblies_and_Anchoring]]).
- Use tweens for camera cutscenes ([[Camera_System]]) and respect reduced-motion preferences ([[Accessibility_and_Localization]]).
- For continuous retargeting (follow cursor, health bars), springs are smoother than restarting tweens.
- Do not create thousands of tweens per frame; pool or batch updates ([[Object_Pooling]]).

## Related
- [[UI_Animation_and_Springs]] — tweens vs springs.
- [[Animation_System]] — rig animation.
- [[Camera_System]] — tweened camera moves.
- [[CFrame_Math]] — lerping CFrames.
- [[Instance_Lifecycle_and_Destroy]] — tween cleanup.
- [[Network_Performance]] — replication cost of server tweens.
- [[Object_Pooling]] — reducing creation churn.
