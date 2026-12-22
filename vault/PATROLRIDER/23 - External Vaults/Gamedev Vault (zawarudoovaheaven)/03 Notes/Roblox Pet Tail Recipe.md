---
tags: [note, roblox, rig, recipe]
created: 2026-11-13
updated: 2026-11-13
---
# Roblox Pet Tail Recipe
> [!info] Learned from a community cat rig. Works for tails, ears, capes, tentacles.

## Build
1. N small Parts (cat: 15 × 0.3³ cubes). Set **Massless = true, CanCollide/CanQuery/CanTouch = false**.
2. Motor6D `Torso → Seg1` with C0 at the attach point (cat: (0, -0.8, 0.5)).
3. Each next joint `SegN-1 → SegN`: C0 = (0,0,+half), C1 = (0,0,-half). Add the same rotation to C0 and C1 (cat: 90° X) to pick which local axis means "swing sideways".
4. Keep the Motor6Ds in one `Welds` folder under HRP; nest the parts for a tidy Explorer.

## Animate
- Travelling wave: small base amplitude (±4°) growing toward the tip (±14° idle, ±39° run), each link a few frames behind the one before it.
- Leave the last segment static; it just rides the one before.
- Idle and run should share joint names so any R6 clip with the same Pose names drives it.

## Look
- Fabric material, pastel colour, its own `Highlight` with **FillTransparency negative (-1.7)** for a soft neon glow; tween FillColor slowly (1.7 s, reverse, infinite) for a pulse.
- Max 31 Highlights render at once: fine for a hero, not for crowds.
