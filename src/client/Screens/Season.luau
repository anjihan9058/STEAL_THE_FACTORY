--!strict
-- Free season track, goals and three monthly rankings of people only.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local S = Config.Season
local BOARDS = { "wins", "unique", "arena" }

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local tab: string = args.tab or "track"
	local board: string = args.board or "wins"
	local redraw: () -> ()
	local used, mark = Parts.tabs(body, window, { { "track", Locale.t("Season.Track") }, { "goals", Locale.t("Season.Goals") }, { "ranking", Locale.t("Season.Ranking") } }, tab, function(id: string)
		tab = id
		app.screens:remember({ tab = tab, board = board })
		redraw()
	end)
	local area = Ui.box(body, UDim2.new(1, 0, 1, -used), UDim2.fromOffset(0, used))
	local headText: TextLabel? = nil

	local function steps(): { any }
		local found = {}
		for _, cosmetic in Catalogs.Cosmetics.List do
			if cosmetic.via == "season" and cosmetic.step then
				found[cosmetic.step] = cosmetic
			end
		end
		return found
	end

	local function left(): string
		local limits = state.parts.limits
		local seconds = if limits and limits.seasonEnds then math.max(0, limits.seasonEnds - state:utcNow()) else 0
		return Locale.t("Season.Left", { d = math.floor(seconds / 86_400), h = math.floor(seconds % 86_400 / 3_600) })
	end

	local function drawTrack(season: any)
		local top = Ui.panel(area, UDim2.new(1, -4, 0, 58), nil, Theme.InkSoft, 0, 12)
		Ui.text(top, Locale.t("Season.Stars", { n = season.stars }), UDim2.new(0.5, -12, 0, 24), UDim2.fromOffset(12, 6), { px = 18, bold = true, color = Theme.Brass })
		headText = Ui.text(top, left(), UDim2.new(0.5, -12, 0, 24), UDim2.new(0.5, 0, 0, 6), { px = 14, align = "right", color = Theme.Muted })
		local _, set = Ui.meter(top, UDim2.new(1, -24, 0, 12), UDim2.fromOffset(12, 36), Theme.Brass, Theme.Slate)
		set(if season.claimed >= S.Steps then 1 else season.stars % S.StarsPerStep / S.StarsPerStep)
		local list = Ui.scroll(area, UDim2.new(1, 0, 1, -94), UDim2.fromOffset(0, 64))
		local columns = if window.portrait then 2 else 4
		local found = steps()
		for step = 1, S.Steps do
			local cosmetic = found[step]
			local column, row = (step - 1) % columns, math.floor((step - 1) / columns)
			local have = season.claimed >= step
			local cell = Ui.make("TextButton", { BackgroundColor3 = if have then Theme.Slate else Theme.InkSoft, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.new(1 / columns, -8, 0, 76), Position = UDim2.new(column / columns, 2, 0, row * 82) }, list)
			Ui.corner(cell, 10)
			local chip = Ui.panel(cell, UDim2.fromOffset(40, 40), UDim2.fromOffset(8, 8), Theme.list(cosmetic.a), 0, 10)
			Ui.panel(chip, UDim2.fromOffset(18, 18), UDim2.fromOffset(18, 18), Theme.list(cosmetic.b), 0, 9)
			if have then
				Ui.Glyph.draw("check", Theme.Mint, { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -24, 0, 6), Parent = cell })
			end
			Ui.text(cell, Locale.pick(cosmetic.nameKo, cosmetic.nameEn), UDim2.new(1, -60, 0, 40), UDim2.fromOffset(54, 6), { px = 14, bold = true })
			Ui.text(cell, step .. " · " .. step * S.StarsPerStep .. "★", UDim2.new(1, -16, 0, 18), UDim2.new(0, 8, 1, -23), { px = 13, color = if have then Theme.Mint else Theme.Muted })
			cell.Activated:Connect(function()
				app.screens:open("look", { slot = cosmetic.slot, id = cosmetic.id })
			end)
		end
		Ui.text(area, Locale.t("Season.Free"), UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 1, -26), { px = 13, color = Theme.Muted, body = true })
	end

	local function goal(parent: Instance, order: number, scope: string, id: string, value: number, target: number, stars: number)
		local row = Ui.panel(parent, UDim2.new(1, -10, 0, 54), nil, Theme.InkSoft, 0, 10)
		row.LayoutOrder = order
		local done = value >= target
		Ui.text(row, Locale.t("Goal." .. scope .. "." .. id, { n = target }), UDim2.new(1, -160, 0, 24), UDim2.fromOffset(12, 5), { px = 15, bold = true })
		Ui.text(row, math.min(value, target) .. "/" .. target, UDim2.fromOffset(60, 24), UDim2.new(1, -76, 0, 5), { px = 15, align = "right", anchor = Vector2.new(1, 0), color = if done then Theme.Mint else Theme.Text, bold = true })
		Ui.text(row, "+" .. stars .. "★", UDim2.fromOffset(60, 24), UDim2.new(1, -10, 0, 5), { px = 15, align = "right", anchor = Vector2.new(1, 0), color = if done then Theme.Mint else Theme.Brass, bold = true })
		local _, set = Ui.meter(row, UDim2.new(1, -24, 0, 10), UDim2.fromOffset(12, 36), if done then Theme.Mint else Theme.Brass, Theme.Slate)
		set(value / target)
	end

	local function drawGoals(season: any)
		local list = Ui.scroll(area, UDim2.fromScale(1, 1))
		Ui.column(list, 6)
		Cards.heading(list, 1, Locale.t("Season.Daily"))
		for index, id in { "rounds", "place", "mine" } do
			goal(list, 1 + index, "daily", id, season.daily[id] or 0, (S.Daily :: any)[id], S.DailyStars)
		end
		Cards.heading(list, 10, Locale.t("Season.Weekly"))
		for index, id in { "kinds", "raid", "arena" } do
			goal(list, 10 + index, "weekly", id, season.weekly[id] or 0, (S.Weekly :: any)[id], S.WeeklyStars)
		end
		Parts.note(list, 20, Locale.t("Season.Reset"), nil, 40)
	end

	local function drawRanking()
		local portraitRow = Ui.box(area, UDim2.new(1, 0, 0, 52))
		for index, id in BOARDS do
			Ui.button(portraitRow, Locale.t("Rank." .. id), UDim2.new(1 / 3, -5, 0, 48), UDim2.new((index - 1) / 3, 2, 0, 0), {
				px = 14,
				style = if id == board then "good" else "plain",
				onTap = function()
					board = id
					app.screens:remember({ tab = tab, board = board })
					redraw()
				end,
			})
		end
		local list = Ui.scroll(area, UDim2.new(1, 0, 1, -82), UDim2.fromOffset(0, 54))
		Ui.column(list, 3)
		Ui.text(area, Locale.t("Season.RankingInfo"), UDim2.new(1, -16, 0, 24), UDim2.new(0, 8, 1, -26), { px = 13, color = Theme.Muted, body = true })
		local rows = app.rankings:get(board)
		if not rows then
			Parts.note(list, 1, Locale.t("Shop.Checking"), nil, 40)
			return
		elseif #rows == 0 then
			Parts.note(list, 1, Locale.t("Rank.Empty"), nil, 40)
			return
		end
		for index, entry in rows do
			local mine = entry.userId == state.userId
			local row = Ui.panel(list, UDim2.new(1, -10, 0, 34), nil, if mine then Theme.Slate else Theme.InkSoft, 0, 8)
			row.LayoutOrder = index
			Ui.text(row, tostring(index), UDim2.fromOffset(38, 24), UDim2.fromOffset(6, 5), { px = 16, align = "center", bold = true, color = if index <= 3 then Theme.Brass else Theme.Muted })
			Ui.text(row, app.names:get(entry.userId), UDim2.new(1, -150, 1, -8), UDim2.fromOffset(50, 4), { px = 15 })
			Ui.text(row, Format.group(entry.score), UDim2.fromOffset(90, 24), UDim2.new(1, -10, 0, 5), { px = 16, align = "right", bold = true, anchor = Vector2.new(1, 0), color = Theme.Brass })
		end
	end

	function redraw()
		mark(tab)
		Ui.clear(area)
		headText = nil
		local season = state.parts.season or { stars = 0, claimed = 0, daily = {}, weekly = {} }
		if tab == "track" then
			drawTrack(season)
		elseif tab == "goals" then
			drawGoals(season)
		else
			drawRanking()
		end
	end
	return {
		refresh = redraw,
		tick = function()
			if headText and headText.Parent then
				Ui.setText(headText, left())
			end
		end,
	}
end
