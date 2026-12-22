---
aliases: [Sound, SoundGroup, Audio API, AudioPlayer, Spatial Audio]
tags:
  - roblox-dev
  - engine/audio
type: api
last_updated: 2026-12-12
status: complete
---
# Sound and Audio API
> Classic `Sound` objects and `SoundGroup`s handle most playback, while the newer Audio API (`AudioPlayer`, `AudioEmitter`, `AudioListener`, wires and effects) provides a routable, graph-based mixer.

Up: [[MOC_Engine_DataModel]]

## Overview
Two systems coexist. The older model attaches a `Sound` to a part (3D, positional) or to `SoundService` or a GUI (2D) and optionally routes it through a `SoundGroup` for volume and effects. The newer Audio API, which Roblox has been rolling out as the long-term replacement, connects audio objects with `Wire` instances into a processing graph; check current docs for release state and legacy behavior ([[Historical_Engine_Changes]], [[Deprecated_APIs_and_Migrations]]).

## Key API
- **Sound**: `SoundId`, `Volume`, `PlaybackSpeed`, `Looped`, `TimePosition`, `Playing`, `Play`, `Stop`, `Pause`, `Ended`, `Loaded`, `IsLoaded`; 3D properties `RollOffMode`, `RollOffMinDistance`, `RollOffMaxDistance`.
- **SoundGroup**: parent group for `Sound.SoundGroup`; holds Volume and effects (`ReverbSoundEffect`, `EqualizerSoundEffect`, `CompressorSoundEffect`, and others).
- **SoundService**: `AmbientReverb`, `RespectFilteringEnabled`, `PlayLocalSound` (client UI sounds).
- **Audio API**: `AudioPlayer` (source with `Asset`), `AudioEmitter` (puts sound in the 3D world), `AudioListener` (the ears; place on the camera), `AudioDeviceOutput` (speakers), `AudioFader`, `AudioEqualizer`, `AudioReverb`, `AudioPitchShifter`, and more, connected with `Wire` (`SourceInstance`, `TargetInstance`).

## Example
```lua
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

-- Classic UI sound, preloaded
local click = Instance.new("Sound")
click.SoundId = "rbxassetid://0" -- replace
click.Volume = 0.5
click.Parent = SoundService
ContentProvider:PreloadAsync({ click })
click:Play()

-- Audio API: player -> emitter -> world
local player = Instance.new("AudioPlayer")
player.Asset = "rbxassetid://0"
player.Looping = true
local emitter = Instance.new("AudioEmitter")
local wire = Instance.new("Wire")
wire.SourceInstance = player
wire.TargetInstance = emitter
player.Parent = workspace.Speaker
emitter.Parent = workspace.Speaker
wire.Parent = workspace.Speaker
player:Play()
```

## Gotchas and best practices
- Sounds must load before they play on time. Preload critical ones with `ContentProvider:PreloadAsync` and check `IsLoaded` ([[Memory_Categories]] for audio memory).
- Audio assets are subject to moderation, permissions and privacy. You can only use assets you own or that are public; unapproved or unpermitted audio fails to load (watch Output for the load error).
- Playing a sound from the server replicates to all clients; play frequent effects (footsteps, hits) from the client to save bandwidth ([[Network_Performance]]).
- Clone short sounds for overlap or pool them ([[Object_Pooling]]); a single `Sound` plays one instance at a time.
- Keep a master `SoundGroup` per category (music, SFX, UI) so settings menus can adjust volume ([[Accessibility_and_Localization]]).
- Destroy finished sounds or reuse them ([[Instance_Lifecycle_and_Destroy]]).
- Too many simultaneous 3D sounds hurt performance on mobile ([[Rendering_and_Mobile_Performance]]).

## Related
- [[Historical_Engine_Changes]] — Audio API rollout.
- [[Deprecated_APIs_and_Migrations]] — legacy sound behavior.
- [[Object_Pooling]] — reuse sound instances.
- [[Accessibility_and_Localization]] — volume and caption options.
- [[Network_Performance]] — client-side effect playback.
- [[Memory_Categories]] — audio memory.
- [[Instance_Lifecycle_and_Destroy]] — cleanup of finished sounds.
