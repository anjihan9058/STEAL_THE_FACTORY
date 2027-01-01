--!strict
local Table = {}

function Table.deepCopy<T>(value: T): T
	local source: any = value
	if type(source) ~= "table" then
		return source
	end
	local copy: any = {}
	for key, entry in source do
		copy[key] = Table.deepCopy(entry)
	end
	return copy
end

function Table.count(map: { [any]: any }): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

function Table.keys<K, V>(map: { [K]: V }): { K }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	return keys
end

-- Replaces the contents of `target` while keeping its identity, so held references stay valid.
function Table.assign(target: { [any]: any }, source: { [any]: any })
	for key in table.clone(target) do
		if source[key] == nil then
			target[key] = nil
		end
	end
	for key, value in source do
		target[key] = value
	end
end

return Table
