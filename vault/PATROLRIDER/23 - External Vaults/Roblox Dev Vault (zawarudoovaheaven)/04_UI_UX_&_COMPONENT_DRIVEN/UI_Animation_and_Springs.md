---
aliases: [UI Animation, Springs, Hover Feedback]
tags:
  - roblox-dev
  - ui/animation
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# UI Animation and Springs
> Use short tweens for fixed-duration transitions and springs for interruptible, physical motion; keep a motion budget so animation supports feedback instead of costing frames.

Up: [[MOC_UI_UX]]

## Pattern
Button hover, press, panel open/close and number counters need feedback within roughly 100-200 ms. Two tools cover nearly everything:
- **Tweens** ([[TweenService]]): fixed duration and easing. Great for open/close and fades. If you start a new tween on the same property the old one is overridden, but you should still cancel and track handles.
- **Springs**: model a value with stiffness/damping (or speed/damping ratio). Retarget at any time and velocity carries over, so rapid hover on/off stays smooth. Libraries: Fusion's `Spring` ([[Fusion]]), Vide's `spring` ([[Vide]]), React bindings with a spring helper ([[React_Lua]]), or a tiny custom solver stepped on [[RunService_and_Frame_Events]] `PreRender`.

## Example
```lua
local RunService = game:GetService("RunService")

-- Critically damped-ish spring stepped each render frame
local function createSpring(initial: number, speed: number, damping: number, onUpdate: (number) -> ())
	local position, velocity, target = initial, 0, initial
	local conn = RunService.RenderStepped:Connect(function(dt)
		local delta = target - position
		local accel = delta * speed * speed - velocity * 2 * damping * speed
		velocity += accel * dt
		position += velocity * dt
		onUpdate(position)
	end)
	return {
		setTarget = function(value: number) target = value end,
		destroy = function() conn:Disconnect() end,
	}
end

local button = script.Parent :: TextButton
local scale = Instance.new("UIScale", button)
local spring = createSpring(1, 22, 1, function(v) scale.Scale = v end)
button.MouseEnter:Connect(function() spring.setTarget(1.08) end)
button.MouseLeave:Connect(function() spring.setTarget(1) end)
button.Activated:Connect(function() spring.setTarget(0.94) task.delay(0.08, function() spring.setTarget(1) end) end)
```

## Gotchas and best practices
- Always stop the spring loop when the value settles or the UI is destroyed, or you pay every frame forever ([[Memory_Leaks]], [[Frame_Budgeting]]).
- Animate `UIScale`, `Position`, `Transparency`, `GroupTransparency`; avoid per-frame `Size` on layouts that re-layout children ([[UI_Layouts_and_Constraints]], [[CanvasGroup]]).
- Provide a reduced-motion option: skip or shorten non-essential animation ([[Accessibility_and_Localization]]).
- Do not animate the main gameplay prompt in a way that delays input.
- Cap simultaneous animations on phones ([[Rendering_and_Mobile_Performance]]); a motion budget (a handful of moving elements at once) keeps attention clear.
- Stop reading time with `wait`; use [[Task_Library]] or frame deltas.

## Related
- [[TweenService]] — baseline tool
- [[Fusion]] — built-in Spring
- [[CanvasGroup]] — fading whole menus
- [[Accessibility_and_Localization]] — reduced motion
- [[Task_Library]] — delays for feedback timing
- [[RunService_and_Frame_Events]] — stepping custom springs
- [[Sound_and_Audio_API]] — soft click and hover sounds through one UI SoundGroup
