---
aliases: [Rojo, Rojo sync, rojo serve]
tags:
  - roblox-dev
  - toolchain/sync
type: framework
last_updated: 2026-12-12
status: complete
---
# Rojo
> Rojo maps a folder of files on disk onto the Roblox DataModel so you can edit in any editor, keep code in Git, and build place files from source.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Rojo is the de facto bridge between the filesystem and Studio. A `default.project.json` describes a tree of instances; each node is either a `$path` pointing to files or a `$className` with properties. `rojo serve` runs a live-sync server, and the Studio plugin connects to it and mirrors changes in. It is the foundation of nearly every professional workflow described in [[Studio_vs_Filesystem_Workflow]], and it pairs naturally with [[Wally]] for dependencies and [[Luau_LSP]] for editor intelligence.

## How it works
- **File naming** decides instance type: `Foo.luau` is a ModuleScript, `Foo.server.luau` a Script, `Foo.client.luau` a LocalScript (RunContext is set accordingly, see [[Script_RunContext]]). `init.luau` in a folder turns the folder into the script, with children nested beneath it. `.model.json` and `.meta.json` files add properties or non-script instances.
- **One-way sync** (disk to Studio) is the default and safest. Two-way sync exists for some instance types but is limited; scripts edited in Studio are not a source of truth unless you opt in to the newer sync features (check current docs).
- **Syncback** (`rojo syncback`) rebuilds a project folder from an existing place file, useful for migrating a Studio-only game onto the filesystem.
- **Build** (`rojo build -o game.rbxl`) produces a place or model file for CI, which [[GitHub_Actions_CI_CD]] and [[Open_Cloud]] can then publish.
- **Sourcemaps**: `rojo sourcemap --watch default.project.json -o sourcemap.json` feeds [[Luau_LSP]] so `require` paths and instance types resolve.

## Example
```json
{
  "name": "MyGame",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "Shared": { "$path": "src/shared" },
      "Packages": { "$path": "Packages" }
    },
    "ServerScriptService": {
      "Server": { "$path": "src/server" }
    },
    "StarterPlayer": {
      "StarterPlayerScripts": {
        "Client": { "$path": "src/client" }
      }
    },
    "Workspace": { "$className": "Workspace", "$properties": { "StreamingEnabled": true } }
  }
}
```

## Gotchas and best practices
- Pin the Rojo CLI version with a toolchain manager ([[Toolchain_Managers]]) and keep the Studio plugin in step; version mismatches cause confusing connect errors.
- Do not edit scripts in Studio while a sync session is live unless you know which side wins; unsaved Studio edits are overwritten.
- Non-script content (maps, UI built visually) usually stays in the place file or is exported as `.rbxm`; Rojo can merge a place file with synced code via `$path` to an `.rbxm`.
- Keep `Packages/` and `ServerPackages/` out of Git and restore them via [[Wally]] in CI.
- Instances not described in the project file are left alone in Studio, which is why a Rojo project coexists with hand-built content.
- Use [[ModuleScripts_and_require]] conventions (relative `require` with script.Parent or string aliases) consistently across the tree.

## Related
- [[Wally]] — installs packages into folders that Rojo maps.
- [[Luau_LSP]] — consumes Rojo sourcemaps.
- [[Studio_vs_Filesystem_Workflow]] — when to use Rojo versus Studio-only.
- [[GitHub_Actions_CI_CD]] — builds places with `rojo build`.
- [[Darklua]] — transforms output before sync or build.
- [[Script_RunContext]] — what the `.server`/`.client` suffixes map to.
