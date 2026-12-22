---
tags: [reference, roblox, tooling]
created: 2026-11-13
updated: 2026-11-14
---
# Roblox File and Studio Tricks
> [!info] What this is
> Practical tricks for reading Roblox place and model files outside Studio, moving content into an open Studio, and working around Studio limits.

## Tools (external, install them yourself)
- **Python 3** with `lz4` and `zstandard` for quick binary-format work. Use `python -I` when running scripts that read untrusted files.
- **FFmpeg** for contact sheets and frame grabs.
- **Lune** (Luau runtime, installed through Aftman; run `aftman trust lune-org/lune` before `aftman add --global`) to read and write Roblox files from outside Studio.
- The helper scripts named below (dump, attribute and keyframe readers) are the author's own throwaway tools and are **not shipped** with this vault. The notes keep their ideas so you can write your own.

## Reading a .rbxl / .rbxm (place and model files)
- **Binary format:** the file starts with `<roblox!`. It is made of chunks (INST, PROP, PRNT), compressed with LZ4 or **zstd** (zstd starts with `28 B5 2F FD`). A plain text reader can't open it.
- **Best: Lune.** `roblox.deserializePlace(fs.readFile(p))` gives you a full DataModel. Clone subtrees into a Folder, then `roblox.serializeModel({root})` writes a model file.
  - Gotcha: reading an empty Content property (`AnimationId`) throws "missing default value". Wrap it in pcall.
  - Gotcha: Lune 0.11 throws on reading **Content** properties (Decal.Texture, MeshId, Sky textures, AnimationId) even when set, and on `BasePart.Position` (use `CFrame.Position`). Pull asset IDs with a small separate parser instead. Never let a helper return nothing into `tostring()`.
  - A model file is always read as a model; calling `deserializePlace` on it "succeeds" and returns an empty Workspace.
- Quick and dirty: a Python parser for INST/PROP/PRNT strings (Name, Source, textures).
- **Useful dumps to write for yourself:** a tree dump with scripts; a VFX property dump (emitter, beam, trail and light values as hex colours and `time:value` sequences); an attribute reader that decodes `*_Curve` attribute blobs; a keyframe reader that prints each KeyframeSequence's changed poses and a per-keyframe motion score (peaks are hits, dashes, whip pans); and a MeshPart lister (position, rotation, size vs InitialSize, SurfaceAppearance IDs).
- **Cheap reading of big VFX dumps:** strip default properties, shorten sequences, hide curve blobs, then print one line per emitter (colours, size start^peak>end, lifetime, speed, attributes). This cuts a 1 MB tree to about 40 %.
- Video frames: `ffmpeg -i in.mp4 -vf "fps=2,scale=960:-1,tile=4x3" sheet_%02d.jpg` makes contact sheets that are cheap to view. Without PIL, ffmpeg (`scale,pad,tile` or `hstack`) also builds contact sheets.
- Blender imports: run Blender headless with a script that imports each FBX into an empty scene and lists per-mesh tris, materials, dimensions, vertex groups, shape keys, bones and actions. Watch for duplicated `.001` meshes doubling the triangle count.

## Studio MCP tips
- **`screen_capture` skips BillboardGuis:** ScreenGuis and SurfaceGuis show, billboards never do. To screenshot them, mirror each into a temporary ScreenGui each frame: position = `cam:WorldToViewportPoint(adornee.WorldPosition)`, size = studs x `ViewportSize.Y / (2*d*tan(FOV/2))`. The first key sent right after Play starts can be lost to focus.
- **Scrub a KeyframeSequence in edit mode:** `RegisterKeyframeSequence` then `LoadAnimation`, `Play(0,1,0)`, set `TimePosition`, then `Animator:StepAnimations(0)`. Works on Humanoid and AnimationController rigs; read world positions per frame or take a screenshot. Stop the tracks before a playtest.
- **Freeze a playtest frame:** a client helper waits for `track.TimePosition`, then `AdjustSpeed(0)` on every track and `TimeScale = 0` on emitters, take the screenshot, resume.
- **Quick pose preview in edit mode:** load the model, for each Pose set `motor.C0 = motor.C0 * pose.CFrame`, take a screenshot, then delete the preview.
- The MCP `screen_capture` during a playtest shows the game view. Good for proof shots mid-cutscene.
- Shell gotcha: some shells fail with odd exit codes for a while; just retry. Running `wc` per file on 1,000+ files in Git Bash is very slow; use Python.

## Moving instances into an open Studio (no clicks)
1. Use Lune to write the instances out as a model file.
2. Copy that file into the Studio content folder: `%LOCALAPPDATA%\Roblox\Versions\<version>\content\x.rbxm`. The right folder is the version folder that contains `RobloxStudioBeta.exe`; the newest folder may be the player instead.
3. Run `game:GetObjects("rbxasset://x.rbxm")` through the MCP `execute_luau`, parent the result, then delete the copy. A 450 KB map loaded in one call.
4. If `execute_luau` errors partway through a multi-step edit, earlier moves stay applied, so check the state before rerunning.
- (Older route, now blocked: serving a base64 copy over a localhost HTTP server and reading it with `HttpService:GetAsync`. Studio's assistant HTTP allowlist rejects localhost.)

## Studio limits found
- `StarterPlayer.GameSettingsAvatar` can't be read or set from scripts (RobloxScript capability). To force R6, either set Game Settings by hand or spawn players from script:
  - `Players.CharacterAutoLoads = false`
  - `Players:CreateHumanoidModelFromDescription(GetHumanoidDescriptionFromUserId(id), R6)`
  - put the result in StarterPlayer as `StarterCharacter`, call `LoadCharacter()`, then remove it. This keeps StarterCharacterScripts and Animate. Respawn on `Died`.
- **Animations from someone else's file:** the IDs won't play. `KeyframeSequenceProvider:RegisterKeyframeSequence(seq)` gives a temporary ID that works in **Studio playtests only**. For a live game, publish the sequence.
- **R6 animations do nothing on R15 avatars:** the track "plays" with no error. Check the Pose names (Torso/Left Arm = R6).
- `save_place` on a **never-saved** place returns NeedsUserAction: save once by hand with File > Save to File or Save to Roblox.
