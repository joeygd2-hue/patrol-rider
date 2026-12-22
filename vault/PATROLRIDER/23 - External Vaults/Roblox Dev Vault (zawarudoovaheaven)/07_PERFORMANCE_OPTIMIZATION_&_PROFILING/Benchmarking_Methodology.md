---
aliases: [Benchmarking Methodology, Benchmarking Luau, Benchmarker]
tags:
  - roblox-dev
  - performance/profiling
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Benchmarking Methodology
> A trustworthy Luau benchmark controls for warmup, noise and what it actually measures, then compares variants under identical conditions.

Up: [[MOC_Performance]]

## Overview
Naive timing (`os.clock()` around one call) is dominated by noise, caching and first-run effects. Good benchmarking answers one question, "is variant B faster than A for my real workload?", and reports a distribution, not one number. Use it after the [[Script_Profiler]] finds a hot function, not before.

## Pattern
1. **Isolate** the code under test; same inputs for every variant, and generate inputs outside the timed region.
2. **Warm up**: run each variant several times first so the compiler, caches and [[Native_Code_Generation|native code]] paths are primed.
3. **Many iterations per sample**: time a loop of N calls (N large enough for the sample to take at least a few milliseconds) to beat clock resolution.
4. **Many samples**: take 20 to 50 samples, report median and spread (min, max, or percentile), not the mean alone.
5. **Interleave** variants (A, B, A, B) so drift and GC timing affect both equally.
6. **Prevent dead code**: consume results (accumulate into a variable you print) so the compiler cannot discard the work.
7. **Control GC**: call `collectgarbage("collect")` between samples, and track allocation with `collectgarbage("count")` if garbage is the issue. See [[Garbage_Collection]].

## Example
```lua
--!strict
local function bench(name: string, fn: () -> (), iters: number, samples: number)
	for _ = 1, 3 do fn() end -- warmup
	local times = table.create(samples)
	for s = 1, samples do
		collectgarbage("collect")
		local t0 = os.clock()
		for _ = 1, iters do fn() end
		times[s] = (os.clock() - t0) / iters * 1e6 -- microseconds per call
	end
	table.sort(times)
	print(string.format("%s: median %.3f us, min %.3f, max %.3f",
		name, times[#times // 2 + 1], times[1], times[#times]))
end

local v = Vector3.new(1, 2, 3)
bench("magnitude", function() return v.Magnitude end, 100000, 30)
```

## Gotchas and best practices
- Studio, a live client and the server differ in hardware and settings; confirm on the target environment. Studio's `--!native` behavior may differ; verify on a live server.
- Community plugins such as the Benchmarker plugin automate this loop; check its current README before use.
- Micro-benchmarks mislead when the real bottleneck is Instance access, [[Network_Performance|network]] or physics; prefer the [[MicroProfiler]] for whole-frame truth.
- Do not benchmark inside a script that is itself yielding or under heavy game load.
- Use `os.clock` for CPU time; `tick()` and `os.time` are coarse. See [[Number_Precision_and_Math]] for timing precision limits.
- Record results; see [[Luau_Micro_Optimizations]] for candidates worth testing.

## Related
- [[Script_Profiler]] — find what to benchmark
- [[Luau_Micro_Optimizations]] — candidate optimizations
- [[Luau_Compiler_Optimizations]] — what the compiler may elide
- [[Testing_Frameworks]] — put regression benchmarks in CI
