---
aliases: [Humanoid, Character, HumanoidDescription, R6 R15]
tags:
  - roblox-dev
  - engine/characters
type: api
last_updated: 2026-12-12
status: complete
---
# Humanoid and Characters
> The `Humanoid` drives character movement, health and state machines, while `HumanoidDescription` defines appearance; characters are disposable Models owned by a persistent `Player`.

Up: [[MOC_Engine_DataModel]]

## Overview
A character is a Model containing a `Humanoid`, a `HumanoidRootPart` and body parts, in either R6 (6 parts) or R15 (15 parts, more joints). The `Player` ([[Players_Service]]) spawns a fresh character each life. `Humanoid` computes walking, jumping, climbing, swimming and falling using its state machine and the physics world ([[Physics_Engine]]).

## Key API
- **Movement**: `WalkSpeed`, `JumpHeight` (or `JumpPower` when `UseJumpPower`), `MoveDirection`, `Move`, `MoveTo`, `Jump`, `HipHeight`, `AutoRotate`.
- **Health**: `Health`, `MaxHealth`, `TakeDamage`, `Died`, `HealthChanged`.
- **State**: `GetState`, `ChangeState`, `SetStateEnabled`, `StateChanged` (`Enum.HumanoidStateType`: Running, Jumping, Freefall, Climbing, Swimming, Dead, Physics, and others).
- **Appearance**: `HumanoidDescription` with `ApplyDescription` / `ApplyDescriptionReset`, `Players:GetHumanoidDescriptionFromUserId`, and `Players:CreateHumanoidModelFromDescription` for NPCs.
- **Spawning**: `player:LoadCharacter()`, `Players.CharacterAutoLoads`, `Players.RespawnTime`.

## Example
```lua
local Players = game:GetService("Players")
Players.CharacterAutoLoads = true

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.WalkSpeed = 18
		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Once(function()
			task.delay(Players.RespawnTime, function()
				if player.Parent then player:LoadCharacter() end
			end)
		end)
	end)
end)

-- NPC from a user's appearance
local ok, desc = pcall(Players.GetHumanoidDescriptionFromUserId, Players, 1)
if ok then
	local npc = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	npc.Parent = workspace
end
```

## Gotchas and best practices
- **Never trust client-reported speed.** The client controls its own character movement; validate with [[Movement_Sanity_Checks]] and understand [[Network_Ownership]].
- Re-run setup on every `CharacterAdded`; the previous character is destroyed ([[Instance_Lifecycle_and_Destroy]]).
- `GetHumanoidDescriptionFromUserId` and other web-backed calls yield and can fail; wrap in `pcall` ([[Error_Handling_pcall_xpcall]]).
- Use `humanoid:TakeDamage` consciously; it respects ForceFields, direct `Health` writes do not. Sync combat through a server pipeline ([[Combat_Framework_Design]]).
- Animations load through the `Animator` under the Humanoid ([[Animation_System]]).
- R6 vs R15: R15 supports scaling and richer animation; many tutorials still assume R6. Keep rig-specific code isolated.
- Mass NPC Humanoids are expensive; consider simpler rigs and [[Steering_and_Crowds]] techniques.
- `Humanoid.WalkSpeed` changes should come from server code, in [[Status_Effects]] style systems.

## Related
- [[Players_Service]] — character owner and spawn events.
- [[Animation_System]] — animating the rig.
- [[Network_Ownership]] — character owned by its player.
- [[Movement_Sanity_Checks]] — validating movement.
- [[Combat_Framework_Design]] — damage and health flow.
- [[Camera_System]] — follows `CameraSubject`.
- [[Status_Effects]] — temporary speed and health modifiers.
