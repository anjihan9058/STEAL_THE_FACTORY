-- Writes src/localization/STF.csv from src/shared/LocaleText.luau: lune run tools/build/localization [--check]
-- Rojo turns the file into the LocalizationTable "STFLocalization" of the place.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local FILE = "src/localization/STF.csv"
local text = luau.load(fs.readFile("src/shared/LocaleText.luau"), { debugName = "LocaleText" })()

local function cell(value: string): string
	return if string.find(value, '[",\n]') then '"' .. string.gsub(value, '"', '""') .. '"' else value
end

local keys = {}
for key in text do
	table.insert(keys, key)
end
table.sort(keys)
local lines = { "Key,Source,Context,Example,ko,en" }
for _, key in keys do
	table.insert(lines, table.concat({ cell(key), cell(text[key][2]), "", "", cell(text[key][1]), cell(text[key][2]) }, ","))
end
local result = table.concat(lines, "\n") .. "\n"

if process.args[1] == "--check" then
	if fs.readFile(FILE) ~= result then
		print("STF.csv is out of date: run `lune run tools/build/localization`")
		process.exit(1)
	end
	print("localization ok: " .. #keys .. " rows")
else
	fs.writeFile(FILE, result)
	print("wrote " .. #keys .. " rows to " .. FILE)
end
