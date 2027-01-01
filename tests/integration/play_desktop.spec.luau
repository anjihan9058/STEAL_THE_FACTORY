-- The real start scripts of server and client, played in the stand-in engine. Checks sizes, overlaps, texts and errors.
local Play = require("../harness/Play")
local Scenes = require("../harness/Scenes")
local Audit = require("../harness/Audit")

return function(t)
	t.test("T24 first visit and every screen with keyboard and mouse on a large screen", function()
		local problems, info = Audit.visit(Play, Scenes, "desktop", "ko", "visit")
		t.eq(#problems, 0, table.concat(problems, "\n        "))
		t.eq(info.scenes, 45, "scenes seen")
		t.ok(info.buttons > 800, "buttons were checked")
	end)
end
