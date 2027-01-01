--!strict
-- Decisions for practice robots. Reads a plain view of the world and returns an intention; it never moves anything.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalogs = require(Shared.Catalogs)
local Weapons = require(Shared.Catalogs.Weapons)

local B = Config.Bots

export type Style = "lever" | "pusher" | "guard"

export type Mind = {
	style: Style,
	targetId: string?,
	attacked: { string }, -- last two victims
	attackedAt: number,
	readyToReactAt: number,
	retreatUntil: number,
	goal: string,
	noticed: { [string]: number }, -- plan -> last time it was on its mind
}

export type Seen = { id: string, human: boolean, x: number, z: number, distance: number, hp: number, visible: boolean, owner: boolean, holding: boolean, charge: number }

export type View = {
	now: number,
	x: number,
	z: number,
	hp: number,
	isOwner: boolean,
	holding: boolean,
	hasOwner: boolean,
	locked: boolean,
	canContest: boolean,
	weapon: string?,
	weaponReady: boolean,
	batReady: boolean,
	others: { Seen },
	mayControl: (id: string) -> boolean, -- false while another robot just controlled this person
}

export type Intent = {
	kind: "wait" | "hold" | "attack" | "approach" | "keep" | "retreat",
	targetId: string?,
	x: number?,
	z: number?,
	slot: ("bat" | "weapon")?,
	hold: boolean,
}

local BotBrain = {}

function BotBrain.new(rng: any): Mind
	local roll = rng:int(1, 100)
	local S = B.Styles
	local style: Style = if roll <= S.lever then "lever" elseif roll <= S.lever + S.pusher then "pusher" else "guard"
	return { style = style, targetId = nil, attacked = {}, attackedAt = 0, readyToReactAt = 0, retreatUntil = 0, goal = "", noticed = {} }
end

local function near(distance: number): number
	return B.Score.near * math.clamp(1 - distance / B.SightStuds, 0, 1)
end

-- Reach of the best attack available right now, and which slot it uses.
function BotBrain.choice(view: View, seen: Seen): (("bat" | "weapon")?, number)
	if view.weapon and view.weaponReady then
		local weapon = Catalogs.weapon(view.weapon)
		if weapon and weapon.shape ~= "self" then
			local reach = if weapon.shape == "circle" then (weapon.radius or 6) - 1 else weapon.range
			local controls = weapon.effect ~= nil and Weapons.Control[weapon.effect] == true
			if seen.distance <= reach and (not controls or view.mayControl(seen.id)) then
				return "weapon", reach
			end
		elseif weapon and weapon.id == "W18" and seen.distance <= 9 then
			return "weapon", 9
		end
	end
	if view.batReady and seen.distance <= 5.5 then
		return "bat", 5.5
	end
	return nil, 5
end

function BotBrain.think(mind: Mind, view: View, rng: any): Intent
	local now = view.now
	if view.hp < B.RetreatHp and mind.retreatUntil < now - 6_000 and not view.isOwner then
		mind.retreatUntil = now + B.RetreatMs
	end
	if now < mind.retreatUntil then
		return { kind = "retreat", hold = false }
	end
	if not view.canContest then
		return { kind = "wait", hold = false }
	end

	local options: { { score: number, intent: Intent } } = {}
	local leverDistance = math.sqrt(view.x * view.x + view.z * view.z)
	if not view.isOwner and not view.locked then
		local score = B.Score.capture + near(leverDistance) + (if mind.style == "lever" then 12 else 0) + (if view.holding then 20 else 0)
		table.insert(options, { score = score, intent = { kind = "hold", x = 0, z = 0, hold = true } :: Intent })
	end
	local topCharge = 0
	for _, seen in view.others do
		topCharge = math.max(topCharge, seen.charge)
	end
	for _, seen in view.others do
		if seen.visible then
			local score = near(seen.distance)
			if seen.owner then
				score += B.Score.contest + (if topCharge > 0 and seen.charge >= topCharge then 10 else 0) + 12
			elseif seen.holding then
				score += B.Score.contest
			elseif seen.distance <= 7 then
				score += 16
			end
			if mind.style == "pusher" then
				score += 12
			elseif mind.style == "guard" and view.isOwner then
				score += 15
			end
			if mind.attacked[1] == seen.id and mind.attacked[2] == seen.id and now - mind.attackedAt < B.RepeatForgetMs then
				score += B.Score.repeatPenalty
			end
			local slot = BotBrain.choice(view, seen)
			local intent: Intent = {
				kind = (if slot then "attack" else "approach") :: any,
				targetId = seen.id,
				x = seen.x,
				z = seen.z,
				slot = slot,
				-- Keep working the lever while swinging at someone in reach.
				hold = view.holding,
			}
			if view.isOwner and not slot and seen.distance > 10 then
				score -= 30
			end
			table.insert(options, { score = score, intent = intent })
		end
	end
	if view.isOwner then
		table.insert(options, { score = 34, intent = { kind = "keep", hold = false } :: Intent })
	end
	if #options == 0 then
		return { kind = (if view.locked then "approach" else "wait") :: any, x = 0, z = 0, hold = false }
	end

	local best = -math.huge
	local ties: { Intent } = {}
	for _, option in options do
		if option.score > best + 1e-6 then
			best = option.score
			ties = { option.intent }
		elseif math.abs(option.score - best) <= 1e-6 then
			table.insert(ties, option.intent)
		end
	end
	local chosen = if #ties == 1 then ties[1] else rng:pick(ties)

	-- A new plan or a new target takes a human-like moment to act on.
	local goal = chosen.kind .. ":" .. (chosen.targetId or "")
	local family = if chosen.targetId then "t:" .. chosen.targetId else chosen.kind
	if mind.goal ~= family then
		mind.goal = family
		-- Going back to something it was already dealing with is not a surprise.
		if now - (mind.noticed[family] or -math.huge) > B.NoticeMs then
			mind.readyToReactAt = now + rng:int(B.ReactMinMs, B.ReactMaxMs)
		end
	end
	mind.noticed[family] = now
	if now < mind.readyToReactAt and (chosen.kind == "attack" or chosen.kind == "hold") and not view.holding then
		return { kind = "approach", targetId = chosen.targetId, x = chosen.x, z = chosen.z, hold = false }
	end
	mind.targetId = if goal ~= "" then chosen.targetId else nil
	return chosen
end

function BotBrain.noteAttack(mind: Mind, victim: string, now: number)
	mind.attackedAt = now
	table.insert(mind.attacked, 1, victim)
	while #mind.attacked > 2 do
		table.remove(mind.attacked)
	end
end

return BotBrain
