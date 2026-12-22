# 25 Audio

Sound is the cheapest immersion in the medium and the first thing cut from a
solo project. A game with three good sounds feels finished. A game with a
soundtrack and no impact sounds does not.

## The pieces

| Object | Job |
|---|---|
| `Sound` | One clip, 3D or 2D depending on parent |
| `SoundGroup` | Bus for volume, effects and ducking |
| `SoundService` | Global settings, listeners |
| `AudioPlayer`, `AudioEmitter`, `AudioListener` | Newer audio object model |
| `EqualizerSoundEffect`, `ReverbSoundEffect`, `DistortionSoundEffect`, `ChorusSoundEffect`, `FlangeSoundEffect`, `CompressorSoundEffect` | Effects on a group or sound |
| `Sound.PlaybackSpeed`, `TimePosition`, `Volume`, `RollOffMode`, `RollOffMaxDistance` | Per-sound control |

A `Sound` parented to a part in `Workspace` is positional. A `Sound` parented to
`SoundService`, or a `Sound` with `SoundService.RespectFilteringEnabled` and no
3D parent, plays as 2D. Position matters: parenting to `SoundService` is how you
get UI and music audio that does not fade with distance.

The newer `AudioPlayer` / `AudioEmitter` / `AudioListener` objects are the
current direction; `Sound` remains supported. Do not mix both models in one
system without a reason. Check `best-practices.json` before starting a new audio
system.

## The limits

From the audio assets documentation (checked 2026-12-16):

- Under **20 MB** per file.
- Under **7 minutes** duration.
- **2,000** free audio imports per 30 days for ID-verified accounts, **100** for
  unverified.

Consequences: a two-minute music loop is fine, a full soundtrack is not. Trim,
loop and reuse.

## Groups and ducking

Every sound should belong to a group, and every group should be one of a small
set the player can control:

- `Music`
- `SFX`
- `UI`
- `Voice` (if any)
- `Ambience`

Then expose three sliders, not thirty. Ducking means lowering music when a
voice line or an important cue plays:

```lua
-- client: duck music while a voice line plays
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local music = SoundService:WaitForChild("MusicGroup")
local voice = SoundService:WaitForChild("VoiceGroup")

local function duck(on: boolean)
	TweenService:Create(music, TweenInfo.new(0.3), {
		Volume = on and 0.25 or 1,
	}):Play()
end

voice:GetPropertyChangedSignal("Volume"):Connect(function()
	-- real projects trigger this from the voice line's Playing state
end)
```

Simpler and more reliable: play the voice line, tween the music group down,
wait for `Sound.Ended`, tween it back. One function, one connection, cleaned up
when it finishes.

## 3D sound

- `RollOffMode`: `Inverse`, `Linear` or `LinearSquare`. Inverse sounds natural
  but never fully silent; Linear gives you a hard cutoff you can control.
- `RollOffMinDistance` and `RollOffMaxDistance` decide the audible radius. A
  pickup sound at 200 studs is noise for everyone else.
- `EmitterSize` on newer audio objects spreads the source, which helps large
  machines sound large.
- Audio occlusion is limited. Do not promise "sound behind walls" unless you
  test it.

## Music

- Loop points matter. A track that clicks on loop is worse than no music.
- Crossfade between tracks by tweening two `Sound` volumes, not by stopping one
  and starting another.
- Do not start music on the first frame of joining; wait until the player has
  loaded, or it plays over the loading screen.
- Music that reacts to gameplay (combat layer, low-health layer) is a nice
  second-week feature, not a launch feature.

## Licensing

This is where free games get into trouble.

- Creator Store audio is licensed for Roblox. It cannot be exported to another
  engine, and some tracks have their own terms.
- Freesound is mixed: CC0 is safe, CC BY needs credit, CC BY-NC is not usable in
  a monetised game.
- BBC Sound Effects is non-commercial and formal-education only.
- "Free" packs that require attribution need a credits screen that actually
  exists.
- Record every track in `vault/04 Art/Asset Tracker.md` with source and licence.
  An untracked track is a takedown waiting to happen.

## Performance

- Each playing `Sound` costs memory, and streaming a large file costs bandwidth.
  Keep music to one or two tracks at a time.
- Reuse the same impact sound with randomised `PlaybackSpeed` and `Volume`
  instead of shipping ten variants.
- Do not create a new `Sound` per hit. Create one per weapon or per pool, and
  call `:Play()`.
- Effects on many sounds at once are expensive. Prefer one effect on a group.

## Code

```lua
-- server or client: one pooled impact sound, reused, randomised
local function makeImpact(parent: Instance): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://<your_id>"
	sound.Volume = 0.5
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMaxDistance = 60
	sound.Parent = parent
	return sound
end

local impact = makeImpact(workspace)

local function playImpact()
	impact.PlaybackSpeed = 0.92 + math.random() * 0.16
	impact:Play()
end
```

Replace the placeholder. Never ship an id you did not upload.

## Do this now

Take your core action and give it three layers: a transient (the hit), a body
(the material), and a tail (the space). Play it ten times in a row. If it
annoys you by the third, it will annoy players by the hundredth.

## Failure modes

- Everything at full volume, so nothing is important.
- A 3D sound parented to `SoundService`, so it plays at constant volume
  everywhere.
- `RollOffMaxDistance` left at default, so distant pickups are audible across
  the map.
- New `Sound` instances per hit, leaking and hitching.
- Music that clicks on loop.
- Unlicensed audio from a "free" pack.
- No volume settings, so players mute the game entirely.

Handoff: `skills/roblox-sound-design` for the full reference, chapter 22 for
atmosphere, `RESOURCES.md` for licensed audio sources.
