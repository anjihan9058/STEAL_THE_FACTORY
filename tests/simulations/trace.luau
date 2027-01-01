-- Prints what happens in a few rounds: lune run tests/simulations/trace <seed> <skill> <people> <rounds>
local process = require("@lune/process")
local Game = require("../harness/Game")
local Runtime = require("../harness/Runtime")
local People = require("./people")
local seed = tonumber(process.args[1]) or 1
local skill = process.args[2] or "average"
local people = tonumber(process.args[3]) or 1
local rounds = tonumber(process.args[4]) or 1
local g = Game.new({ runtime = Runtime.new(), seed = seed, keepMessages = false })
local list = {}
for index = 1, people do
	table.insert(list, { userId = 100 + index, skill = skill })
	g:join(100 + index)
end
People.attach(g, list, g.rt:shared("Rng").new(seed))
local function stamp()
	local machine = g.ctx.capture.machine
	return string.format("%7.2f %-9s left %5.1f", g.rt:now() / 1000, g.ctx.round.state, if machine then machine.remaining / 1000 else 0)
end
local function where(actor)
	return string.format("%s r=%.1f hp=%d", actor.actorId, g.Layout.radius(actor.pos.X, actor.pos.Z), actor.hp)
end
local attack = g.ctx.combat.attack
g.ctx.combat.attack = function(self, actor, slot, ...)
	local ok, code = attack(self, actor, slot, ...)
	if ok then
		print(stamp(), where(actor), "attack", slot, actor.weapon and actor.weapon.id or "")
	end
	return ok, code
end
local knock = g.ctx.combat.knockOut
g.ctx.combat.knockOut = function(self, actor, ...)
	print(stamp(), where(actor), "DOWN")
	return knock(self, actor, ...)
end
local done = 0
g.ctx.hooks.roundEnded = function(_, won, _, outcome)
	done += 1
	print(stamp(), "ENDED", outcome, won[1])
end
local seen = {}
g:runUntil(function()
	local machine = g.ctx.capture.machine
	if machine and machine.events ~= seen then
		seen = machine.events
		for _, event in machine.events do
			print(stamp(), event.kind, event.id, event.cause or "", event.id and machine.entries[event.id] and machine.entries[event.id].charge)
		end
	end
	return done >= rounds
end, 400)
