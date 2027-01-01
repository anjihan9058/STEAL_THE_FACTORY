-- The real start scripts of server and client, played in the stand-in engine. Checks sizes, overlaps, texts and errors.
local Play = require("../harness/Play")
local Scenes = require("../harness/Scenes")
local Audit = require("../harness/Audit")

return function(t)
	t.test("trade, arena, tickets, questions and large text on a small phone", function()
		local problems, info = Audit.visit(Play, Scenes, "small", "ko", "deals")
		t.eq(#problems, 0, table.concat(problems, "\n        "))
		t.eq(info.scenes, 22, "scenes seen")
		t.ok(info.buttons > 350, "buttons were checked")
	end)
end
