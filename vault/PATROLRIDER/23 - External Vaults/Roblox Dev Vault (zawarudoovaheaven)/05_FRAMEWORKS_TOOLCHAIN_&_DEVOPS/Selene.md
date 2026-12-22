---
aliases: [Selene, selene linter, selene.toml]
tags:
  - roblox-dev
  - toolchain/lint
type: framework
last_updated: 2026-12-12
status: complete
---
# Selene
> Selene is a Rust-based linter for Lua and Luau that knows the Roblox standard library and catches bugs, unused code and deprecated API use.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Selene performs static analysis without type inference: it finds unused variables, shadowing, undefined globals, empty blocks, suspicious comparisons and use of deprecated Roblox APIs. It complements, rather than replaces, the type checker built into [[Luau_LSP]] (see [[Type_Checking_Modes]]). Pair it with [[StyLua]] so lint rules never argue about formatting.

## How it works
- `selene.toml` at the repo root selects a **standard library**. Setting `std = "roblox"` loads definitions of Roblox globals; the std file is generated with `selene generate-roblox-std` and kept up to date as the API changes.
- Each lint has a default level (`allow`, `warn`, `deny`) that you override under `[lints]`. Config for individual lints, such as `unused_variable` ignore patterns, goes under `[config]`.
- Inline suppression uses comments such as `-- selene: allow(unused_variable)` on the preceding line.
- Exit code is nonzero when any `deny` lint (or any warning with `--deny-warnings`) fires, so CI can gate on it.
- Selene can also lint with custom std definitions for libraries like Wally packages that add globals.

## Example
```toml
# selene.toml
std = "roblox"

[lints]
unused_variable = "warn"
shadowing = "allow"
global_usage = "deny"

[config]
unused_variable = { ignore_pattern = "^_" }
```
```yaml
# .github/workflows/lint.yml (excerpt)
- run: rokit install
- run: selene src
```

## Gotchas and best practices
- Selene's Luau support covers type annotations, but newer syntax may lag the language; keep the tool updated via [[Toolchain_Managers]].
- Regenerate the Roblox std on a schedule, since new classes and deprecations ship constantly (see [[Deprecated_APIs_and_Migrations]]).
- Add `Packages/` and `DevPackages/` to the exclude list so you do not lint third-party code from [[Wally]].
- Treat `global_usage = "deny"` as a way to enforce disciplined module boundaries; see [[ModuleScripts_and_require]].
- Selene does not understand types, so a clean lint is not proof of type safety; run `luau-analyze` or [[Luau_LSP]] analysis too.
- Run it in [[GitHub_Actions_CI_CD]] before slow test steps for fast feedback.
- Wire it into the editor for live squiggles; most editors have a Selene extension.

## Related
- [[StyLua]] — formatter paired with the linter.
- [[Luau_LSP]] — type-aware diagnostics alongside Selene.
- [[Type_Checking_Modes]] — what strict mode catches that linting cannot.
- [[GitHub_Actions_CI_CD]] — runs lint on every pull request.
- [[Roblox_Lua_Style_Guide]] — style conventions to encode in lint config.
