-- T08, T09, T15: ranges, walls, ammunition, control immunity and protection, on the running server.
local Game = require("../harness/Game")

return function(t)
	local function duel(options)
		local g = Game.new(options)
		g:join(101)
		g:join(102)
		t.ok(g:untilState("Contest", 30), "contest starts")
		-- Robots stay out of these checks.
		g.ctx.flags.values.BotsEnabled = false
		g:run(0.1)
		local a, b = g:actor(101), g:actor(102)
		return g, a, b
	end
	local function face(g, distance, angle)
		-- Places the pair along north, with the target at the given distance from the shooter.
		angle = angle or 0
		g:put(101, 0, 10)
		local x, z = math.sin(angle) * distance, 10 - math.cos(angle) * distance
		g:put(102, x, z)
		local a, b = g:actor(101), g:actor(102)
		for _, actor in { a, b } do
			actor.spawnProtectUntil = 0
			actor.hp = 100
			actor.pushes = {}
			actor.controlImmuneUntil = 0
			actor.stunUntil = 0
			actor.control = nil
			actor.readyAt = {}
			actor.shieldUntil = 0
			actor.slowUntil = 0
		end
		return a, b
	end
	local function fire(g, actor, slot, dx, dz)
		return g.ctx.combat:attack(actor, slot, g.rt.env.Vector3.new(dx, 0, dz).Unit, g.rt:now())
	end

	t.test("T09 every weapon stops exactly at its range and never goes below zero uses", function()
		local g = duel()
		local Weapons = g.rt:shared("Catalogs/Weapons")
		for _, weapon in Weapons.List do
			if weapon.shape == "line" or weapon.shape == "cone" then
				for _, case in { { weapon.range - 0.05, true }, { weapon.range + 0.05, false } } do
					local a, b = face(g, case[1])
					local slot = if weapon.id == "W00" then "bat" else "weapon"
					if slot == "weapon" then
						g.ctx.combat:giveWeapon(a, weapon.id, weapon.uses, "test")
					end
					local seqBefore = #g.messages
					fire(g, a, slot, 0, -1)
					local touched = b.hp < 100 or b.control ~= nil or #b.pushes > 0 or b.slowUntil > g.rt:now()
					if weapon.effect == "swap" then
						touched = math.abs(b.pos.Z - 10) < 0.1
					end
					t.eq(touched, case[2], weapon.id .. " at " .. case[1])
					if b.hp < 100 then
						t.eq(100 - b.hp, weapon.damage, weapon.id .. " damage")
					end
					t.ok(#g.messages >= seqBefore)
				end
			elseif weapon.shape == "circle" then
				for _, case in { { weapon.radius - 0.05, true }, { weapon.radius + 0.05, false } } do
					local a, b = face(g, case[1])
					g.ctx.combat:giveWeapon(a, weapon.id, weapon.uses, "test")
					fire(g, a, "weapon", 0, -1)
					if weapon.windupMs then
						t.eq(b.hp, 100, weapon.id .. " waits for its warning")
						g:run(weapon.windupMs / 1000 + 0.05)
					end
					local touched = b.hp < 100 or b.control ~= nil or #b.pushes > 0
					t.eq(touched, case[2], weapon.id .. " at " .. case[1])
				end
			end
			if weapon.uses > 0 and weapon.shape ~= "self" then
				local a = face(g, 5)
				g.ctx.combat:giveWeapon(a, weapon.id, weapon.uses, "test")
				local fired = 0
				for _ = 1, weapon.uses + 3 do
					face(g, 5)
					if fire(g, a, "weapon", 0, -1) then
						fired += 1
					end
					t.ok(a.weapon == nil or a.weapon.uses > 0, weapon.id .. " uses never reach zero while held")
				end
				t.eq(fired, weapon.uses, weapon.id .. " shots")
			end
			g.ctx.combat:clearProjectiles()
		end
	end)

	t.test("T09 cooldowns hold for every weapon", function()
		local g = duel()
		local Weapons = g.rt:shared("Catalogs/Weapons")
		for _, weapon in Weapons.List do
			if weapon.uses > 1 then
				local a = face(g, 5)
				g.ctx.combat:giveWeapon(a, weapon.id, weapon.uses, "test")
				t.ok(fire(g, a, "weapon", 0, -1), weapon.id)
				local ok, reason = fire(g, a, "weapon", 0, -1)
				t.no(ok)
				t.eq(reason, "cooldown", weapon.id)
			end
		end
	end)

	t.test("T09 cover blocks every shot and lob", function()
		local g = duel()
		local Layout = g.Layout
		local cover = Layout.Covers[1]
		local inner, outer = 22 - 4, 22 + 4
		local ax, az = Layout.polar(cover.angle, inner)
		local bx, bz = Layout.polar(cover.angle, outer)
		for _, id in { "W01", "W02", "W05", "W06", "W07", "W08", "W10", "W11", "W12", "W19", "W14", "W20" } do
			local a, b = face(g, 5)
			g:put(101, ax, az)
			g:put(102, bx, bz)
			a.spawnProtectUntil, b.spawnProtectUntil = 0, 0
			local weapon = g.ctx.catalogs.weapon(id)
			g.ctx.combat:giveWeapon(a, id, weapon.uses, "test")
			fire(g, a, "weapon", bx - ax, bz - az)
			g:run((weapon.windupMs or 0) / 1000 + 0.1)
			t.eq(b.hp, 100, id .. " damage through cover")
			t.eq(b.control, nil, id .. " control through cover")
			t.eq(#b.pushes, 0, id .. " push through cover")
		end
	end)

	t.test("T09 no damage in the safe zone or from outside the arena", function()
		local g = duel()
		local a, b = face(g, 5)
		g:put(101, 0, 47)
		g:put(102, 0, 41)
		a.spawnProtectUntil, b.spawnProtectUntil = 0, 0
		local ok, reason = fire(g, a, "bat", 0, -1)
		t.no(ok)
		t.eq(reason, "safe_zone")
		g:put(101, 0, 40)
		g:put(102, 0, 44)
		g.ctx.combat:giveWeapon(a, "W01", 7, "test")
		t.ok(fire(g, a, "weapon", 0, 1))
		t.eq(b.hp, 100, "target outside the arena")
	end)

	t.test("boomerang: once each way, twice at most", function()
		local g = duel()
		local a, b = face(g, 10)
		g.ctx.combat:giveWeapon(a, "W04", 3, "test")
		fire(g, a, "weapon", 0, -1)
		g:run(1.2)
		t.eq(100 - b.hp, 24)
		t.eq(a.weapon.uses, 2)
	end)

	t.test("banana: six seconds, first victim only", function()
		local g = duel()
		local a, b = face(g, 12)
		g.ctx.combat:giveWeapon(a, "W09", 3, "test")
		g.ctx.combat:attack(a, "weapon", g.rt.env.Vector3.new(0, -0.2, -1).Unit, g.rt:now())
		t.ok(next(g.ctx.combat.projectiles), "trap exists")
		g:put(102, 30, 0)
		g:run(6.5)
		t.eq(next(g.ctx.combat.projectiles), nil, "trap expired")
		t.eq(b.control, nil)
	end)

	t.test("black hole moves one person at most seven studs", function()
		local g = duel()
		local a, b = face(g, 18)
		g.ctx.combat:giveWeapon(a, "W16", 1, "test")
		local before = b.pos
		g:put(102, 8, 10 - 18)
		b.spawnProtectUntil = 0
		before = b.pos
		fire(g, a, "weapon", 0, -1)
		g:run(2.2)
		local moved = (b.pos - before).Magnitude
		t.ok(moved > 2, "pulled " .. moved)
		t.ok(moved <= 7.6, "limit " .. moved)
	end)

	t.test("T08 immunity blocks a second hard control for 2.5 s after the first ends", function()
		local g = duel()
		local a, b = face(g, 8)
		g.ctx.combat:giveWeapon(a, "W06", 2, "test")
		fire(g, a, "weapon", 0, -1)
		t.eq(b.control, "freeze")
		local freeUntil = b.controlUntil
		g:run(1.25)
		t.eq(b.control, nil)
		g.ctx.combat:giveWeapon(a, "W12", 2, "test")
		fire(g, a, "weapon", 0, -1)
		t.eq(b.control, nil, "immune")
		g:run((freeUntil + 2_500 - g.rt:now()) / 1000 + 0.05)
		g:put(101, b.pos.X, b.pos.Z + 8)
		a.readyAt = {}
		fire(g, a, "weapon", 0, -1)
		t.eq(b.control, "float", "allowed after the window")
	end)

	t.test("forced push never exceeds 55 inside one second", function()
		local g = duel()
		local _, b = face(g, 5)
		local total = 0
		for _ = 1, 6 do
			total += g.ctx.status:push(b, 0, -1, 24, g.rt:now(), 0)
		end
		t.eq(total, 55)
	end)

	-- Fractional speeds can add up to a hair over 55; the next push must be refused, not crash the tick.
	t.test("fractional pushes at the cap are refused quietly", function()
		local g = duel()
		local _, b = face(g, 5)
		local total = 0
		for _, speed in { 20.1, 20.6, 14.2, 10, 5, 17.6 } do
			total += g.ctx.status:push(b, 0, -1, speed, g.rt:now(), 0)
		end
		t.near(total, 55, 1e-6)
	end)

	t.test("knock-out: three seconds, outside bat reach, two seconds of protection", function()
		local g = duel()
		local a, b = face(g, 5)
		b.hp = 10
		fire(g, a, "bat", 0, -1)
		t.no(b.alive)
		t.eq(g:count("down"), 1)
		g:run(2.9)
		t.no(b.alive, "still waiting")
		g:run(0.2)
		t.ok(b.alive)
		t.eq(b.hp, 100)
		t.near(g.Layout.radius(b.pos.X, b.pos.Z), 48, 0.1, "respawn radius")
		t.ok(b.spawnProtectUntil > g.rt:now(), "protected")
	end)

	t.test("health returns after five quiet seconds at ten a second", function()
		local g = duel()
		local _, b = face(g, 20)
		b.hp = 50
		b.lastHurtAt = g.rt:now()
		g:run(4.9)
		t.eq(b.hp, 50)
		g:run(2.1)
		t.near(b.hp, 70, 2)
	end)

	t.test("T15 protection ends the moment its owner attacks or starts a hold", function()
		local g = duel()
		local a = face(g, 30)
		g:put(101, 0, 4)
		a.spawnProtectUntil = g.rt:now() + 2_000
		a.shieldUntil = g.rt:now() + 2_000
		g:capture(101, "start")
		t.ok(a.spawnProtectUntil <= g.rt:now(), "spawn protection ended")
		t.ok(a.shieldUntil <= g.rt:now(), "shield ended")
	end)

	t.test("T08 taking the lever five times pays one weapon", function()
		local g, a = duel()
		g:put(101, 0, 4)
		g:put(102, 0, 60)
		for _ = 1, 5 do
			g:capture(101, "start")
			g:run(1.05, function()
				g:capture(101, "keep")
			end)
			t.ok(g.ctx.capture:isOwner(a.actorId), "owner")
			g:capture(101, "release")
			g:run(0.1)
		end
		t.eq(g:count("weapon", function(x)
			return x.seat == a.seatId and x.source == "capture"
		end), 1)
	end)

	t.test("T15 no double ownership and no recall while capturing", function()
		local g, a = duel()
		g:put(101, 0, 4)
		g:put(102, 0, 60)
		g:capture(101, "start")
		local answer = g:manage(101, "recall")
		t.code(answer, "capturing")
		g:run(1.1, function()
			g:capture(101, "keep")
		end)
		t.ok(g.ctx.capture:isOwner(a.actorId) or not a.alive, "holds the lever")
		local x, z = g.ctx.nodes:position(1)
		t.ok(x and z)
		g:interact(101, "node:1", "start")
		t.eq(g.ctx.nodes:isOwner(a.actorId), false)
		local machine = g.ctx.nodes.nodes[1].machine
		t.ok(machine == nil or machine.holds.holds[a.actorId] == nil, "node refuses the lever owner")
	end)

	t.test("recall: two second cast, cancelled by a hit, twenty second wait", function()
		local g, a, b = duel()
		face(g, 5)
		a.lastHostileAt = -1e9
		t.good(g:manage(101, "recall"))
		b.readyAt = {}
		fire(g, b, "bat", 0, 1)
		t.eq(a.recallUntil, nil, "interrupted")
		t.code(g:manage(101, "recall"), "in_combat")
		g:run(5)
		g:put(102, 0, 60)
		t.good(g:manage(101, "recall"))
		g:run(2.1)
		t.near(g.Layout.radius(a.pos.X, a.pos.Z), 96, 0.5, "home")
		t.code(g:manage(101, "recall"), "cooldown")
	end)
end
