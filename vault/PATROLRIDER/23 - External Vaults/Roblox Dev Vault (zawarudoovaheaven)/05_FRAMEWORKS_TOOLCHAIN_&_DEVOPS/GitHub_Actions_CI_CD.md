---
aliases: [GitHub Actions, Roblox CI/CD, CI pipeline]
tags:
  - roblox-dev
  - toolchain/ci
type: architecture
last_updated: 2026-12-12
status: complete
---
# GitHub Actions CI/CD
> A GitHub Actions workflow can lint, format-check, typecheck, test, build and publish a Roblox project on every push, using pinned CLI tools and Open Cloud for deployment.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Once code lives on disk with [[Rojo]], the same workflow software teams use applies. A good pipeline is a funnel ordered by speed: cheap static checks first, then tests, then build, then deploy only from the main branch. Tools are installed with a [[Toolchain_Managers]] manifest so CI and developers share versions, and deployment calls [[Open_Cloud]] with a secret API key stored in repository secrets.

## How it works
1. **Checkout and tools**: install Rokit or Aftman, cache its directory.
2. **Packages**: run `wally install`, cache by hash of `wally.lock` ([[Wally]]).
3. **Format**: `stylua --check src` ([[StyLua]]).
4. **Lint**: `selene src` ([[Selene]]).
5. **Typecheck**: generate a sourcemap with `rojo sourcemap`, then `luau-lsp analyze` ([[Luau_LSP]]).
6. **Test**: run pure tests in [[Lune]], and engine tests via [[Open_Cloud_Luau_Execution]] ([[Testing_Frameworks]]).
7. **Build**: `rojo build -o build/game.rbxl`, optionally after [[Darklua]] processing.
8. **Publish**: on push to main (or a release tag), POST the file to the Place Publishing endpoint; use a staging place for pull requests.
- Use `concurrency` groups so deploys do not overlap, and `environment` protection rules for production approval.

## Example
```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

concurrency:
  group: deploy-${{ github.ref }}
  cancel-in-progress: false

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: CompeyDev/setup-rokit@v0.1.2
      - run: wally install
      - run: stylua --check src
      - run: selene src
      - run: rojo sourcemap default.project.json -o sourcemap.json
      - run: luau-lsp analyze --sourcemap=sourcemap.json src

  deploy:
    needs: check
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: actions/checkout@v4
      - uses: CompeyDev/setup-rokit@v0.1.2
      - run: wally install
      - run: rojo build -o build/game.rbxl
      - run: |
          curl --fail -X POST \
            "https://apis.roblox.com/universes/v1/${{ vars.UNIVERSE_ID }}/places/${{ vars.PLACE_ID }}/versions?versionType=Published" \
            -H "x-api-key: ${{ secrets.ROBLOX_API_KEY }}" \
            -H "Content-Type: application/octet-stream" \
            --data-binary @build/game.rbxl
```
Action names and versions here are illustrative; pin ones you have reviewed.

## Gotchas and best practices
- Never print the API key; secrets are masked, but avoid `set -x` around them. Scope the key to one experience and IP-restrict if possible.
- Publishing replaces the live place: gate it behind staging or approval and watch [[Release_Notes_and_Beta_Tracking]] for engine changes that can break a release, and remember [[Deprecated_APIs_and_Migrations]]. Publishing restarts servers eventually; plan around players.
- Place files contain only what the Rojo project describes; content kept only in Studio (maps, UI built visually) must be merged first ([[Studio_vs_Filesystem_Workflow]]).
- Pin action versions by commit SHA for supply-chain safety.
- Keep the check job under a few minutes so contributors wait for it.
- Fork pull requests cannot read secrets; run deploy-style jobs only on trusted branches.

## Related
- [[Rojo]] — builds the artifact.
- [[Open_Cloud]] — the deploy channel.
- [[Toolchain_Managers]] — consistent CLI versions.
- [[Testing_Frameworks]] — test stage.
- [[Studio_vs_Filesystem_Workflow]] — what the pipeline assumes.
