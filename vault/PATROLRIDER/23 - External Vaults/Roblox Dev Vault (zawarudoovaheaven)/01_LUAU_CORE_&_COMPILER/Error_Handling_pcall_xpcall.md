---
aliases: [pcall, xpcall, error, assert, Retry Patterns]
tags:
  - roblox-dev
  - luau/errors
type: api
last_updated: 2026-12-12
status: complete
---
# Error Handling pcall xpcall
> `pcall` and `xpcall` run a function in protected mode and return success plus error, with `error` and `assert` raising errors of any value type.

Up: [[MOC_Luau_Core]]

## Overview
Luau errors are thrown with `error(value, level?)` and caught with `pcall(f, ...)` or `xpcall(f, handler, ...)`. Unhandled errors in a script thread print to output with a traceback and end that thread only. Many Roblox APIs can fail for reasons outside your control (DataStore throttles, HTTP failures, asset loads), so wrapping these calls is standard ([[DataStoreService]], [[HttpService_and_External_APIs]]).

## Key API
- `pcall(f, ...)` returns `true, results...` or `false, err`.
- `xpcall(f, handler, ...)`: `handler(err)` runs at the point of the error, so `debug.traceback` captures the real stack.
- `error(value, level)`: `level` 1 blames the caller of `error`, 2 blames its caller, 0 adds no position info. `value` may be a table, so you can throw structured errors.
- `assert(cond, msg?)` returns its arguments on success; throws `msg` (any value) on failure.
- `debug.traceback(msgOrThread?, level?)` returns a string stack trace.
- `pcall` can yield in Roblox: you can safely wrap `task.wait` and yielding API calls ([[Coroutines]]).
- Errors crossing `task.spawn` threads are not caught by an outer `pcall` ([[Task_Library]]).
- Typed signature: `pcall` is generic, so success results are typed and `err` is `any`/`string` depending on the code path ([[Luau_Type_System]]).

## Example
```lua
local function retry<T>(attempts: number, fn: () -> T): (boolean, T | string)
	local lastErr = "unknown"
	for i = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = tostring(result)
		warn(`attempt {i} failed: {lastErr}`)
		task.wait(2 ^ (i - 1)) -- exponential backoff
	end
	return false, lastErr
end

local ok, res = xpcall(function()
	error({ code = "E_BAD", detail = "nope" })
end, function(err)
	return { err = err, trace = debug.traceback("", 2) }
end)
print(ok, typeof(res)) -- false table
```

## Gotchas and best practices
- Check `ok` before using the result; `pcall` hides failures silently if you ignore it.
- Retry only idempotent operations, with backoff, and respect request budgets ([[Data_Loss_Prevention]]).
- Throw structured error tables for expected failure modes and strings for programmer errors.
- Do not use `pcall` as flow control in hot loops; it is cheaper than before but still allocates.
- Use `assert` for invariants ([[Type_Refinement]] narrowing) but not for validating remote input; validate and reject explicitly ([[Server_Validation]]).
- Keep error messages free of sensitive data, because they reach clients through output in Studio and may be logged.
- Add a global handler: `ScriptContext.Error` aggregates uncaught script errors.

## Related
- [[Task_Library]] — spawned thread errors
- [[Coroutines]] — resume error returns
- [[DataStoreService]] — typical failing calls
- [[Data_Loss_Prevention]] — retry and backup patterns
- [[Server_Validation]] — assert versus validation
