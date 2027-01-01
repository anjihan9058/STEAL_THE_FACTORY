--!strict
-- Losing-streak aid. It never touches capture progress and fires once per threshold.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local RewardRules = require(script.Parent.Parent.Domain.RewardRules)
local Actor = require(script.Parent.Parent.Actors.Actor)

local S = Config.Streak

local StreakService = {}
StreakService.__index = StreakService

function StreakService.new(ctx: any)
	return setmetatable({ ctx = ctx, gifts = {} :: { [number]: string } }, StreakService)
end

function StreakService.settle(self: any, ranking: { number }, winners: { [number]: boolean }, recovery: boolean)
	local competitive = #ranking >= S.MinHumans
	for _, userId in ranking do
		local session = self.ctx.sessions:get(userId)
		if session then
			local profile = session.profile
			if winners[userId] then
				-- A recovery win is not a competitive win, so it leaves the count as it was.
				if not recovery and profile.lossStreak ~= 0 then
					profile.lossStreak = 0
					profile.flags.aidShield = nil
					profile.flags.aidFoam = nil
					self.ctx.sessions:touch(session)
				end
			elseif competitive then
				profile.lossStreak += 1
				if profile.lossStreak == S.Shield then
					profile.flags.aidShield = true
				elseif profile.lossStreak == S.Foam then
					profile.flags.aidFoam = true
				elseif profile.lossStreak >= S.Shards then
					self.gifts[userId] = RewardRules.scarcestRare(profile)
					profile.lossStreak = 0
				end
				self.ctx.sessions:touch(session)
			end
		end
	end
end

function StreakService.takeGift(self: any, userId: number): string?
	local gift = self.gifts[userId]
	self.gifts[userId] = nil
	return gift
end

-- Handed out at the start of the next contest.
function StreakService.openingAid(self: any)
	for _, actor in self.ctx.actors do
		if actor.kind == "human" then
			actor.halfNextHit = false
			local session = self.ctx.sessions:get(actor.userId)
			if session then
				local flags = session.profile.flags
				if flags.aidShield then
					flags.aidShield = nil
					actor.halfNextHit = true
					self.ctx.sessions:touch(session)
					self.ctx.net:presentTo(actor.userId, "toast", { key = "Aid.Shield", tone = "good" })
				end
				if flags.aidFoam then
					flags.aidFoam = nil
					self.ctx.combat:giveWeapon(actor, "W05", S.FoamUses, "aid")
					self.ctx.sessions:touch(session)
					self.ctx.net:presentTo(actor.userId, "toast", { key = "Aid.Foam", tone = "good" })
				end
			end
		end
	end
end

StreakService.humanId = Actor.humanId

return StreakService
