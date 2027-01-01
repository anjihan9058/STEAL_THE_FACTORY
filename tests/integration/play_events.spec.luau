-- The real start scripts of server and client, played in the stand-in engine. Checks sizes, overlaps, texts and errors.
local Play = require("../harness/Play")
local Scenes = require("../harness/Scenes")
local Audit = require("../harness/Audit")

return function(t)
	t.test("events, outposts, weapons and the raid as one player sees them, English", function()
		local problems, info = Audit.visit(Play, Scenes, "small", "en", "events")
		t.eq(#problems, 0, table.concat(problems, "\n        "))
		t.eq(info.scenes, 20, "scenes seen")
		t.ok(info.buttons > 150, "buttons were checked")
	end)
end
