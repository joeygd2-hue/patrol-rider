---
aliases: [Darklua, darklua transformer]
tags:
  - roblox-dev
  - toolchain/build
type: framework
last_updated: 2026-12-12
status: complete
---
# Darklua
> Darklua is a configurable Lua/Luau code transformer that rewrites sources through named rules: converting requires, bundling, renaming and minifying.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Darklua parses code, applies an ordered list of **rules**, and writes the result. In Roblox projects its most common jobs are: converting string or path-style requires into instance-based requires ([[ModuleScripts_and_require]]) so code written for a filesystem works inside Studio; bundling a module graph into a single file; and removing comments, dead code or type annotations when you need smaller output. It runs as a step before [[Rojo]] builds, with the transformed folder as Rojo's `$path`.

## How it works
- Config in `.darklua.json` (or JSON5/YAML): a `rules` array, a `generator` (`readable`, `dense`, `retain_lines`) and optional `bundle` settings.
- `darklua process src out` transforms a file or directory. Add `--watch` for a development loop.
- Useful rules: `convert_require` (path to Roblox instance expressions, with a Rojo sourcemap as input), `remove_comments`, `remove_types`, `inject_global_value`, `remove_unused_variable`, `rename_variables` and `compute_expression`.
- `inject_global_value` can bake build flags (like `DEBUG = false`) into code, enabling dead-branch elimination without runtime cost; this complements [[Luau_Compiler_Optimizations]], which already folds constants but cannot see build metadata.
- Bundling resolves requires statically, so dynamic `require(variable)` cannot be bundled.

## Example
```json
{
  "generator": "retain_lines",
  "rules": [
    "remove_comments",
    "remove_empty_do",
    {
      "rule": "convert_require",
      "current": { "name": "path", "sources": { "@pkg": "./Packages" } },
      "target": { "name": "roblox", "rojo_sourcemap": "./sourcemap.json" }
    },
    { "rule": "inject_global_value", "identifier": "DEBUG", "value": false }
  ]
}
```

## Gotchas and best practices
- Transformation changes line numbers unless you use `retain_lines`, which affects error traces and [[Script_Profiler]] output; prefer it for anything shipped.
- Minifying Roblox code gives little size benefit and hurts debuggability; the game is not downloaded as source text. Minify only for distributing libraries or for obfuscation (which is weak protection; see [[Server_Authority]]).
- Keep generated output out of Git; produce it in [[GitHub_Actions_CI_CD]].
- Pin the binary with [[Toolchain_Managers]]; rule names and options evolve.
- Run [[Luau_LSP]] analysis on the source tree, not the transformed output.
- Check current docs for the full rule list before relying on a rule name.

## Related
- [[Rojo]] — consumes Darklua output.
- [[ModuleScripts_and_require]] — the require model being converted.
- [[Luau_Compiler_Optimizations]] — optimizations already done by the compiler.
- [[roblox-ts]] — a different, language-level compiler path.
- [[Toolchain_Managers]] — pins the binary.
