---
aliases: [CFrame, Coordinate Frame, CFrame Composition]
tags:
  - roblox-dev
  - engine/math
type: concept
last_updated: 2026-12-12
status: complete
---
# CFrame Math
> A `CFrame` is a position plus a 3x3 rotation matrix; multiplying CFrames composes transforms, which is the core of placing, aiming and parenting things in 3D.

Up: [[MOC_Engine_DataModel]]

## Overview
CFrames describe where something is and how it faces. They are immutable value types. Their `Position`, `LookVector`, `RightVector` and `UpVector` are derived from the matrix. Vector math itself uses `Vector3` ([[Vector_Type_and_Library]]), and all values are doubles in Luau but stored as floats in engine properties ([[Number_Precision_and_Math]]).

## How it works
- **Constructors**: `CFrame.new(x, y, z)`, `CFrame.lookAt(at, lookAt, up?)` (preferred over the legacy two-argument `CFrame.new(pos, lookAt)`), `CFrame.Angles(rx, ry, rz)` (radians), `CFrame.fromOrientation(rx, ry, rz)` (YXZ order), `CFrame.fromAxisAngle`.
- **Composition**: `a * b` applies `b` in `a`'s local space. `cf * Vector3` transforms a point; `cf:VectorToWorldSpace(v)` rotates only.
- **Space conversion**: `ToObjectSpace(other)` gives `other` relative to `self`; `ToWorldSpace(rel)` is the inverse. `PointToObjectSpace(p)` and `PointToWorldSpace`.
- **Inverse**: `cf:Inverse()`. `a:ToObjectSpace(b) == a:Inverse() * b`.
- **Interpolation**: `a:Lerp(b, alpha)` interpolates position and rotation; use for smooth transitions. `ToOrientation()` returns YXZ Euler angles.
- **Extraction**: `cf.Position`, `cf.Rotation` (CFrame without position), `GetComponents()`.

## Example
```lua
-- Place a sensor 3 studs in front of a part, facing the same way
local function frontOf(part: BasePart, dist: number): CFrame
	return part.CFrame * CFrame.new(0, 0, -dist)
end

-- Aim a turret yaw only
local function aimAt(turret: BasePart, target: Vector3)
	local flat = Vector3.new(target.X, turret.Position.Y, target.Z)
	turret.CFrame = CFrame.lookAt(turret.Position, flat)
end

-- Position relative to a moving platform
local rel = platform.CFrame:ToObjectSpace(player.Character:GetPivot())
-- later:
player.Character:PivotTo(platform.CFrame * rel)
```

## Gotchas and best practices
- Multiplication is not commutative: `a * b ~= b * a`. Read it as "start at `a`, then move by `b` in `a`'s axes".
- Euler angle order matters. `CFrame.Angles` composes X then Y then Z in local terms, while `fromOrientation` and `ToOrientation` use YXZ, so mixing them yields wrong results.
- `lookAt` with a direction parallel to `up` degenerates; provide a different `up` vector.
- Repeatedly composing CFrames accumulates error and the matrix drifts out of orthonormal; use `:Orthonormalize()` or rebuild periodically.
- Prefer `PivotTo` and `GetPivot` for Models ([[Assemblies_and_Anchoring]]).
- `Lerp` takes the short rotational path; for angular velocity-limited rotation use [[Constraints_and_Mechanisms]] (`AlignOrientation`) or quaternion-style stepping.
- For smooth easing between states, use [[TweenService]].
- Avoid creating CFrames inside hot loops where one can be reused ([[Luau_Micro_Optimizations]]).

## Related
- [[Vector_Type_and_Library]] — Vector3 math underpinning CFrame.
- [[Number_Precision_and_Math]] — float error and drift.
- [[Assemblies_and_Anchoring]] — moving whole assemblies.
- [[TweenService]] — easing CFrames.
- [[Camera_System]] — camera CFrame usage.
- [[Raycasting_and_Spatial_Queries]] — building rays from CFrames.
- [[Constraints_and_Mechanisms]] — physical alignment.
