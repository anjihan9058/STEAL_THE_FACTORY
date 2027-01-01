--!strict
-- Development commands. The kernel creates this service only when the environment allows test tools.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local ItemOps = require(script.Parent.Parent.Domain.ItemOps)

local QaService = {}
QaService.__index = QaService

function QaService.new(ctx: any)
	assert(ctx.env.testTools and ctx.env.name ~= "live", "test tools are never available on live servers")
	return setmetatable({ ctx = ctx }, QaService)
end

function QaService.run(self: any, session: any, p: { [string]: any }): (boolean, string?, any)
	local key, value = p.key, p.value
	if key == "event" and type(value) == "string" then
		self.ctx.events:trigger(value, self.ctx.clock.now())
		return true, nil, nil
	elseif key == "coins" and type(value) == "number" then
		return self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
			profile.coins += math.floor(math.clamp(value, 0, 1e12))
			return true, nil
		end, true)
	elseif key == "dust" and type(value) == "number" then
		return self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
			profile.dust += math.floor(math.clamp(value, 0, 1e6))
			return true, nil
		end, true)
	elseif key == "give" and type(value) == "string" and self.ctx.catalogs.producer(value) then
		return self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
			for _ = 1, p.amount or 1 do
				ItemOps.grant(profile, { catalogId = value, source = "central" }, { uid = self.ctx.uid, utc = self.ctx.clock.utc() })
			end
			return true, nil
		end, true)
	elseif key == "fill" then
		-- Every factory on the server gets twelve working machines: the load case of acceptance test T23.
		local producers = self.ctx.catalogs.Producers
		local index = 0
		for _, other in self.ctx.sessions:all() do
			index += 1
			local first = index * 12
			self.ctx.sessions:transact(other, function(profile: Types.Profile): (boolean, string?)
				profile.upgrades.slots = Config.Economy.MaxSlots
				for slot = 1, Config.Economy.MaxSlots do
					if not profile.slots[tostring(slot)] then
						local producer = producers[(first + slot * 5) % #producers + 1]
						local where, uid = ItemOps.grant(profile, { catalogId = producer.id, source = "central" }, { uid = self.ctx.uid, utc = self.ctx.clock.utc() })
						if where == "storage" and uid then
							ItemOps.place(profile, uid, slot)
						end
					end
				end
				return true, nil
			end, true)
		end
		self.ctx.plots:publishAll()
		return true, nil, nil
	elseif key == "arena" then
		self.ctx.arena:run()
		return true, nil, nil
	elseif key == "flag" and type(value) == "string" then
		local name = value
		return self.ctx.flags:set(name, not self.ctx.flags:get(name)), nil, nil
	elseif key == "weapon" and type(value) == "string" and self.ctx.catalogs.weapon(value) then
		local actor = self.ctx.hooks.actorOf(session.userId)
		if actor then
			self.ctx.combat:giveWeapon(actor, value, self.ctx.catalogs.weapon(value).uses, "qa")
		end
		return true, nil, nil
	elseif key == "receipt" and type(value) == "string" and self.ctx.env.name == "dev" then
		local port: any = self.ctx.commercePort
		local simulate: ((any, number, any) -> boolean)? = port.simulate
		if simulate == nil then
			return false, "bad_op", nil
		end
		return simulate(port, session.userId, value), nil, nil
	end
	return false, "bad_op", nil
end

return QaService
