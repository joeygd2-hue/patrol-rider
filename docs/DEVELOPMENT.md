# Development setup

## Tools

| Tool | Version used | Purpose | Install |
|---|---|---|---|
| Rojo | 7.8.1 | builds the place file / syncs to Studio | `cargo install rojo --locked` or a release binary |
| Lune | 0.11.2 | runs the offline tests | `cargo install lune --locked` |
| StyLua | 2.7.0 | formatter (needs the `luau` feature) | `cargo install stylua --features luau --locked` |
| luau-lsp | 1.71.0 | strict type check against Roblox types | release binary, or build from source (below) |

Put `luau-lsp` at `tools/bin/luau-lsp` (ignored by git) or set `LUAU_LSP=/path/to/luau-lsp`.
`tools/types/globalTypes.d.luau` is the Roblox type-definition file shipped in the luau-lsp repository
(`scripts/globalTypes.d.luau`); refresh it when Roblox's API changes.

Building luau-lsp from source (what was done for this project):

```bash
git clone --depth 1 https://github.com/JohnnyMorganz/luau-lsp && cd luau-lsp
git submodule update --init --depth 1
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DLSP_WERROR=OFF
cmake --build build --target Luau.LanguageServer.CLI
cp build/luau-lsp <repo>/tools/bin/
```

## Everyday commands

```bash
tools/check.sh              # build + type check + all tests
tools/check.sh build        # build/PATROLRIDER.rbxlx and build/test.rbxl
tools/check.sh analyze      # type check only
tools/check.sh test pursuit # tests whose path contains "pursuit"
stylua src tests            # format
python3 tools/make_vault.py # regenerate the knowledge-base notes
```

## Working in Studio

1. `tools/check.sh build`, open `build/PATROLRIDER.rbxlx`.
2. Game Settings → Security: enable "Studio Access to API Services" only when you want real DataStores
   (otherwise the game uses its in-memory backend in Studio).
3. For live editing run `rojo serve` and connect with the Rojo Studio plugin; the project file sets the
   Workspace / Lighting / SoundService properties the game expects.
4. Follow the first-session checklist in `docs/TESTING.md` and record findings in `docs/BUGS.md`.

## Conventions

Read `docs/ARCHITECTURE.md` §2 before writing code. In short: `--!strict`, instance-path requires, no
yields at require time, simulation in `step(dt)` functions, CFrame-only poses, server decides outcomes,
every remote declared in `Config/RemoteDefs`, tests with every feature.
