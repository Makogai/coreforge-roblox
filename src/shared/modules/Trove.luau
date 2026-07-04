--!strict
-- Trove: cleanup helper. Add connections/instances/functions, clean them all at once.

local Trove = {}
Trove.__index = Trove

export type Trove = typeof(setmetatable({} :: { _items: { any } }, Trove))

function Trove.new(): Trove
	return setmetatable({ _items = {} }, Trove)
end

function Trove:Add<T>(item: T): T
	table.insert(self._items, item)
	return item
end

function Trove:Connect(signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	return self:Add(signal:Connect(fn))
end

function Trove:Clean()
	for _, item in self._items do
		local t = typeof(item)
		if t == "RBXScriptConnection" then
			(item :: RBXScriptConnection):Disconnect()
		elseif t == "Instance" then
			(item :: Instance):Destroy()
		elseif t == "function" then
			task.spawn(item)
		elseif t == "table" then
			local tbl = item :: any
			if tbl.Disconnect then
				tbl:Disconnect()
			elseif tbl.Destroy then
				tbl:Destroy()
			elseif tbl.Clean then
				tbl:Clean()
			end
		end
	end
	table.clear(self._items)
end

Trove.Destroy = Trove.Clean

return Trove
