---
aliases: [Luau LSP, luau-lsp, Luau Language Server]
tags:
  - roblox-dev
  - toolchain/editor
type: framework
last_updated: 2026-12-12
status: complete
---
# Luau LSP
> luau-lsp is a community language server that gives external editors (notably VS Code) Luau type checking, autocomplete and Roblox API awareness.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Studio ships its own script editor, but filesystem workflows ([[Studio_vs_Filesystem_Workflow]]) need an editor with equivalent intelligence. luau-lsp embeds the real Luau analyzer, so diagnostics follow the same rules as Studio's ([[Luau_Type_System]], [[Type_Checking_Modes]]). It adds Roblox-specific features: full API type definitions, `game:GetService` completion, and resolution of `require` calls into the instance tree.

## How it works
- **Type definitions**: the extension downloads current Roblox API definitions and documentation, so `Instance`, services and enums are typed. Definitions update with the engine.
- **Sourcemap**: because files on disk do not know their place in the DataModel, run `rojo sourcemap --watch default.project.json -o sourcemap.json` ([[Rojo]]). luau-lsp reads it to resolve `script.Parent.Foo` and `ReplicatedStorage.Shared.Foo` requires and to infer types of instance paths.
- **Package types**: [[Wally]] link modules hide types; running `wally-package-types` against the sourcemap restores them.
- **CLI mode**: `luau-lsp analyze` runs the checker headless, making it usable in [[GitHub_Actions_CI_CD]] with the same definitions and sourcemap.
- Settings include the platform, FFlag overrides, strict-mode defaults and an alias map for string requires.

## Example
```json
{
  "luau-lsp.sourcemap.enabled": true,
  "luau-lsp.sourcemap.rojoProjectFile": "default.project.json",
  "luau-lsp.platform.type": "roblox",
  "luau-lsp.types.roblox": true,
  "luau-lsp.diagnostics.strictDatamodelTypes": true,
  "luau-lsp.completion.imports.enabled": true
}
```
```bash
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src
```

## Gotchas and best practices
- Stale sourcemaps give false "unknown require" errors; keep `--watch` running or regenerate in CI before analysis.
- Add `--no-strict-dm-types` style options only if you rely on loose instance indexing; strict DataModel types catch many typos but flag dynamic child access (use `:WaitForChild` or casts).
- Use it together with [[Selene]] (bugs) and [[StyLua]] (layout); the language server does not replace either.
- Pin the extension and binary versions where reproducibility matters ([[Toolchain_Managers]]).
- Inline `--!strict` at the top of modules to opt in to the strictest checks per file; see [[Type_Refinement]] for narrowing patterns that satisfy it.
- Definition files must match the Roblox version; a stale download makes new APIs appear undefined.

## Related
- [[Rojo]] — produces the sourcemap.
- [[Luau_Type_System]] — the analysis engine behind diagnostics.
- [[Type_Checking_Modes]] — nocheck, nonstrict and strict.
- [[Selene]] — complementary lint tool.
- [[Studio_Plugins_Development]] — Studio-side tooling alternative.
