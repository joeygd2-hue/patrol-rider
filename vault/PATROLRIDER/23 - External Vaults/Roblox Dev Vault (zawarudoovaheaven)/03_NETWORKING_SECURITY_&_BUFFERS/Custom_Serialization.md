---
aliases: [Schema Serialization, Type Tags]
tags:
  - roblox-dev
  - networking/serialization
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Custom Serialization
> A schema-driven serializer turns typed Luau data into compact buffers and back, with type tags, versions and rules for Instances.

Up: [[MOC_Networking_Security]]

## Overview
Default remote serialization is flexible but wasteful and loses metatables. A custom serializer defines each message as a schema (ordered fields with types), writes it into a [[Buffer_Library|buffer]], and reads it back with validation. This is the manual version of what [[Zap_and_Blink_IDL]] generates; the cursor mechanics are in [[Buffer_Serialization_Pattern]].

## Pattern
- **Schema:** a list of `{name, type}` entries (`u8`, `u16`, `f32`, `bool`, `string`, `vector3`, enum). Both sides require the same module.
- **Type tags:** for variant fields, write a leading byte (`0 = nil, 1 = number, 2 = string`) so the reader knows what follows. Prefer closed schemas over open-ended tagging so decoding is predictable.
- **Versioning:** put a version byte first; keep reading old versions until all clients update.
- **Strings:** length-prefix them (u16) and cap length; consider [[Text_Filtering_TextService]] for any user text.
- **Instances:** buffers cannot hold Instances. Send an id from a server-maintained map, or attach Instances as separate remote arguments alongside the buffer.
- **Validation on decode:** check enum ranges, lengths and NaN, then pass to [[Server_Validation]] for semantic checks.

## Example
```lua
--!strict
type Field = { name: string, kind: "u8" | "u16" | "f32" | "bool" }
local schema: { Field } = {
	{ name = "id", kind = "u16" },
	{ name = "hp", kind = "u8" },
	{ name = "x", kind = "f32" },
}
local SIZE = { u8 = 1, u16 = 2, f32 = 4, bool = 1 }

local function encode(data: { [string]: any }): buffer
	local size = 0
	for _, f in schema do size += SIZE[f.kind] end
	local b = buffer.create(size)
	local o = 0
	for _, f in schema do
		local v = data[f.name]
		if f.kind == "u8" then buffer.writeu8(b, o, v)
		elseif f.kind == "u16" then buffer.writeu16(b, o, v)
		elseif f.kind == "f32" then buffer.writef32(b, o, v)
		else buffer.writeu8(b, o, v and 1 or 0) end
		o += SIZE[f.kind]
	end
	return b
end
```

## Gotchas and best practices
- Never trust declared lengths from client buffers; check `buffer.len` before every read or the read will error.
- Writing out-of-range values to `writeu8` wraps or errors; clamp via [[Quantization]] first.
- Interpreting schemas at runtime is slower than generated code; for hot paths prefer codegen.
- Keep schema modules in ReplicatedStorage so client and server cannot drift.
- Wrap decode in `pcall` so a malformed packet cannot error out your handler; see [[Error_Handling_pcall_xpcall]].
- Log decode failures per player for [[Anti_Cheat_Architecture]].

## Related
- [[Buffer_Serialization_Pattern]] — reader/writer implementation
- [[Zap_and_Blink_IDL]] — code generation alternative
- [[Buffer_Library]] — underlying API
- [[Bitpacking]] — sub-byte packing
- [[Server_Validation]] — semantic checks after decode
- [[Text_Filtering_TextService]] — user strings
- [[Error_Handling_pcall_xpcall]] — guard malformed data
