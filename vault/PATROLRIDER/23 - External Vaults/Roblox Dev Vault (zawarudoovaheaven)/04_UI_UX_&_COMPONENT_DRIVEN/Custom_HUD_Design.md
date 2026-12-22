---
aliases: [HUD Design, Health Bar, Minimap HUD]
tags:
  - roblox-dev
  - ui/hud
type: architecture
last_updated: 2026-12-12
status: complete
---
# Custom HUD Design
> A HUD should show the minimum the player needs for the next decision, ordered by importance, updated only when data changes, and driven by authoritative state.

Up: [[MOC_UI_UX]]

## Overview
Health, stamina, ammo, objectives, cooldowns and minimaps compete for a small screen. Good HUD architecture separates three things: data (authoritative state, see [[Server_Authority]]), a view-model that formats it, and view components that render it. That separation lets you swap frameworks ([[React_Lua]] or [[Fusion]]) or plain instances without touching gameplay code.

## How it works
- **Information hierarchy**: critical-and-urgent (low health, reload) is largest and highest contrast; periodic info (score, timers) is quieter; rare info goes in menus. Group by gameplay meaning and keep corners predictable.
- **Data flow**: server replicates through [[Attributes]] (cheap for scalars like `Health`, `Ammo`), [[RemoteEvents]] for events, or a client store ([[UI_State_Management]]). `Humanoid.HealthChanged` drives health bars, `GetAttributeChangedSignal` drives custom stats ([[Humanoid_and_Characters]]).
- **Update cost**: update on change, never in a per-frame loop unless the value is continuous (use RunService `PreRender` only for those). Coalesce multiple changes into one write per frame ([[Frame_Budgeting]]).
- **Animation**: smooth bars with springs or short tweens, with a delayed "damage trail" bar for readability ([[UI_Animation_and_Springs]]).
- **Minimap**: a ViewportFrame top-down camera is simple but costly; icon-based radar math is cheaper.
- **Cooldowns**: show remaining time from server timestamps ([[Cooldowns_and_Abilities]]), not a client-only timer.

## Example
```lua
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local bar = script.Parent.HealthBar.Fill :: Frame

local function bindHumanoid(humanoid: Humanoid)
	local function update()
		local ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		TweenService:Create(bar, TweenInfo.new(0.15), { Size = UDim2.fromScale(ratio, 1) }):Play()
	end
	humanoid.HealthChanged:Connect(update)
	update()
end

player.CharacterAdded:Connect(function(char)
	bindHumanoid(char:WaitForChild("Humanoid") :: Humanoid)
end)
```

## Gotchas and best practices
- Rebind on respawn; `ResetOnSpawn = false` HUDs must reconnect to the new Humanoid ([[GUI_Fundamentals]]).
- Do not hide the core health bar the engine provides unless you replace it fully; configure with `StarterGui:SetCoreGuiEnabled`.
- Use colorblind-safe cues in addition to color ([[Accessibility_and_Localization]]).
- Respect safe areas and thumb zones ([[Responsive_and_Mobile_UI]]).
- Audit text updates: number formatting and string concat each frame create garbage (garbage collection).
- Keep client HUD values display-only; the server decides actual health and ammo (validate server-side).

## Related
- [[UI_Animation_and_Springs]] — smoothing bars
- [[Responsive_and_Mobile_UI]] — layout across devices
- [[Attributes]] — replicating HUD stats
- [[Humanoid_and_Characters]] — health events
- [[Cooldowns_and_Abilities]] — server time for cooldown UI
- [[Frame_Budgeting]] — limiting HUD updates
