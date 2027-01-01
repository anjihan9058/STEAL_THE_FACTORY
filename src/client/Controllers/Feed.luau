--!strict
-- Turns server messages about me into notices, history and the small cards that are not part of a round.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Skus = require(Shared.Catalogs.Skus)
local Catalogs = require(Shared.Catalogs)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Result = require(script.Parent.Parent.Hud.Result)

local Feed = {}

local KEEP = 40

function Feed.start(app: any)
	local state = app.state
	app.history = {} :: { { reason: string, text: string } }

	local function remember(reason: string, text: string)
		table.insert(app.history, { reason = if Locale.has("Reason." .. reason) then reason else "other", text = text })
		if #app.history > KEEP then
			table.remove(app.history, 1)
		end
	end

	-- Round rewards have their own card. Everything else is a short line.
	state:on("present:rewarded", function(a: any)
		for _, row in a.rewards do
			remember("round", Result.textOf(row))
			if row.kind == "product" and row.where == "inbox" then
				app.toast.show(Locale.t("Storage.Full"), "good")
			end
		end
	end)
	-- Most saves finish at once. Only a slow one is worth a message.
	local waiting = 0
	state:on("present:rewarded", function()
		waiting += 1
	end)
	state:on("present:rewardPending", function()
		waiting += 1
		local token = waiting
		task.delay(1.5, function()
			if waiting == token then
				app.toast.show(Locale.t("Save.Pending"), "plain")
			end
		end)
	end)
	state:on("present:gained", function(a: any)
		for _, row in a.rewards do
			local text = Result.textOf(row)
			remember(row.reason or "other", text)
			if row.reason ~= "arena" then -- the arena result says it together with the place
				app.toast.show(Locale.t("Feed.Gained", { what = text }), "good")
			end
			app.sound:play("coin")
		end
	end)
	state:on("present:mined", function(a: any)
		local text = "+" .. a.coins .. "C" .. (if a.dust > 0 then " +" .. a.dust .. "D" else "")
		remember("mine", text)
		app.toast.show(text, "good")
		app.sound:play("coin")
	end)
	state:on("present:practiceDone", function(a: any)
		if a.granted then
			remember("practice", Locale.pick((Catalogs.producer("F02") :: any).nameKo, (Catalogs.producer("F02") :: any).nameEn))
			app.toast.show(Locale.t(if a.slot then "Feed.PracticePlaced" else "Feed.PracticeStored"), "good")
			app.sound:play("arrive")
		else
			app.toast.show(Locale.t("Feed.PracticeAgain"), "plain")
		end
	end)
	state:on("present:seasonReward", function(a: any)
		local cosmetic = Catalogs.Cosmetics.get(a.id)
		if cosmetic then
			app.toast.show(Locale.t("Feed.Season", { name = Locale.pick(cosmetic.nameKo, cosmetic.nameEn) }), "good")
		end
	end)
	state:on("present:purchase", function(a: any)
		local sku = Skus.get(a.sku)
		local name = if sku then Locale.pick(sku.nameKo, sku.nameEn) else a.sku
		app.toast.show(Locale.t("Purchase." .. a.state, { name = name }), if a.state == "checking" then "plain" else "good")
		state:fire("shop")
		if a.state ~= "checking" and app.screens:top() == "shop" then
			app.screens:rebuild()
		end
	end)
	state:on("present:saveStatus", function(a: any)
		if a.status == "paused" then
			app.toast.show(Locale.t("Save.Paused"), "warn")
		elseif a.status == "ready" then
			app.toast.show(Locale.t("Save.Back"), "good")
		end
	end)
	state:on("present:refused", function(a: any)
		-- Only refusals that tell the player something; "too soon" and the like are felt, not read.
		if a.message == "Trade" or (a.code ~= "cooldown" and a.code ~= "stale" and a.code ~= "old_round" and a.code ~= "capturing" and a.code ~= "no_raid") then
			app.toast.code(a.code)
		end
	end)
	state:on("present:calmHint", function(a: any)
		app.toast.show(Locale.t("Hint.Calm"), "plain")
		app.tutorial:lead(Vector3.new(a.x, 0, a.z), 20)
	end)
	state:on("present:recallDone", function(a: any)
		if a.seat == state.seat then
			app.sound:play("arrive", 0.6)
		end
	end)

	-- Trade: the newest state is kept here, the screen draws it.
	state:on("present:trade", function(a: any)
		if a.state == "closed" then
			state.trade = nil
			app.toast.show(Locale.t("TradeEnd." .. (if Locale.has("TradeEnd." .. a.code) then a.code else "other"), { code = a.code }), if a.code == "done" then "good" else "warn")
		else
			local before = state.trade
			a.at = os.clock()
			state.trade = a
			if not before and not a.asker then
				app.sound:play("warning", 0.7)
				app.asks.trade(a)
			elseif a.state == "open" and before and before.state == "asked" then
				app.asks.close()
				app.screens:open("trade")
			end
		end
		state:fire("trade")
	end)

	-- Arena
	state:on("present:arenaReady", function(a: any)
		state.arena = a
		app.arenaJoined = false
		state:fire("arena")
	end)
	state:on("present:arenaResult", function(a: any)
		app.toast.show(Locale.t("Arena.Place." .. a.place, { dust = a.dust }), "good")
	end)
	state:on("present:arenaLog", function(a: any)
		app.arenaLog = a
		if app.screens:top() == "arena" then
			state:fire("arena")
		end
	end)

	-- While I was away
	state:on("present:offline", function(a: any)
		remember("offline", "+" .. Format.short(a.coins, Locale.Language) .. "C")
		app.asks.offline(a)
	end)
end

return Feed
