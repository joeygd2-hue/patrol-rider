---
aliases: [TestEZ, Jest-Lua, run-in-roblox, Luau unit testing]
tags:
  - roblox-dev
  - toolchain/testing
type: framework
last_updated: 2026-12-12
status: complete
---
# Testing Frameworks
> Roblox unit testing options are TestEZ (older BDD-style), Jest-Lua (a port of Jest), and plain Luau tests run off-engine in Lune or inside Studio and the cloud.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Luau code that is pure logic (math, inventory rules, state machines, serialization) tests easily. Code that touches the DataModel needs an engine. Three environments exist: **off-engine** with [[Lune]]; **in Studio** via a test runner script; **headless in the cloud** with [[Open_Cloud_Luau_Execution]], which supersedes the older `run-in-roblox` tool for CI (check current docs for `run-in-roblox` maintenance). **TestEZ** (`describe`/`it`/`expect`) was the standard BDD framework from Roblox; **Jest-Lua** is Roblox's maintained port of Jest with mocks, snapshot testing and a richer matcher set, and is the better choice for new work.

## How it works
- Put tests next to code as `Foo.spec.luau` (Jest-Lua convention) and map them with [[Rojo]] into a tests folder that is excluded from production builds.
- A runner script requires the test framework, finds spec modules under a root, and reports pass/fail; Jest-Lua exposes `runCLI`.
- Mocks: Jest-Lua provides `jest.fn()` to replace dependencies, which works best with [[Single_Script_Architecture]]-style modules that take dependencies as parameters.
- Pure modules run under Lune with a tiny custom harness or the same frameworks via [[Pesde]]/[[Wally]] packages for the Luau target.
- For Studio checks, `ServerStorage` holds the test runner and a plugin or command bar run triggers it.
- Result reporting for CI: return a nonzero exit code and print a summary; the cloud runner returns task output you assert on.

## Example
```lua
-- Inventory.spec.luau (Jest-Lua style)
local Inventory = require(script.Parent.Inventory)

return function()
	local JestGlobals = require(game.ReplicatedStorage.Packages.JestGlobals)
	local describe, it, expect = JestGlobals.describe, JestGlobals.it, JestGlobals.expect

	describe("Inventory", function()
		it("stacks identical items", function()
			local inv = Inventory.new()
			inv:add("Potion", 2)
			inv:add("Potion", 3)
			expect(inv:count("Potion")).toBe(5)
		end)

		it("rejects negative amounts", function()
			local inv = Inventory.new()
			expect(function()
				inv:add("Potion", -1)
			end).toThrow()
		end)
	end)
end
```
Exact entry-point shape differs between TestEZ and Jest-Lua; follow the framework's docs.

## Gotchas and best practices
- Isolate engine access behind thin wrappers so most logic is testable without Instances; see [[Inventory_Systems]] and [[Finite_State_Machines]] for pure-logic examples.
- Tests that rely on `task.wait` timings are flaky; inject a fake clock instead ([[Task_Library]]).
- Keep tests out of client replication to avoid exposing internals ([[Server_Authority]]).
- Run linting and formatting first in [[GitHub_Actions_CI_CD]], then the quick Lune tests, then slower engine tests.
- Do not test against live DataStores; use mock stores such as the one in [[ProfileStore]].
- Verify framework versions and package names before pinning.

## Related
- [[Lune]] — off-engine test runtime.
- [[Open_Cloud_Luau_Execution]] — headless engine tests.
- [[GitHub_Actions_CI_CD]] — where tests run automatically.
- [[Finite_State_Machines]] — a prime unit-test target.
- [[Inventory_Systems]] — pure logic suited to tests.
