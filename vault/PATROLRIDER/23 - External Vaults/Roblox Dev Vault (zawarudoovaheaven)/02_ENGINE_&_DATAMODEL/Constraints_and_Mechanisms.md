---
aliases: [Constraints, LinearVelocity, AlignPosition, Hinge, Spring, BodyMovers Replacement]
tags:
  - roblox-dev
  - engine/physics
type: api
last_updated: 2026-12-12
status: complete
---
# Constraints and Mechanisms
> Constraints join assemblies and drive them with forces; the mover constraints (`LinearVelocity`, `AlignPosition`, `VectorForce` and others) replace the deprecated BodyMovers.

Up: [[MOC_Engine_DataModel]]

## Overview
Constraints connect `Attachment` instances on different parts. They are the supported way to build hinges, doors, vehicles, ropes and any controlled motion, and they work with the [[Physics_Engine]] and [[Network_Ownership]] correctly. `BodyVelocity`, `BodyPosition`, `BodyGyro` and `BodyForce` are legacy; see [[Deprecated_APIs_and_Migrations]].

## Key API
- **Joints**: `HingeConstraint` (Actuator Servo/Motor), `BallSocketConstraint`, `PrismaticConstraint`, `CylindricalConstraint`, `WeldConstraint` ([[Assemblies_and_Anchoring]]).
- **Distance**: `SpringConstraint`, `RopeConstraint`, `RodConstraint`.
- **Movers**: `LinearVelocity` (target velocity; Vector, Line, or Plane mode), `AngularVelocity`, `AlignPosition` (move to a point or other attachment), `AlignOrientation` (rotate to a target), `VectorForce`, `LineForce`, `Torque`.
- **Common settings**: `MaxForce`, `MaxVelocity`, `Responsiveness`, `RigidityEnabled`, `ApplyAtCenterOfMass`, `RelativeTo` (World or Attachment0/1).

## Example
```lua
local part: BasePart = workspace.Drone
local attach = Instance.new("Attachment")
attach.Parent = part

local pos = Instance.new("AlignPosition")
pos.Mode = Enum.PositionAlignmentMode.OneAttachment
pos.Attachment0 = attach
pos.Position = Vector3.new(0, 30, 0)
pos.MaxForce = 50000
pos.Responsiveness = 30
pos.Parent = part

local ori = Instance.new("AlignOrientation")
ori.Mode = Enum.OrientationAlignmentMode.OneAttachment
ori.Attachment0 = attach
ori.CFrame = CFrame.Angles(0, math.rad(90), 0)
ori.MaxTorque = 50000
ori.Parent = part
```

## Gotchas and best practices
- Always set a finite `MaxForce` in proportion to mass; huge values or infinite force with low mass destabilize ([[Physics_Engine]]).
- Movers do nothing on anchored parts or sleeping-and-unaffected assemblies. Both ends must be unanchored for joints, unless one end is intentionally fixed.
- Constraints on the same part from different owners can produce jitter; in games with players, set ownership explicitly ([[Network_Ownership]]).
- Prefer `Responsiveness` tuning to magic numbers; test at several mass scales.
- Disable (`Enabled = false`) rather than destroy a constraint you will reuse; see [[Instance_Lifecycle_and_Destroy]].
- Many active constraints cost simulation time ([[Physics_Performance]]).
- Characters use Humanoid movement; applying `LinearVelocity` to them requires care with state ([[Humanoid_and_Characters]]).
- Motion math is easier with [[CFrame_Math]] for target offsets.

## Related
- [[Physics_Engine]] — the solver acting on constraints.
- [[Assemblies_and_Anchoring]] — what constraints connect.
- [[Network_Ownership]] — who simulates the mechanism.
- [[Deprecated_APIs_and_Migrations]] — BodyMovers retirement.
- [[Physics_Performance]] — cost of many constraints.
- [[CFrame_Math]] — computing targets.
- [[Humanoid_and_Characters]] — characters and forces.
