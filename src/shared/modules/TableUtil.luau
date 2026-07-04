--!strict
-- TableUtil: deep copy / merge / reconcile helpers used by data + configs.

local TableUtil = {}

function TableUtil.DeepCopy<T>(t: T): T
	if type(t) ~= "table" then
		return t
	end
	local copy = {}
	for k, v in t :: any do
		copy[k] = TableUtil.DeepCopy(v)
	end
	return copy :: any
end

-- Fill missing keys in `target` from `template` (recursive). Used to reconcile
-- old saved profiles against the current template without clobbering data.
function TableUtil.Reconcile(target: { [any]: any }, template: { [any]: any })
	for k, v in template do
		if target[k] == nil then
			target[k] = TableUtil.DeepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			TableUtil.Reconcile(target[k], v)
		end
	end
end

function TableUtil.Count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

function TableUtil.Keys<K, V>(t: { [K]: V }): { K }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	return keys
end

function TableUtil.Find<T>(arr: { T }, predicate: (T) -> boolean): (T?, number?)
	for i, v in arr do
		if predicate(v) then
			return v, i
		end
	end
	return nil, nil
end

return TableUtil
