-- T19: leases, failures, migrations and "never overwrite what could not be read".
local Runtime = require("../harness/Runtime")

return function(t)
	local function setup()
		local rt = Runtime.new()
		local MemoryStore = rt:server("Persistence/MemoryStore")
		local ProfileStore = rt:server("Persistence/ProfileStore")
		local store = MemoryStore.new()
		local serial = 0
		local function server(job)
			return ProfileStore.new({
				store = store,
				job = job,
				utc = function()
					return rt:utc()
				end,
				uid = function()
					serial += 1
					return job .. serial
				end,
				jitter = function()
					return 0.5
				end,
				encode = Runtime.encode,
			})
		end
		local function run(f)
			local done, a, b = false, nil, nil
			rt.task.spawn(function()
				a, b = f()
				done = true
			end)
			local waited = 0
			while not done and waited < 300 do
				rt:advance(0.5)
				waited += 0.5
			end
			return a, b, done
		end
		return rt, store, server, run
	end

	t.test("T19 a second server waits for the lease and the first keeps its writes", function()
		local rt, store, server, run = setup()
		local a, b = server("A"), server("B")
		local one = run(function()
			return a:load(7)
		end)
		one.profile.coins = 777
		local session, reason = run(function()
			return b:tryLoad(7)
		end)
		t.eq(session, nil)
		t.eq(reason, "leased")
		t.ok(run(function()
			a:markDirty(one)
			return a:release(one)
		end))
		local two = run(function()
			return b:load(7)
		end)
		t.eq(two.profile.coins, 777)
		t.ok(two.epoch > one.epoch)
		t.eq(store.data["u:7"].lease.job, "B")
	end)

	t.test("T19 after the lease expires the old server can never write again", function()
		local rt, store, server, run = setup()
		local a, b = server("A"), server("B")
		local old = run(function()
			return a:load(7)
		end)
		rt:advance(95)
		local new = run(function()
			return b:load(7)
		end)
		new.profile.coins = 900
		b:markDirty(new)
		t.ok(run(function()
			return b:saveNow(new)
		end))
		old.profile.coins = 1
		a:markDirty(old)
		t.no(run(function()
			return a:saveNow(old)
		end))
		t.eq(old.status, "lost")
		t.eq(store.data["u:7"].coins, 900)
		t.no(run(function()
			return a:release(old)
		end))
		t.eq(store.data["u:7"].coins, 900)
	end)

	t.test("T19 a failed read never becomes an empty profile", function()
		local rt, store, server, run = setup()
		local a = server("A")
		store.data["u:7"] = nil
		store.offline = true
		local session, reason = run(function()
			return a:tryLoad(7)
		end)
		t.eq(session, nil)
		t.eq(reason, "store_error")
		store.offline = false
		t.eq(store.data["u:7"], nil)
		t.ok(rt)
	end)

	t.test("T19 damaged and newer records are refused and left exactly as they were", function()
		for label, record in {
			newer = { schema = 99, coins = 5 },
			damaged = { schema = 3, coins = 5 },
			text = { schema = "x" },
			negative = { schema = 0 },
		} do
			local _, store, server, run = setup()
			store.data["u:7"] = record
			local before = Runtime.encode(record)
			local session = run(function()
				return server("A"):load(7)
			end)
			t.eq(session, nil, label)
			t.eq(Runtime.encode(store.data["u:7"]), before, label .. " record changed")
		end
	end)

	t.test("T19 versions 1, 2 and 3 all read forward", function()
		local rt, store, server, run = setup()
		local Schema = rt:server("Persistence/ProfileSchema")
		local function base()
			return Schema.fresh(7, rt:utc(), function()
				return "item"
			end)
		end
		local one = base()
		one.schema = 1
		one.coins = nil
		one.coinsMilli = 12_345_678
		one.windows, one.appliedTrades, one.settings, one.arena, one.tickets, one.pendingUses = nil, nil, { shake = false }, nil, nil, nil
		one.useSeq, one.roundRefs, one.legendaryWins, one.lossStreak, one.bountyPairs, one.equipped, one.entitlements = nil, nil, nil, nil, nil, nil, nil
		one.season = { id = 1, stars = 40 }
		local two = base()
		two.schema = 2
		two.coins = 50
		two.settings = nil
		two.tickets = nil
		two.season = nil
		local three = base()
		for version, record in { one, two, three } do
			store.data["u:7"] = record
			local session = run(function()
				return server("S" .. version):load(7)
			end)
			t.ok(session, "version " .. version)
			t.eq(session.profile.schema, 3)
			if version == 1 then
				t.eq(session.profile.coins, 12_345)
				t.eq(session.profile.coinsMilli, 678)
				t.eq(session.profile.settings.shake, false)
				t.eq(session.profile.season.stars, 40)
				t.eq(session.profile.season.claimed, 0)
			elseif version == 2 then
				t.eq(session.profile.coins, 50)
			end
			t.eq(session.profile.inventory.item.catalogId, "F01")
			run(function()
				return true
			end)
		end
	end)

	t.test("T19 retries at 1, 2, 4 and 8 seconds and never reports a failure as success", function()
		local rt, store, server, run = setup()
		local a = server("A")
		local codes = {}
		a.onError = function(_, code)
			table.insert(codes, code)
		end
		local session = run(function()
			return a:load(7)
		end)
		session.profile.coins = 10
		a:markDirty(session)
		store.failBefore = 3
		local began = rt.time
		t.ok(run(function()
			return a:saveNow(session)
		end))
		t.ok(rt.time - began >= 7, "waited between attempts")
		t.eq(#codes, 3)
		t.eq(store.data["u:7"].coins, 10)
		session.profile.coins = 20
		a:markDirty(session)
		store.failBefore = 99
		t.no(run(function()
			return a:saveNow(session)
		end))
		t.eq(store.data["u:7"].coins, 10)
	end)

	t.test("T19 a write that landed but reported an error is safe to repeat", function()
		local _, store, server, run = setup()
		local a = server("A")
		local session = run(function()
			return a:load(7)
		end)
		session.profile.coins = 33
		a:markDirty(session)
		store.failAfter = 1
		t.ok(run(function()
			return a:release(session)
		end))
		t.eq(store.data["u:7"].coins, 33)
		t.eq(store.data["u:7"].lease, nil)
	end)

	t.test("T19 long outage freezes actions, recovery thaws them", function()
		local rt, store, server, run = setup()
		local a = server("A")
		local session = run(function()
			return a:load(7)
		end)
		store.offline = true
		for _ = 1, 70 do
			rt:advance(1)
			a:tick()
		end
		t.eq(session.status, "frozen")
		store.offline = false
		for _ = 1, 20 do
			rt:advance(1)
			a:tick()
		end
		t.eq(session.status, "ready")
	end)

	t.test("one queue per player: many requests, few writes, newest data", function()
		local rt, store, server, run = setup()
		local a = server("A")
		local session = run(function()
			return a:load(7)
		end)
		store.latency = 1
		local before = store.writes
		local done = 0
		for index = 1, 20 do
			rt.task.spawn(function()
				session.profile.coins = index
				a:markDirty(session)
				if a:saveNow(session) then
					done += 1
				end
			end)
		end
		rt:advance(10)
		t.eq(done, 20)
		t.ok(store.writes - before <= 3, "writes were merged: " .. (store.writes - before))
		t.eq(store.data["u:7"].coins, 20)
	end)
end
