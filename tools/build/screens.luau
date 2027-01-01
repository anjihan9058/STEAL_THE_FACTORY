-- Plays scripted visits with the real server and client code and saves what the player would see.
--   lune run tools/build/screens <device> <language> [scene,scene]   then   node tools/build/screens.mjs build/screens
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Play = require("../../tests/harness/Play")
local Snapshot = require("../../tests/harness/Snapshot")
local Scenes = require("../../tests/harness/Scenes")

local device = process.args[1] or "phone"
local language = process.args[2] or "ko"
local only = {}
for name in string.gmatch(process.args[3] or "", "[^,]+") do
	only[name] = true
end
local folder = "build/screens"
if not fs.isDir("build") then
	fs.writeDir("build")
end
if not fs.isDir(folder) then
	fs.writeDir(folder)
end
local ready = {}
local visit = Scenes[process.args[4] or "visit"]
visit(Play, Scenes.Devices[device], language, function(name, play)
	if next(only) == nil or only[name] then
		-- Files are written at the end: lune's file calls yield and would leave the virtual clock.
		ready[name] = serde.encode("json", Snapshot.take(play))
	end
end, only)
for name, text in ready do
	fs.writeFile(string.format("%s/%s-%s-%s.json", folder, device, language, name), text)
	print(device, language, name)
end
local _ = roblox
