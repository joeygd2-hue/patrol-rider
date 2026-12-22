---
aliases: [Batching and Dedup, Network Compression]
tags:
  - roblox-dev
  - networking/compression
type: concept
last_updated: 2026-12-12
status: complete
---
# Packet Compression
> Reduce bytes on the wire by batching messages, deduplicating, sending deltas, interning strings and only then considering real compression.

Up: [[MOC_Networking_Security]]

## Overview
True byte-level compression (LZ-style) in Luau is CPU-expensive and rarely pays off on small packets. The cheaper wins come first: fewer messages, fewer repeated values, smaller encodings. Measure with [[Network_Bandwidth_Budget]] before and after; the consolidated advice is in [[Digest_Network_Optimization]].

## How it works
- **Batching:** collect events for a frame or a few frames and send one message. This cuts per-message overhead; for example, queue combat events and flush on `RunService.Heartbeat` ([[RunService_and_Frame_Events]]).
- **Deduplication:** if the same entity state is queued twice in a window, keep the last. Coalescing is natural for state, wrong for discrete events.
- **Delta encoding:** send only what changed since an acknowledged baseline; see [[Delta_Compression_and_Snapshots]].
- **String interning:** send a small integer id for repeated strings (item names, animation ids) from a table shared by both sides; ship the table in a shared module.
- **Smaller numbers:** [[Quantization]] and [[Bitpacking]] before anything else.
- **Real compression:** run-length or dictionary compression only for large, repetitive payloads (saved maps, big tables in [[DataStoreService]] writes). Weigh decode cost per client; run heavy work off-thread via [[Parallel_Luau]] if needed.

## Example
```lua
--!strict
local queue: { buffer } = {}
local remote = game:GetService("ReplicatedStorage"):WaitForChild("Batch") :: RemoteEvent

local function enqueue(b: buffer) table.insert(queue, b) end

game:GetService("RunService").Heartbeat:Connect(function()
	if #queue == 0 then return end
	local total = 0
	for _, b in queue do total += buffer.len(b) end
	local out = buffer.create(total)
	local offset = 0
	for _, b in queue do
		buffer.copy(out, offset, b)
		offset += buffer.len(b)
	end
	table.clear(queue)
	remote:FireAllClients(out) -- needs a length-prefixed format to split on receipt
end)
```

## Gotchas and best practices
- Batching adds latency up to the flush interval; keep it under what gameplay tolerates.
- Length-prefix each batched record so the reader can walk the buffer.
- Do not dedup events that matter individually (kills, purchases).
- Compression ratio on tiny packets is poor; headers can exceed savings.
- Always benchmark CPU cost on mobile; see [[Benchmarking_Methodology]].
- Do not trust sizes read from a client buffer; bound-check lengths on the server.

## Related
- [[Network_Bandwidth_Budget]] — how to measure gains
- [[Delta_Compression_and_Snapshots]] — delta encoding
- [[Quantization]] — precision cuts
- [[Bitpacking]] — bit-level layout
- [[Buffer_Library]] — batch container
- [[Digest_Network_Optimization]] — community advice
- [[Benchmarking_Methodology]] — verify the cost
- [[Parallel_Luau]] — offloading heavy work
