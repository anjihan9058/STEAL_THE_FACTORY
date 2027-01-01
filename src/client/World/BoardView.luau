--!strict
-- Four boards around the arena: current prize, published odds, rankings and the next event.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Theme = Ui.Theme
local BoardView = {}
BoardView.__index = BoardView

local TIERS = { "common", "uncommon", "rare", "epic", "legendary", "mythic", "secret" }

local function surface(part: BasePart, face: Enum.NormalId): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 110
	gui.Parent = part
	return Ui.panel(gui, UDim2.fromScale(1, 1), nil, Theme.Ink, 0, 0)
end

function BoardView.new(app: any, root: Instance)
	local boards = root:WaitForChild("Boards")
	local self = setmetatable({ app = app, faces = {} :: { [string]: { any } }, rows = {} :: any, stepAt = 0, rankAt = 0 }, BoardView)
	for _, name in { "Prize", "Odds", "Ranking", "Event" } do
		local part = boards:WaitForChild("Board" .. name) :: BasePart
		self.faces[name] = {}
		for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local back = surface(part, side)
			local lines = {}
			for index = 1, 6 do
				lines[index] = {
					left = Ui.text(back, "", UDim2.fromOffset(300, 30), UDim2.fromOffset(20, 56 + (index - 1) * 33), { px = 26 }),
					right = Ui.text(back, "", UDim2.fromOffset(170, 30), UDim2.fromOffset(330, 56 + (index - 1) * 33), { px = 26, align = "right", bold = true, color = Theme.Brass }),
				}
			end
			table.insert(self.faces[name], {
				title = Ui.text(back, "", UDim2.fromOffset(480, 40), UDim2.fromOffset(20, 10), { px = 34, bold = true, color = Theme.Mint }),
				lines = lines,
			})
		end
	end
	app.animator:onStep(function(now: number)
		self:step(now)
	end)
	return self
end

local function fill(self: any, name: string, title: string, rows: { { any } })
	for _, face in self.faces[name] do
		Ui.setText(face.title, title)
		for index, line in face.lines do
			local row = rows[index]
			Ui.setText(line.left, if row then row[1] else "", if row and row[3] then row[3] else Theme.Text)
			Ui.setText(line.right, if row then row[2] else "")
		end
	end
end

local function oddsRows(tableName: string): { { any } }
	local weights = Config.Odds[tableName] or Config.Odds.central
	local rows = {}
	for _, tier in TIERS do
		if weights[tier] then
			table.insert(rows, { Locale.t("Tier." .. tier), Format.percent(weights[tier] / Config.Odds.Denominator * 100), Cards.tierColor(tier) })
		end
	end
	return rows
end

function BoardView.step(self: any, now: number)
	if now < self.stepAt then
		return
	end
	self.stepAt = now + 0.5
	local state = self.app.state
	local round = state.round
	if not round then
		return
	end
	local prizeRows = {}
	for _, prize in round.prizes do
		table.insert(prizeRows, { Cards.title({ catalogId = prize.catalogId, stars = 1, mutation = prize.mutation }), Locale.t("Tier." .. prize.tier), Cards.tierColor(prize.tier) })
	end
	if #round.prizes > 0 then
		table.insert(prizeRows, { Locale.t("Board.Income"), Cards.rate(Cards.itemRate({ catalogId = round.prizes[1].catalogId, stars = 1, mutation = round.prizes[1].mutation })) })
	end
	table.insert(prizeRows, { Locale.t("Round." .. round.state), if state:remaining() > 0 then Format.seconds(state:remaining()) else "" })
	fill(self, "Prize", Locale.t("Board.Prize"), prizeRows)
	fill(self, "Odds", Locale.t("Board.Odds"), oddsRows(round.oddsTable))
	local events = state.events
	local eventRows = { { Locale.t("Event." .. (events.next or "coinRain")), Format.clock((events.nextIn or 0)) } }
	table.insert(eventRows, { Locale.t("Board.Arena"), Format.clock(events.arenaIn or 0) })
	table.insert(eventRows, { Locale.t("Board.People", { humans = state.humans, bots = state.bots }), "" })
	fill(self, "Event", Locale.t("Board.Event"), eventRows)
	self:ranking(now)
end

-- The ranking board refreshes every five minutes, like the server cache.
function BoardView.ranking(self: any, now: number)
	if now >= self.rankAt and self.app.state.ready then
		self.rankAt = now + 300
		self.app.net:manage("ranking", { key = "wins" }, function(ok: boolean, _code: string?, data: any)
			if ok and data then
				self.rows = data.rows
			end
		end)
	end
	local rows = {}
	for index = 1, 5 do
		local row = self.rows[index]
		if row then
			table.insert(rows, { index .. ". " .. self.app.names:get(row.userId), Format.group(row.score) })
		end
	end
	if #rows == 0 then
		rows = { { Locale.t("Rank.Empty"), "" } }
	end
	fill(self, "Ranking", Locale.t("Rank.wins"), rows)
end

return BoardView
