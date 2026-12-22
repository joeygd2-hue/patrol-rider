# 23 VFX

An effect is not a sprite. It is a stack: shape, motion, light, sound, timing.
Get the timing right and a plain sprite reads as a hit. Get it wrong and a
detailed flipbook reads as mush.

## What Roblox actually gives you

- `ParticleEmitter`: 2D sprites, optionally animated as a flipbook. The emitter
  must be parented to a `BasePart` or an `Attachment`.
- `Beam`: a textured ribbon between two attachments.
- `Trail`: a ribbon following a moving attachment.
- `Highlight`: an outline, not a particle effect.
- `PointLight`, `SpotLight`, `SurfaceLight`: light, which is a separate cost.
- Post effects in `Lighting`: `BloomEffect`, `BlurEffect`,
  `ColorCorrectionEffect`, `DepthOfFieldEffect`.

There are no custom shaders and no fluid volumes. Every effect is built from
those pieces, texture work, and timing.

## Anatomy of a look

| Property | What it decides |
|---|---|
| `Texture` | The sprite. Most of the visual identity |
| `Rate` | Particles per second. 0 for bursts |
| `Lifetime` | Seconds alive. The engine caps it at 20 |
| `Speed` and `SpreadAngle` | Direction and cone width |
| `Size` and `Transparency` (NumberSequence) | Fade and growth over life |
| `Color` (ColorSequence) | Colour ramp, including fade to black for fire |
| `LightEmission` | How much it ignores scene lighting |
| `LightInfluence` | How much scene light tints it |
| `Acceleration` | Gravity and wind on each particle |
| `Drag` | How fast particles lose half their speed |
| `ZOffset` | Layer in front of or behind the parent |
| `Squash` | Stretch on one axis; turns a sparkle into rain |

Two rules that fix most flat-looking effects:

1. **Fade with `Transparency`, not with colour.** A particle that never reaches
   transparency 1 pops out.
2. **End with `Size` at 0 or the particle removed.** Large soft sprites cost
   fill rate even when nearly invisible.

## Shape before colour

Build the effect in white at 50 percent opacity. If the silhouette does not
read, colour will not save it. Only after the shape and timing work should you
add colour, glow and texture detail.

Timing reference for common effects:

| Effect | Total | Notes |
|---|---|---|
| Hit spark | 0.15 to 0.3s | One burst, fast falloff |
| Pickup | 0.2 to 0.4s | Small, bright, upward drift |
| Explosion | 0.5 to 0.9s | Flash, core, debris, ring |
| Ability cast | 0.3s wind-up, 0.2s release | Charge with inward shape, then burst |
| Ambient | Continuous, low rate | Small, slow, cheap |

## Layering a hit

1. Flash: a `PointLight` at intensity 3 for 0.08s, or a `Neon` sphere that
   scales up and fades over 0.12s.
2. Core burst: emitter with `Rate = 0`, `:Emit(8)`, life 0.25s, high
   `LightEmission`.
3. Debris: second emitter, life 0.7s, downward `Acceleration`, wider spread.
4. Ring: a flat `Disc` emitter, or a `Cylinder` part fading outward.
5. Sound: one short sample, pitch randomised per play.
6. Camera: a tiny shake, capped so it never disorients.

Four to six layers is the ceiling for a common hit. A boss attack can be more,
but only one boss at a time.

## Flipbooks

A flipbook animates the texture over the particle's lifetime, which is how you
get an explosion or a splash without a mesh.

- Layouts: `Grid2x2`, `Grid4x4`, `Grid8x8`, or `Custom` with `FlipbookSizeX`
  and `FlipbookSizeY`.
- `FlipbookFramerate` is a `NumberRange`, so each particle can play at a
  slightly different speed. Randomising it is what stops a burst looking like
  a loop.
- `FlipbookStartRandom` hides repetition.
- `FlipbookMode` picks loop, one-shot or ping-pong.
- Sprite sheets need transparent gaps between frames or mip filtering bleeds
  neighbours into each frame.

Memory: unique flipbook textures are held in memory, and clients low on memory
deactivate them. Reuse one sheet across effects, keep sheets at 512 or 1024,
and prefer fewer unique animated effects on mobile.

## Performance

- Mobile culls particles far sooner than desktop. If distant particles flicker,
  lower `Rate`, shorten `Lifetime`, and use fewer emitters over a smaller area.
- `Rate` multiplies with emitter count and with the number of parts hosting
  emitters. Rain over a large map is the classic killer.
- Transparent overdraw is the real cost: many large soft sprites stacked in
  front of the camera.
- One light per effect is fine. Ten on screen forces lighting work you can see
  in the MicroProfiler.
- `Beam.Segments` of 10 is usually enough. Fifty is not five times better.
- Disable emitters when the effect is off screen.

## Where the textures come from

- `ParticleEmitter` textures are ordinary PNGs with alpha, uploaded as assets.
- Free sprite packs exist: Kenney's particle pack is CC0, there are MIT-licensed
  pixel packs, and DevForum threads share packs with varying permission. Record
  the licence and a screenshot of the permission post.
- Author your own where it matters: smoke, magic and stylised fire are easy to
  paint and hard to find consistently.
- Never rip sprites from another game. A texture is an asset like any other.

`RESOURCES.md` lists the sources with their licences.

## Code

```lua
-- client or server: one burst at a position, cleaned up automatically
local Debris = game:GetService("Debris")

local function burst(position: Vector3, texture: string, count: number)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.25, 0.4)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = 1
	emitter.Parent = anchor
	emitter:Emit(count)

	Debris:AddItem(anchor, 1)
end

burst(Vector3.new(0, 5, 0), "rbxassetid://<your_id>", 8)
```

Replace the placeholder id with your own upload. A placeholder either fails
silently or renders someone else's texture.

## Do this now

Take one action in your game and give it the six-layer recipe with the timing
table above. Then play it on the phone preset and remove the layer you miss
least when it is off.

## Failure modes

- All layers start on the same frame with the same duration. Stagger by 0.02
  to 0.08s.
- Particles never fully fade, so they pop.
- `LightEmission = 1` on smoke, which should receive scene light.
- A flipbook sheet without gaps, so frames bleed at distance.
- Twenty emitters on one part instead of five emitters doing five jobs.
- Effects that only read with sound.
- A client playing the effect before the server confirms the hit.

Handoff: `skills/roblox-vfx-particles` for the full property reference,
chapter 26 for the frame budget, `RESOURCES.md` for licensed texture sources.
