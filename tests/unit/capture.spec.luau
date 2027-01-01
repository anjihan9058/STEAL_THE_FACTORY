-- T04, T05, T06 and the recovery judge, on the pure contest machine.
local Runtime = require("../harness/Runtime")

return function(t)
	local rt = Runtime.new()
	local CaptureMachine = rt:server("StateMachines/CaptureMachine")
	local NodeMachine = rt:server("StateMachines/NodeMachine")

	local function makeEnv()
		local state = { out = {}, dead = {}, far = {} }
		state.env = {
			canHold = function(id)
				return not state.far[id] and not state.dead[id]
			end,
			inRing = function(id)
				return not state.out[id]
			end,
			active = function(id)
				return not state.dead[id]
			end,
		}
		return state
	end

	local function contest(options, people)
		local machine = CaptureMachine.new(0, options)
		for index, id in people do
			machine:join(id, string.sub(id, 1, 1) ~= "b", index)
		end
		local state = makeEnv()
		local sim = { m = machine, s = state, now = 0, events = {} }
		function sim.step(ms, keep)
			local left = ms
			while left > 0 do
				local dt = math.min(50, left)
				sim.now += dt
				left -= dt
				for _, id in keep or {} do
					machine:keepHold(id, sim.now)
				end
				for _, event in machine:step(sim.now, state.env) do
					table.insert(sim.events, event)
				end
			end
		end
		function sim.take(id)
			t.ok(machine:startHold(id, 1, sim.now, state.env), id .. " may start")
			sim.step(1_000, { id })
			t.eq(machine.owner, id, "owner after the hold")
		end
		function sim.count(kind, id)
			local n = 0
			for _, event in sim.events do
				if event.kind == kind and (id == nil or event.id == id) then
					n += 1
				end
			end
			return n
		end
		return sim
	end

	t.test("T04 four levers finishing on the same step give exactly one owner", function()
		local sim = contest(nil, { "a", "c", "d", "e" })
		for index, id in { "a", "c", "d", "e" } do
			t.ok(sim.m:startHold(id, index, sim.now, sim.s.env))
		end
		sim.step(1_000, { "a", "c", "d", "e" })
		t.eq(sim.m.owner, "a", "seat priority breaks the exact tie")
		t.eq(sim.count("captured"), 1)
		t.eq(next(sim.m.holds.holds), nil, "other holds are cancelled")
	end)

	t.test("an earlier start beats a better seat", function()
		local sim = contest(nil, { "a", "c" })
		sim.m:startHold("c", 1, 0, sim.s.env)
		sim.m:startHold("a", 1, 10, sim.s.env)
		sim.step(1_050, { "a", "c" })
		t.eq(sim.m.owner, "c")
	end)

	t.test("holding needs one unbroken second and 0.5 s of silence cancels it", function()
		local sim = contest(nil, { "a" })
		sim.m:startHold("a", 1, 0, sim.s.env)
		sim.step(950, { "a" })
		t.eq(sim.m.owner, nil, "not yet")
		sim.step(50, { "a" })
		t.eq(sim.m.owner, "a")
		local lost = contest(nil, { "a" })
		lost.m:startHold("a", 1, 0, lost.s.env)
		lost.step(500)
		t.ok(lost.m.holds.holds.a, "still fine at 0.5 s")
		lost.step(50)
		t.no(lost.m.holds.holds.a, "dropped after the timeout")
		lost.step(1_000)
		t.eq(lost.m.owner, nil)
	end)

	t.test("T05 finishing on the same step as a rival's hold counts as a win", function()
		local sim = contest(nil, { "a", "c" })
		sim.take("a")
		sim.step(9_000)
		t.eq(sim.m.entries.a.charge, 9_000)
		t.ok(sim.m:startHold("c", 1, sim.now, sim.s.env))
		sim.step(1_000, { "c" })
		t.eq(sim.m.outcome.winner, "a", "ten seconds came first")
		t.eq(sim.count("captured"), 1)
	end)

	t.test("T05 progress survives being beaten and the finish is exact", function()
		local sim = contest(nil, { "a", "c" })
		sim.take("a")
		sim.step(8_000)
		sim.take("c")
		t.eq(sim.m.entries.a.charge, 9_000)
		t.eq(sim.m.entries.c.charge, 0)
		sim.step(2_000)
		sim.take("a")
		t.eq(sim.m.entries.a.charge, 9_000, "nothing lost")
		sim.step(975)
		t.eq(sim.m.outcome, nil)
		sim.step(25)
		t.eq(sim.m.outcome.winner, "a")
		t.eq(sim.m.outcome.kind, "complete")
		t.eq(sim.count("finished"), 1)
		sim.step(1_000)
		t.eq(sim.count("finished"), 1, "one result only")
	end)

	t.test("reaching ten seconds beats a knock-out in the same step", function()
		local sim = contest(nil, { "a" })
		sim.take("a")
		sim.step(9_950)
		sim.s.dead.a = true
		sim.step(50)
		t.eq(sim.m.outcome.winner, "a")
	end)

	t.test("the document example: 9.00 red, 8.20 green, 3.00 blue", function()
		local sim = contest(nil, { "red", "green", "blue" })
		for id, charge in { red = 9_000, green = 8_200, blue = 3_000 } do
			sim.m.entries[id].charge = charge
		end
		sim.take("green")
		sim.step(1_750)
		t.eq(sim.m.outcome, nil)
		sim.step(50)
		t.eq(sim.m.outcome.winner, "green")
		local other = contest(nil, { "red", "green", "blue" })
		for id, charge in { red = 9_000, green = 8_200, blue = 3_000 } do
			other.m.entries[id].charge = charge
		end
		other.m.entries.red.reachedAt = 1
		other.step(43_500)
		other.take("blue")
		other.step(500)
		t.eq(other.m.outcome.winner, "red", "holding the lever last gives nothing")
	end)

	t.test("T06 equal scores go to whoever reached them first", function()
		local sim = contest(nil, { "a", "c" })
		sim.take("a")
		sim.step(3_000)
		sim.m:release("a", "given_up")
		sim.take("c")
		sim.step(3_000)
		sim.m:release("c", "given_up")
		t.eq(sim.m.entries.a.charge, sim.m.entries.c.charge)
		sim.step(45_000)
		t.eq(sim.m.outcome.winner, "a")
		t.eq(sim.m.outcome.kind, "timeout")
	end)

	t.test("T06 nobody scored: no winner", function()
		local sim = contest(nil, { "a", "c" })
		sim.step(45_000)
		t.eq(sim.m.outcome.kind, "none")
		t.eq(sim.m.outcome.winner, nil)
	end)

	t.test("T06 a player who left is never ranked", function()
		local sim = contest(nil, { "a", "c" })
		sim.take("a")
		sim.step(8_000)
		sim.m:leave("a")
		t.eq(sim.m.owner, nil, "lever is free at once")
		sim.take("c")
		sim.step(1_000)
		sim.step(45_000)
		t.eq(sim.m.outcome.winner, "c")
		t.eq(#sim.m:ranking(), 1)
	end)

	t.test("returning restores the charge but not the lever", function()
		local sim = contest(nil, { "a" })
		sim.take("a")
		sim.step(4_000)
		sim.m:leave("a")
		sim.step(1_000)
		t.ok(sim.m:rejoin("a"))
		t.eq(sim.m.entries.a.charge, 4_000)
		t.eq(sim.m.owner, nil)
	end)

	t.test("two seconds of protection, gone at once when the owner falls", function()
		local sim = contest(nil, { "a", "c" })
		sim.take("a")
		local ok, reason = sim.m:startHold("c", 1, sim.now, sim.s.env)
		t.no(ok)
		t.eq(reason, "locked")
		sim.s.dead.a = true
		sim.step(50)
		t.eq(sim.m.owner, nil)
		t.ok(sim.m:startHold("c", 1, sim.now, sim.s.env), "free again")
		local timed = contest(nil, { "a", "c" })
		timed.take("a")
		timed.step(2_000)
		t.ok(timed.m:startHold("c", 1, timed.now, timed.s.env), "open after two seconds")
	end)

	t.test("outside the ring the score pauses and 0.35 s ends control", function()
		local sim = contest(nil, { "a" })
		sim.take("a")
		sim.step(1_000)
		sim.s.out.a = true
		sim.step(50)
		local atExit = sim.m.entries.a.charge
		sim.step(250)
		t.eq(sim.m.owner, "a", "still inside the grace time")
		t.eq(sim.m.entries.a.charge, atExit, "no credit outside")
		sim.s.out.a = nil
		sim.step(100)
		t.eq(sim.m.owner, "a", "came back in time")
		sim.s.out.a = true
		sim.step(450)
		t.eq(sim.m.owner, nil)
	end)

	t.test("a server stall pauses score and clock together", function()
		local sim = contest(nil, { "a" })
		sim.take("a")
		local charge, left = sim.m.entries.a.charge, sim.m.remaining
		sim.m:step(sim.now + 5_000, sim.s.env)
		t.eq(sim.m.entries.a.charge - charge, 250)
		t.eq(left - sim.m.remaining, 250)
	end)

	t.test("everyone mode: each finisher takes one copy and stands aside", function()
		local sim = contest({ mode = "everyone" }, { "a", "c", "d" })
		sim.take("a")
		sim.step(10_000)
		t.eq(sim.m.outcome, nil, "others may still try")
		t.eq(sim.m.owner, nil)
		local ok, reason = sim.m:startHold("a", 1, sim.now, sim.s.env)
		t.no(ok)
		t.eq(reason, "already_done")
		sim.take("c")
		sim.step(10_000)
		sim.step(45_000)
		t.eq(#sim.m.outcome.completions, 2)
		t.eq(sim.m.outcome.kind, "everyone")
	end)

	t.test("T07 recovery: one second, prior score decides a tie, outsiders refused", function()
		local sim = contest({ mode = "recovery", eligible = { a = true, c = true }, prior = { a = 1_000, c = 4_000 } }, { "a", "c", "x" })
		local ok, reason = sim.m:startHold("x", 1, 0, sim.s.env)
		t.no(ok)
		t.eq(reason, "not_eligible")
		sim.m:startHold("a", 1, 0, sim.s.env)
		sim.m:startHold("c", 1, 0, sim.s.env)
		sim.step(1_000, { "a", "c" })
		t.eq(sim.m.outcome.winner, "c")
		t.eq(#sim.m.outcome.completions, 1)
		local failed = contest({ mode = "recovery", eligible = { a = true } }, { "a" })
		failed.step(8_000)
		t.eq(failed.m.outcome.kind, "recoveryFailed")
	end)

	t.test("auxiliary node: 0.8 s hold, three unbroken seconds, twelve second limit", function()
		local yes = function()
			return true
		end
		local node = NodeMachine.new(0)
		local now = 0
		local function run(ms, keep)
			local winner
			for _ = 1, ms / 50 do
				now += 50
				if keep then
					node:keepHold(keep, now)
				end
				winner = node:step(now, yes, yes) or winner
			end
			return winner
		end
		t.ok(node:startHold("a", 0, true))
		run(800, "a")
		t.eq(node.owner, "a")
		run(2_000)
		t.ok(node:startHold("c", now, true))
		run(800, "c")
		t.eq(node.owner, "c", "taken over")
		t.eq(run(2_950), nil)
		t.eq(run(50), "c", "three seconds without a break")
		node = NodeMachine.new(0)
		now = 0
		node:startHold("a", 0, true)
		run(800, "a")
		run(1_500)
		node:startHold("c", now, true)
		run(800, "c")
		run(500)
		node:remove("c")
		t.eq(run(12_000), "a", "longest streak wins at the limit")
	end)
end
