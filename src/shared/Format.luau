--!strict
local Format = {}

local function group(whole: number): string
	local text = string.format("%.0f", whole)
	local negative = string.sub(text, 1, 1) == "-"
	if negative then
		text = string.sub(text, 2)
	end
	local grouped = string.gsub(string.reverse(text), "(%d%d%d)", "%1,")
	grouped = string.reverse(grouped)
	if string.sub(grouped, 1, 1) == "," then
		grouped = string.sub(grouped, 2)
	end
	return if negative then "-" .. grouped else grouped
end
Format.group = group

local KO = { { 1e12, "조" }, { 1e8, "억" }, { 1e4, "만" } } :: { { any } }
local EN = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } :: { { any } }

-- Short money text. Always rounds down so a price never looks affordable when it is not.
function Format.short(value: number, language: string): string
	local floored = math.floor(value)
	local limit = if language == "ko" then 100_000 else 10_000
	if floored < limit then
		return group(floored)
	end
	for _, row in if language == "ko" then KO else EN do
		local unit: number, suffix: string = row[1], row[2]
		if floored >= unit then
			local scaled = math.floor(floored / unit * 100) / 100
			local text = if scaled >= 100 then group(math.floor(scaled)) else string.format("%.2f", scaled)
			if string.find(text, "%.") then
				text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
			end
			return text .. suffix
		end
	end
	return group(floored)
end

function Format.seconds(ms: number): string
	return string.format("%.1f", math.max(0, ms) / 1000)
end

function Format.clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(whole / 60), whole % 60)
end

function Format.percent(value: number): string
	if value >= 1 or value == 0 then
		return (string.gsub(string.gsub(string.format("%.2f", value), "0+$", ""), "%.$", "")) .. "%"
	end
	return string.format("%.3f%%", value)
end

return Format
