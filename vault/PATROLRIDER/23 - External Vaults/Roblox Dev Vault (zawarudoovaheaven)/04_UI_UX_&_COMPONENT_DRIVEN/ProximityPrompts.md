---
aliases: [ProximityPrompt, Interaction Prompts]
tags:
  - roblox-dev
  - ui/interaction
type: api
last_updated: 2026-12-12
status: complete
---
# ProximityPrompts
> ProximityPrompt is a built-in, cross-device "press to interact" prompt that appears near a part, with hold duration, custom UI styles and server-side Triggered events.

Up: [[MOC_UI_UX]]

## Overview
Instead of building your own click-detection and key handling, parent a `ProximityPrompt` to a part, model or attachment. Roblox shows an on-screen prompt when a player is within range and handles input for keyboard, gamepad and touch. Events fire on both client and server, which makes it a clean fit for doors, shops, pickups and NPC dialogue ([[Input_Handling]]).

## How it works
- **Properties**: `ActionText`, `ObjectText`, `KeyboardKeyCode`, `GamepadKeyCode`, `HoldDuration`, `MaxActivationDistance`, `RequiresLineOfSight`, `Enabled`, `Exclusivity`, `Style` (`Default` or `Custom`).
- **Events**: `Triggered(player)`, `TriggerEnded`, `PromptButtonHoldBegan`, `PromptButtonHoldEnded`, `PromptShown`, `PromptHidden`. `Triggered` fires on the server when a script listens there.
- **Custom UI**: set `Style = Custom` and listen to `ProximityPromptService.PromptShown` on the client, building your own [[BillboardGui_and_SurfaceGui]] or ScreenGui; call the returned cleanup on `PromptHidden` ([[GUI_Fundamentals]]).
- **Tagging**: attach behavior to many prompts via [[CollectionService_and_Tags]] and read config from [[Attributes]].

## Example
```lua
-- Server script: shop NPC with a hold-to-open prompt
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local openShop = ReplicatedStorage:WaitForChild("OpenShop") :: RemoteEvent

local function setup(prompt: ProximityPrompt)
	prompt.ActionText = "Open shop"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 10
	prompt.Triggered:Connect(function(player: Player)
		-- re-check distance on the server; do not trust the client
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local host = prompt.Parent :: BasePart?
		if root and host and (root.Position - host.Position).Magnitude <= prompt.MaxActivationDistance + 5 then
			openShop:FireClient(player)
		end
	end)
end

for _, p in CollectionService:GetTagged("ShopPrompt") do
	setup(p :: ProximityPrompt)
end
CollectionService:GetInstanceAddedSignal("ShopPrompt"):Connect(function(p)
	setup(p :: ProximityPrompt)
end)
```

## Gotchas and best practices
- The server `Triggered` event is player-initiated; validate distance and state ([[Server_Validation]]), especially for purchases ([[Economy_Exploit_Prevention]]).
- With [[StreamingEnabled]] the prompt only exists when its part streams in; guard code that looks them up.
- Hold prompts need clear feedback; use a custom style with a progress ring.
- Many enabled prompts in a dense area clutter the screen; use `Exclusivity` and tune `MaxActivationDistance`.
- Disable (`Enabled = false`) prompts that are unavailable instead of destroying them each time.
- Prompts do not apply to mobile if the player cannot reach the button; check on device ([[Responsive_and_Mobile_UI]]).

## Related
- [[Input_Handling]] — underlying input systems
- [[BillboardGui_and_SurfaceGui]] — custom prompt visuals
- [[CollectionService_and_Tags]] — scaling setup
- [[Server_Validation]] — trust boundary on Triggered
- [[StreamingEnabled]] — streaming caveats
