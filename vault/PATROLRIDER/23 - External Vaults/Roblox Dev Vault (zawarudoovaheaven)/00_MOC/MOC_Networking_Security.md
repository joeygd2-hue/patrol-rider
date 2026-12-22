---
aliases: [Networking, Security and Buffers]
tags:
  - roblox-dev
  - networking/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Networking, Security and Buffers
> Moving data between server and clients cheaply and safely: remotes, serialization, bandwidth, prediction, and keeping exploiters out.

Up: [[Roblox_Dev_Home]]

## Remotes
- [[RemoteEvents]] — FireServer/FireClient/FireAllClients, argument rules, ordering
- [[RemoteFunctions]] — InvokeServer/InvokeClient, yielding, why InvokeClient is dangerous
- [[UnreliableRemoteEvent]] — Unordered/droppable remotes, payload size limit, use cases
- [[Remote_Architecture_Patterns]] — Single-remote multiplexing, typed wrappers, request/response, middleware
- [[Networking_Libraries]] — ByteNet, Zap, Blink, BridgeNet2, Red, Warp: comparison and choice
- [[Zap_and_Blink_IDL]] — IDL-based code generation for typed buffer networking

## Bytes on the wire
- [[Network_Bandwidth_Budget]] — Send/receive budgets, per-player KB/s, measuring with Network stats
- [[Bitpacking]] — Packing bools, enums, quantized floats into bits with bit32/buffer
- [[Quantization]] — Reducing float precision: angles, positions relative to origin, normals
- [[Packet_Compression]] — Batching, dedup, delta, string interning, when compression is worth it
- [[Custom_Serialization]] — Schema-based serializers, type tags, versioning, Instance references
- [[Buffer_Serialization_Pattern]] — Writing a cursor-based buffer writer/reader for remotes
- [[Delta_Compression_and_Snapshots]] — Snapshot interpolation, baselines, acks, entity replication systems

## Latency
- [[Client_Prediction_and_Reconciliation]] — Predict locally, server confirms, rollback/replay, input buffers
- [[Lag_Compensation]] — Rewinding hitboxes, ping estimation, favor-the-shooter trade-offs

## Security
- [[Server_Authority]] — Never trust the client: authority model, client as input device
- [[Server_Validation]] — Type/range checks on remote args, typeof guards, NaN/inf, Instance checks
- [[Rate_Limiting]] — Token bucket per player per remote, throttling, kick thresholds
- [[Anti_Cheat_Architecture]] — Server-side detection layers, flags vs bans, false positive handling
- [[Exploit_Taxonomy]] — Speed, fly, teleport, noclip, remote spam, arg injection, dupes, client tampering
- [[Movement_Sanity_Checks]] — Server distance/velocity checks, tolerances, ping slack
- [[Economy_Exploit_Prevention]] — Atomic transactions, dupe prevention, purchase validation, trading safety
- [[Backdoors_and_Malicious_Models]] — require(id) backdoors, obfuscated loaders, auditing free models and plugins

## Beyond the server
- [[HttpService_and_External_APIs]] — RequestAsync, JSON, limits, server-only, proxying, webhooks
- [[Secrets_Store]] — HttpService:GetSecret, storing API keys safely, never in scripts
- [[MessagingService]] — Cross-server pub/sub, limits, delivery guarantees, use cases
- [[Text_Filtering_TextService]] — FilterStringAsync, TextChatService, compliance requirement for user text

## Bridges to other areas
- [[Buffer_Library]] — buffer.create/readu8/writef32/readstring, fixed-size mutable bytes, uses
- [[Bitwise_Operators]] — bit32 library: band/bor/bxor/lshift/rshift/extract/replace, 32-bit semantics
- [[Replication_Engine]] — What replicates, property sync, server-to-client trees, FilteringEnabled model
- [[Network_Performance]] — Replication cost, property changes, remote frequency, physics traffic
- [[ProcessReceipt_Handling]] — Idempotent grants, purchase history store, NotProcessedYet

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "03_NETWORKING_SECURITY_&_BUFFERS" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
