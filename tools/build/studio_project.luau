-- Writes studio-tests.project.json: the normal project plus the scripts in tests/studio.
--   lune run tools/build/studio_project
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local project = serde.decode("json", fs.readFile("default.project.json"))
project.name = "StealTheFactoryChecks"
project.tree.ServerScriptService.STFEngineChecks = { ["$path"] = "tests/studio/EngineChecks.server.luau" }
project.tree.ServerScriptService.STFServerRecorder = { ["$path"] = "tests/studio/ServerRecorder.server.luau" }
project.tree.StarterPlayer.StarterPlayerScripts.STFLoadRecorder = { ["$path"] = "tests/studio/LoadRecorder.client.luau" }
fs.writeFile("studio-tests.project.json", serde.encode("json", project, true) .. "\n")
print("studio-tests.project.json")
