--!strict
--[[
	Trove — owns a set of things that must be cleaned up together
	(connections, instances, threads, callbacks, other troves).

		local trove = Trove.new()
		trove:Add(part)                          -- Destroy()
		trove:Add(signal:Connect(fn))            -- Disconnect()
		trove:Add(function() ... end)            -- called
		trove:Add(task.spawn(loop))              -- task.cancel()
		trove:Clean()
]]

local Trove = {}
Trove.__index = Trove

export type Trove = {
	Add: <T>(self: Trove, item: T) -> T,
	Extend: (self: Trove) -> Trove,
	Clean: (self: Trove) -> (),
	Destroy: (self: Trove) -> (),
}

function Trove.new(): Trove
	return (setmetatable({ _items = {} :: { any } }, Trove) :: any) :: Trove
end

local function cleanupItem(item: any)
	local kind = typeof(item)
	if kind == "function" then
		item()
	elseif kind == "thread" then
		pcall(task.cancel, item)
	elseif kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "table" then
		local object = item :: { [string]: any }
		local method = object.Destroy or object.Disconnect or object.Clean
		if type(method) == "function" then
			(method :: (any) -> ())(object)
		end
	end
end

function Trove.Add(self: any, item: any): any
	table.insert(self._items, item)
	return item
end

-- Creates a child trove that is cleaned when this trove is cleaned.
function Trove.Extend(self: any): Trove
	local child = Trove.new()
	table.insert(self._items, child)
	return child
end

function Trove.Clean(self: any)
	local items = self._items
	self._items = {}
	-- Reverse order: later additions usually depend on earlier ones.
	for i = #items, 1, -1 do
		local ok, err = pcall(cleanupItem, items[i])
		if not ok then
			warn("[Trove] cleanup error: " .. tostring(err))
		end
	end
end

Trove.Destroy = Trove.Clean

return Trove
