---
aliases: [StyLua, stylua formatter, stylua.toml]
tags:
  - roblox-dev
  - toolchain/format
type: framework
last_updated: 2026-12-12
status: complete
---
# StyLua
> StyLua is an opinionated Lua and Luau code formatter, similar in spirit to Prettier or rustfmt, with a small config surface and a CI check mode.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
StyLua parses source into an AST and reprints it deterministically, so formatting debates disappear from code review. It supports Luau syntax including type annotations, [[String_Interpolation]], generics and compound assignment. It is distinct from [[Selene]], which finds bugs rather than layout issues; teams run both. Format-on-save in the editor plus a CI check keeps the whole repo consistent.

## How it works
- Configuration lives in `stylua.toml` or `.stylua.toml`, discovered by walking up from the file. Typical keys: `column_width`, `line_endings`, `indent_type` (`Tabs` or `Spaces`), `indent_width`, `quote_style`, `call_parentheses`, and `collapse_simple_statement`.
- `stylua src` rewrites files in place. `stylua --check src` exits nonzero if anything would change, which is what CI should use.
- `stylua --verify` re-parses the output to confirm the AST is unchanged. Slower, but a good safety net after upgrading versions.
- Ignore files: `.styluaignore` uses gitignore syntax, handy for excluding `Packages/` from [[Wally]].
- Escape hatch: `-- stylua: ignore` before a statement keeps its manual layout, e.g. data tables aligned by hand.
- Syntax selection: the `syntax` option picks Lua 5.1, Luau and so on; set `Luau` for Roblox projects.

## Example
```toml
# stylua.toml
column_width = 120
line_endings = "Unix"
indent_type = "Tabs"
indent_width = 4
quote_style = "AutoPreferDouble"
call_parentheses = "Always"
```
```yaml
# CI excerpt
- run: stylua --check src
```

## Gotchas and best practices
- Pin the version via [[Toolchain_Managers]]; style output changes between releases, which causes noisy diffs when contributors have different versions.
- Run the formatter before the linter so lint results refer to final line numbers.
- Check what [[Roblox_Lua_Style_Guide]] recommends and encode it in `stylua.toml` rather than debating in reviews.
- Editor integration: the VS Code StyLua extension or `luau-lsp` format hooks; confirm that only one formatter is active, otherwise they fight.
- Combine with git pre-commit hooks for staged files, but keep the CI check as the authority.
- Formatting a long-lived codebase for the first time: do it in one commit, and add that commit to `.git-blame-ignore-revs`.
- [[GitHub_Actions_CI_CD]] normally runs `--check` first because it fails fastest.

## Related
- [[Selene]] — the linter complementing the formatter.
- [[Luau_LSP]] — editor features and format integration.
- [[Toolchain_Managers]] — version pinning for the binary.
- [[String_Interpolation]] — syntax StyLua must preserve.
- [[GitHub_Actions_CI_CD]] — enforces check mode.
