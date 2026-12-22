---
aliases: [Strict Mode, --!strict, nonstrict, nocheck]
tags:
  - roblox-dev
  - luau/type-system
type: concept
last_updated: 2026-12-12
status: complete
---
# Type Checking Modes
> A `--!` comment at the top of a script chooses how strictly the analyzer checks it: `--!nocheck`, `--!nonstrict`, or `--!strict`.

Up: [[MOC_Luau_Core]]

## Overview
Luau's checker runs in modes set per file by a hot comment on the first lines. Modes let you migrate a codebase incrementally and decide where the analyzer is noisy versus useful. They affect only static analysis (Studio's Script Analysis, [[Luau_LSP]], CI typechecks), never runtime semantics.

## How it works
- `--!nocheck`: no type checking at all. Useful for generated code or third-party files you will not fix.
- `--!nonstrict`: the default for scripts without a comment in many setups. Unannotated function parameters and unknown variables are treated as `any`; only clear mismatches are reported.
- `--!strict`: every value must have a known type; unannotated parameters are inferred where possible, unknown globals and unresolved members error, and you get the full benefit of [[Type_Refinement]] and [[Luau_Type_System|typed tables]].
- `--!optimize 2` and `--!native` are different hot comments, controlling the compiler ([[Luau_Compiler_Optimizations]], [[Native_Code_Generation]]).

New type solver: Roblox has been rolling out a rewritten solver with better inference (refinements, generics, read/write properties). Its availability is a Studio setting and has changed over time; check current docs and release notes ([[Release_Notes_and_Beta_Tracking]]). Code that passes both solvers is the safest target.

Project-level defaults come from tools: `luau-lsp` config, and `.luaurc` with `languageMode` (Rojo itself does not set modes, but `.luaurc` files live alongside a Rojo project's source, [[Rojo]]). Lint rules are complementary, handled by [[Selene]].

## Example
```lua
--!strict
local Players = game:GetService("Players")

local function greet(player: Player, msg: string?)
	local text = msg or "hello"
	print(`{text}, {player.Name}`)
end

-- greet("bob") -- error in strict: string is not Player
greet(Players.LocalPlayer)
```

## Gotchas and best practices
- Put `--!strict` first: the hot comment must appear before code (comments/blank lines above are fine).
- Strict mode flags `nil` access on `FindFirstChild` results; refine with `if x then` or cast with `:: Part` only when you are certain.
- Do not annotate everything to silence errors with `any`; that defeats the mode.
- Mixed modes in a codebase are normal; strict on modules and shared libraries first, since their types propagate to callers.
- Run `luau-analyze` or your language server in CI ([[GitHub_Actions_CI_CD]]) so strict errors block merges.

## Related
- [[Luau_Type_System]] — what the checker actually checks
- [[Type_Refinement]] — narrowing under strict
- [[Generics_and_Type_Functions]] — features that rely on the solver
- [[Luau_LSP]] — configuring modes in editors
- [[Studio_Plugins_Development]] — Studio-side analysis integration
