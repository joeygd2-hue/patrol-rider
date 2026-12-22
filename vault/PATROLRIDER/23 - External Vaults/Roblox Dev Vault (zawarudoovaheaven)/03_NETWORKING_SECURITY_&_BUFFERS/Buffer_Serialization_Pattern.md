---
aliases: [Buffer Writer Reader, Cursor Buffer]
tags:
  - roblox-dev
  - networking/serialization
  - luau/buffers
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Buffer Serialization Pattern
> A cursor-based writer and reader wrap a buffer so you can append and consume fields sequentially without tracking offsets by hand.

Up: [[MOC_Networking_Security]]

## Overview
Manual offsets (`writeu8(b, 0, ...)`, `writeu16(b, 1, ...)`) break the moment a field changes size. A small Writer/Reader object keeps a cursor, grows the buffer as needed, and exposes typed `write`/`read` methods. It is the building block for [[Custom_Serialization]] and the pattern that [[Zap_and_Blink_IDL]] generates. The base API is [[Buffer_Library]]; a [[Metatables]]-based class is the usual shape ([[OOP_with_Metatables]]).

## Pattern
- Writer: holds `buf`, `cursor`, `capacity`. Each write ensures capacity (double on growth with `buffer.copy`), writes at the cursor and advances.
- `finish()` returns the buffer trimmed to the cursor (`buffer.create(cursor)` plus `buffer.copy`), so you never send unused capacity.
- Reader: holds `buf`, `cursor`; each read checks `cursor + size <= buffer.len(buf)` first and returns nil/errs safely on truncated input.
- Strings: write a u16 length then `buffer.writestring`; cap the length when reading.
- Pre-size when the message is fixed-length to avoid growth copies; reuse writers on hot paths to reduce garbage ([[Garbage_Collection]]).
- Always bounds-check on reads of client data; see [[Server_Validation]].

## Example
```lua
--!strict
local Writer = {}
Writer.__index = Writer

function Writer.new(capacity: number?)
	return setmetatable({ buf = buffer.create(capacity or 64), cursor = 0 }, Writer)
end

function Writer:_ensure(n: number)
	local need = self.cursor + n
	if need > buffer.len(self.buf) then
		local bigger = buffer.create(math.max(need, buffer.len(self.buf) * 2))
		buffer.copy(bigger, 0, self.buf, 0, self.cursor)
		self.buf = bigger
	end
end

function Writer:u16(v: number) self:_ensure(2); buffer.writeu16(self.buf, self.cursor, v); self.cursor += 2 end
function Writer:f32(v: number) self:_ensure(4); buffer.writef32(self.buf, self.cursor, v); self.cursor += 4 end

function Writer:finish(): buffer
	local out = buffer.create(self.cursor)
	buffer.copy(out, 0, self.buf, 0, self.cursor)
	return out
end

local Reader = {}
Reader.__index = Reader
function Reader.new(b: buffer) return setmetatable({ buf = b, cursor = 0 }, Reader) end
function Reader:u16(): number?
	if self.cursor + 2 > buffer.len(self.buf) then return nil end
	local v = buffer.readu16(self.buf, self.cursor)
	self.cursor += 2
	return v
end
```

## Gotchas and best practices
- A read past the end errors; guard it so a short packet cannot throw into your handler.
- Method-call overhead matters at high volume; benchmark against inline writes ([[Luau_Micro_Optimizations]]).
- Do not keep a long-lived reference to a big grown buffer; trim with `finish()`.
- Share the type layout between writer and reader in one module.
- Reject packets with trailing unread bytes if your protocol is strict.
- Buffers are not Instances: send them as a single remote argument ([[RemoteEvents]]).

## Related
- [[Buffer_Library]] — primitives used
- [[Custom_Serialization]] — schemas on top
- [[Zap_and_Blink_IDL]] — generated equivalent
- [[OOP_with_Metatables]] — class shape
- [[RemoteEvents]] — transport
- [[Luau_Micro_Optimizations]] — hot path tuning
- [[Garbage_Collection]] — reuse to avoid churn
