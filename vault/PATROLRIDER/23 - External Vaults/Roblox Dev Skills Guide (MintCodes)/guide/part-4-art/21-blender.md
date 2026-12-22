# 21 The Blender pipeline

A model is done when it imports at the right size, with the right collision, under the triangle ceiling, and with a licence you can show. Modelling is the fun part. The pipeline decides whether the model survives Studio.

## 1 unit = 1 stud

Pick one convention and enforce it: one Blender unit is one stud. Set it before you model, in the Properties editor under Scene, Units, with Unit System set to None. After that a 7 unit cube is a 7 stud door, and the number you typed is the number players walk through.

Put a reference block in the scene, 5 to 6 studs tall, standing where a character would stand. The same block goes next to the import in Studio. Scale errors are obvious against a body, invisible against nothing.

When an import lands exactly 100 times too big or too small, the unit setting is wrong. Fix the export and re-import. Resizing the MeshPart in Studio hides the bug, leaves the collision wrong, and the next asset from that file repeats it.

## The geometry rules

The General specifications page on the Creator Hub is four lines long and absolute. Individual meshes cannot exceed 20,000 triangles. Geometry must be watertight, with no exposed holes or backfaces. Meshes must be in quads where possible, no N-gons. Nothing can be zero thickness; every mesh needs volume.

The 20,000 figure is a ceiling, not a target. `references/platform-limits.md` records it against that page and gives the working numbers: a normal prop at 2,000 to 5,000 triangles, a hero asset at 10,000 only if you can defend the decision, background dressing in the hundreds.

| Asset role | Triangles | Notes |
|---|---:|---|
| Background dressing | 200 to 800 | Repeated, seen at distance |
| Normal prop | 2,000 to 5,000 | Held or walked past |
| Hero asset | up to 10,000 | Justify it in the asset card |
| Hard ceiling | 20,000 | Per individual mesh |

Split buildings into modular pieces instead of building one giant mesh. A mesh at the ceiling culls badly, cannot be reused, and cannot be fixed without remodelling.

If the asset is rigged for chapter 24, freeze the bones and set scale to 1, 1, 1 and rotation to 0, 0, 0, with no more than four bone influences per vertex and none on the root. Rigging rules that arrive broken are expensive to find six chapters later.

## UVs and PBR

Unwrap with seams on undersides and backs where nobody looks, and keep texel density even across the asset. Uneven density is the defect players notice without being able to name.

Texture sizes: PNG, 1024 by 1024 for a prop, 256 or 512 for anything repeated or distant, larger only for a hero asset seen up close. Keep dimensions power of two. A flat colour asset can skip textures entirely and use part colour and material, which is cheaper and often cleaner for a stylised game.

Decide on PBR early, because it changes what you export. A `MeshPart` takes a `SurfaceAppearance` with five maps: colour, normal, roughness, metalness and an emissive mask, per the PBR textures page. Keep every map from the same source set. A normal map borrowed from another asset is the haunted lighting bug, and relighting will not fix it.

## Export settings

```text
# Blender, File > Export > FBX
Limit to Selected Objects:  on
Transform > Apply Scalings: FBX Unit Scale
Forward:                    Z Forward
Up:                         Y Up
Embed textures:             off (upload maps separately, keep the ids)
```

`Apply Scalings: FBX Unit Scale` is what the Blender page currently recommends, with every other scale value left at 1.0. Older tutorials use a transform scale of 0.01 or a scene unit scale of 0.01. All three can work. Pick one, write it down, and never mix them inside one project. The same page notes that glTF imports without the scaling setup at all, useful if FBX keeps fighting you.

Export to a versioned filename, `exports/crate_v3.fbx`. Never overwrite the only known good export.

## Import, collide, texture

Studio's Importer takes the FBX and previews it. Check the size against the character block before you accept, and check orientation. Then set collision per need, not by default:

| `CollisionFidelity` | Use for | Cost |
|---|---|---|
| `Box` | Crates, walls, repeated background | Cheapest, corners may float |
| `Default` | Simple, roughly boxy props | Cheap, can block doorways |
| `Hull` | Rocks, convex props | Fills concavities |
| `PreciseConvexDecomposition` | Stairs, ramps, cover | Heaviest, use sparingly |

```lua
-- Studio Command Bar, with the imported meshes selected
for _, part in Selection:Get() do
	if part:IsA("MeshPart") then
		part.CollisionFidelity = Enum.CollisionFidelity.Box
		part.CanTouch = false
		part.CanQuery = true
		print(part.Name, part.Size, part.CollisionFidelity)
	end
end
```

Current Studio also lists `Tunable`, the same decomposition with precision settings; reach for it last.

Then add the `SurfaceAppearance` and paste the uploaded map ids. Do this in Studio and leave it alone: the PBR textures page notes that map properties generally cannot be changed by scripts at runtime, because the engine pre-processes them. A plan to swap a ColorMap mid-round is a plan that will not run.

Playtest on foot: walk into it, jump on it, look at it from gameplay camera distance, not editor close-up.

## Licence checks

Before upload, not after. Original work: keep the .blend as proof. Commissioned work: get game use and modification in writing. Library assets: open the specific asset page. Poly Haven is largely CC0, which is not the same as "this asset is CC0 today"; ambientCG works the same way. No licence found means do not ship it.

Record the source, the licence and a screenshot of the terms next to the asset, along with stud size, triangle count, texture sizes, collision setting and asset ids. An asset you cannot trace is an asset you cannot replace when it is moderated or the artist leaves.

## Do this now

Import a one unit cube and a 5.5 stud character block in the same FBX. Measure both in Studio against a default avatar standing beside them. If the cube is not one stud, fix the export setting now, before you model anything you care about.

## Failure modes

- The 100 times scale error, fixed by resizing the part instead of the export.
- Pivot at the world origin, so a door swings through a wall.
- Unapplied transforms: the mesh jumps when grouped or scripted.
- N-gons and open backs that render dark or invisible.
- Interior geometry and hidden faces left in, doubling the triangle count.
- A 4096 map on a background prop: load time and memory for no visible gain.
- Precise collision on every rock, or box collision on a staircase.
- `SurfaceAppearance` maps written at runtime, which do nothing.
- An asset shipped on an assumed licence.
- No .blend saved, so every fix means remodelling from the FBX.

## Handoff

Materials and lighting: chapter 22 and `skills/roblox-lighting-atmosphere`. Rigs that need to pose: chapter 24 and `skills/roblox-animation`. The full checklist, asset card and Open Cloud upload guardrails: `skills/blender-to-roblox-assets`.
