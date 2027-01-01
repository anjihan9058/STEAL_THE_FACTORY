--!strict
-- Automatic battles: a five-card team under a shared budget, joining, results and a local replay of the log.

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ArenaSim = require(Shared.ArenaSim)
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

local Theme = Ui.Theme
local A = Config.Arena
local FAMILIES = { "A", "M", "R", "D", "O", "W" }
local FAMILY_GLYPH = { A = "paw", M = "gear", R = "robot", D = "claw", O = "leaf", W = "tail" } :: { [string]: string }
local FAMILY_COLOR = { A = Theme.Mint, M = Theme.Muted, R = Theme.Orange, D = Theme.Danger, O = Theme.Violet, W = Theme.Cyan } :: { [string]: Color3 }

-- Replay ---------------------------------------------------------------------------------------------------

type Toy = { body: Part, hat: Part, height: number }

local SHAPES: { [string]: { size: Vector3, shape: Enum.PartType } } = {
	A = { size = Vector3.new(0.5, 0.5, 0.5), shape = Enum.PartType.Ball },
	M = { size = Vector3.new(1.1, 1.2, 1.1), shape = Enum.PartType.Block },
	R = { size = Vector3.new(0.7, 0.7, 0.7), shape = Enum.PartType.Block },
	D = { size = Vector3.new(1.3, 1.5, 1.3), shape = Enum.PartType.Ball },
	O = { size = Vector3.new(0.8, 1.6, 0.8), shape = Enum.PartType.Block },
	W = { size = Vector3.new(1.9, 1.3, 1.9), shape = Enum.PartType.Ball },
}

local function toy(family: string, side: number, parent: Instance): Toy
	local look = SHAPES[family]
	local body = Instance.new("Part")
	body.Anchored, body.CanCollide, body.CastShadow = true, false, false
	body.Shape = look.shape
	body.Size = look.size
	body.Color = FAMILY_COLOR[family]
	body.Material = Enum.Material.SmoothPlastic
	body.Parent = parent
	-- The hat shows the side; the two sides also have different hat shapes.
	local hat = Instance.new("Part")
	hat.Anchored, hat.CanCollide, hat.CastShadow = true, false, false
	hat.Shape = if side == 1 then Enum.PartType.Block else Enum.PartType.Ball
	hat.Size = Vector3.new(1, 1, 1) * math.max(0.24, look.size.X * 0.42)
	hat.Color = if side == 1 then Theme.Orange else Theme.White
	hat.Material = Enum.Material.SmoothPlastic
	hat.Parent = parent
	return { body = body, hat = hat, height = look.size.Y }
end

-- Training robots fill the empty places and have no seat.
local function fighter(app: any, name: string, seat: number): string
	return if seat == 0 then app.botName(name) .. " · BOT" else name
end

-- Plays one finished battle. Nothing here touches the result; it only reads the log.
local function replay(app: any, parent: Frame, log: any, onEnd: () -> ()): () -> ()
	local view = Ui.make("ViewportFrame", { BackgroundColor3 = Theme.Slate, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -52), Ambient = Color3.fromRGB(180, 190, 200), LightDirection = Vector3.new(-0.5, -1, 0.4) }, parent)
	view.Name = "Battle"
	Ui.corner(view, 12)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	camera.CFrame = CFrame.lookAt(Vector3.new(A.Width / 2, 21, 27), Vector3.new(A.Width / 2, 0, A.Height / 2 + 0.4))
	camera.Parent = view
	view.CurrentCamera = camera
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(90, 0.4, 70)
	floor.Color = Theme.PaperDim
	floor.Material = Enum.Material.SmoothPlastic
	floor.CFrame = CFrame.new(A.Width / 2, -0.2, A.Height / 2)
	floor.Parent = view
	local ring = floor:Clone()
	ring.Size = Vector3.new(A.Width + 1.5, 0.42, A.Height + 1.5)
	ring.Color = Theme.Paper
	ring.Parent = view
	local toys: { Toy } = {}
	for _, unit in log.units do
		table.insert(toys, toy(unit.family, unit.side, view))
	end
	local bars = { 0, 0 }
	local setters = {}
	for side = 1, 2 do
		local name = if side == 1 then fighter(app, log.left, log.leftSeat) else fighter(app, log.right, log.rightSeat)
		Ui.text(parent, name, UDim2.new(0.5, -8, 0, 18), UDim2.new((side - 1) * 0.5, 4, 1, -48), { px = 14, bold = true, align = if side == 1 then "left" else "right", color = if side == 1 then Theme.Orange else Theme.White })
		local _, set = Ui.meter(parent, UDim2.new(0.5, -8, 0, 16), UDim2.new((side - 1) * 0.5, 4, 1, -26), if side == 1 then Theme.Orange else Theme.PaperDim, Theme.Slate)
		setters[side] = set
	end
	local frames: { buffer } = log.frames
	local flashes: { [number]: number } = {}
	local nextEvent = 1
	local at = 0
	local finished = false
	-- The camera stays close to whoever is still standing.
	local eyeX, eyeZ, eyeFar = A.Width / 2, A.Height / 2, 26
	local link: any
	link = RunService.RenderStepped:Connect(function(dt: number)
		if not view.Parent then
			link:Disconnect()
			return
		end
		at += dt * 1_000 * 1.5
		while nextEvent <= #log.events and log.events[nextEvent][1] <= at do
			flashes[log.events[nextEvent][3]] = at + 160
			nextEvent += 1
		end
		local position = at / log.frameMs + 1
		local index = math.min(#frames, math.floor(position))
		local after = math.min(#frames, index + 1)
		local blend = math.clamp(position - index, 0, 1)
		bars[1], bars[2] = 0, 0
		local full = { 0, 0 }
		local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
		for order, item in toys do
			local offset = (order - 1) * 4
			local a, b = frames[index], frames[after]
			local x = buffer.readu8(a, offset) * (1 - blend) + buffer.readu8(b, offset) * blend
			local y = buffer.readu8(a, offset + 1) * (1 - blend) + buffer.readu8(b, offset + 1) * blend
			local hp = buffer.readu8(a, offset + 2)
			local alive = buffer.readu8(a, offset + 3) == 1
			local unit = log.units[order]
			local weight = A.Families[unit.family].hp
			bars[unit.side] += hp * weight
			full[unit.side] += 100 * weight
			local hop = if alive and index < #frames then math.abs(math.sin(at / 110 + order)) * 0.16 else 0
			local hit = (flashes[order] or 0) > at
			local height = item.height / 2 + hop
			if alive then
				minX = math.min(minX, x / 10)
				maxX = math.max(maxX, x / 10)
				minZ = math.min(minZ, y / 20)
				maxZ = math.max(maxZ, y / 20)
			end
			local lie = if alive then CFrame.identity else CFrame.Angles(0, 0, math.rad(80))
			local spot = CFrame.new(x / 10, if alive then height else 0.2, y / 20) * lie
			item.body.CFrame = spot
			item.hat.CFrame = spot * CFrame.new(0, item.height / 2 + item.hat.Size.Y * 0.3, 0)
			item.body.Color = if hit then Theme.White else FAMILY_COLOR[unit.family]
			item.body.Transparency = if alive then 0 else 0.7
			item.hat.Transparency = if alive then 0 else 0.8
		end
		if maxX >= minX then
			local follow = math.min(1, dt * 3)
			eyeX += ((minX + maxX) / 2 - eyeX) * follow
			eyeZ += ((minZ + maxZ) / 2 - eyeZ) * follow
			eyeFar += (math.clamp(math.max((maxX - minX) * 1.35, (maxZ - minZ) * 2.2) + 9, 13, 42) - eyeFar) * follow
			camera.CFrame = CFrame.lookAt(Vector3.new(eyeX, eyeFar * 0.6, eyeZ + eyeFar * 0.8), Vector3.new(eyeX, 0.5, eyeZ))
		end
		for side = 1, 2 do
			setters[side](if full[side] > 0 then bars[side] / full[side] else 0)
		end
		if index >= #frames and not finished then
			finished = true
			onEnd()
		end
	end)
	return function()
		link:Disconnect()
	end
end

-- Screen ------------------------------------------------------------------------------------------------------

return function(app: any, body: Frame, window: any)
	local state = app.state
	local args = window.args
	local tab: string = args.tab or "team"
	local team: { string } = {}
	local started = false
	local entries: { string } = {}
	local owned: { [string]: number } = {}
	local stop: (() -> ())? = nil
	local redraw: () -> ()
	local used, mark = Parts.tabs(body, window, { { "team", Locale.t("Arena.Team") }, { "results", Locale.t("Arena.Results") } }, tab, function(id: string)
		tab = id
		app.screens:remember({ tab = tab })
		redraw()
	end)
	local area = Ui.box(body, UDim2.new(1, 0, 1, -used), UDim2.fromOffset(0, used))
	local grid: any = nil
	local status: TextLabel? = nil

	local function halt()
		if stop then
			stop()
			stop = nil
		end
		if grid then
			grid:close()
			grid = nil
		end
	end

	local function familyOf(card: string): string
		return ArenaSim.familyOf(card) or "A"
	end

	local function cardName(card: string): string
		return if #card == 1 then Locale.t("Arena.Training", { name = Locale.t("Family." .. card) }) else Cards.name(card)
	end

	local function save()
		if #team > 0 then
			app.net:manage("arenaLoadout", { uidList = team }, function(ok: boolean, code: string?)
				if not ok then
					app.toast.code(code)
				end
			end)
		end
	end

	local function add(card: string)
		local copy = table.clone(team)
		table.insert(copy, card)
		local ok, code = ArenaSim.validate(copy, owned)
		if ok then
			team = copy
			save()
		else
			app.toast.code(code)
		end
		redraw()
	end

	local function drawTeam()
		owned = {}
		for _, item in state.items do
			owned[item.catalogId] = (owned[item.catalogId] or 0) + 1
		end
		for _, bundle in state.parts.inbox or {} do
			owned[bundle.catalogId] = (owned[bundle.catalogId] or 0) + bundle.count
		end
		if not started then
			started = true
			local saved = state.parts.arena
			team = table.clone(if saved and #saved > 0 then saved else A.Training)
		end
		local cost = ArenaSim.cost(team)
		-- On low screens the team stands beside the cards instead of above them.
		local side = not window.portrait and window.height - used < 340
		local top = if side
			then Ui.panel(area, UDim2.new(0.42, -4, 1, -108), UDim2.fromScale(0.58, 0), Theme.InkSoft, 0, 12)
			else Ui.panel(area, UDim2.new(1, -4, 0, 134), nil, Theme.InkSoft, 0, 12)
		Ui.text(top, Locale.t("Arena.Cost", { n = cost, max = A.Budget }), UDim2.new(0.5, -12, 0, 22), UDim2.fromOffset(12, 5), { px = 16, bold = true, color = if cost <= A.Budget then Theme.Mint else Theme.Danger })
		status = Ui.text(top, "", UDim2.new(0.5, -12, 0, 22), UDim2.new(0.5, 0, 0, 5), { px = 14, align = "right", color = Theme.Brass })
		for index = 1, A.Slots do
			local card = team[index]
			local width = 1 / A.Slots
			local cell = Ui.make("TextButton", { BackgroundColor3 = Theme.Ink, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.new(width, if side then -4 else -8, if side then 1 else 0, if side then -36 else 98), Position = UDim2.new((index - 1) * width, if side then 2 else 4, 0, 31) }, top)
			Ui.corner(cell, 10)
			if card then
				local family = familyOf(card)
				Ui.stroke(cell, FAMILY_COLOR[family], 2)
				if #card == 1 then
					Ui.Glyph.draw(FAMILY_GLYPH[family], FAMILY_COLOR[family], { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0.5, -18, 0, 12), Parent = cell })
				else
					Ui.picture(cell, "producer", card, nil, UDim2.new(1, -8, 0, 54), UDim2.fromOffset(4, 2))
				end
				if not side then
					Ui.text(cell, cardName(card), UDim2.new(1, -6, 0, 24), UDim2.fromOffset(3, 56), { px = 12, align = "center" })
				end
				Ui.text(cell, if side then tostring(A.Families[family].cost) else Locale.t("Family." .. family) .. " " .. A.Families[family].cost, UDim2.new(1, -2, 0, 15), UDim2.new(0, 1, 1, -18), { px = 12, align = "center", bold = true, color = FAMILY_COLOR[family] })
				cell.Activated:Connect(function()
					table.remove(team, index)
					save()
					redraw()
				end)
			else
				Ui.Glyph.draw("plus", Theme.Slate, { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0.5, -14, 0.5, -14), Parent = cell })
			end
		end
		local joined = app.arenaJoined == true
		local join
		join = Ui.button(area, Locale.t(if joined then "Arena.Leave" else "Arena.Join"), if side then UDim2.new(0.42, -4, 0, 50) else UDim2.new(0.5, -4, 0, 54), if side then UDim2.new(0.58, 0, 1, -102) else UDim2.new(0, 0, 1, -56), {
			style = if joined then "plain" else "primary",
			glyph = "swords",
			onTap = function()
				Parts.ask(app, join, if joined then "arenaLeave" else "arenaJoin", nil, function()
					app.arenaJoined = not joined
					app.toast.show(Locale.t(if joined then "Arena.Left" else "Arena.Joined"), "good")
					redraw()
				end)
			end,
		})
		Ui.enable(join, state.switches.arena ~= false and (joined or #team > 0))
		Ui.button(area, Locale.t("Arena.UseTraining"), if side then UDim2.new(0.42, -4, 0, 48) else UDim2.new(0.5, -4, 0, 54), if side then UDim2.new(0.58, 0, 1, -50) else UDim2.new(0.5, 4, 1, -56), {
			glyph = "people",
			onTap = function()
				team = table.clone(A.Training)
				save()
				redraw()
			end,
		})
		entries = { "A", "M", "R" }
		local seen: { [string]: boolean } = {}
		for _, item in state:list("id") do
			if not seen[item.catalogId] then
				seen[item.catalogId] = true
				table.insert(entries, item.catalogId)
			end
		end
		for _, bundle in state.parts.inbox or {} do
			if not seen[bundle.catalogId] then
				seen[bundle.catalogId] = true
				table.insert(entries, bundle.catalogId)
			end
		end
		local cards = Ui.grid(area, if side then UDim2.new(0.58, -6, 1, 0) else UDim2.new(1, 0, 1, -200), UDim2.fromOffset(0, if side then 0 else 140), Vector2.new(96, 104), 6, function()
			local root = Ui.make("TextButton", { Name = "Card", BackgroundColor3 = Theme.InkSoft, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(96, 104) })
			Ui.corner(root, 10)
			local card: any = { root = root, edge = Ui.stroke(root, Theme.Slate, 2) }
			card.view = Ui.picture(root, "producer", "F01", nil, UDim2.new(1, -8, 0, 52), UDim2.fromOffset(4, 2))
			card.icon = Ui.Glyph.draw("people", Theme.Mint, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0.5, -17, 0, 12), Parent = root })
			card.name = Ui.text(root, "", UDim2.new(1, -8, 0, 28), UDim2.fromOffset(4, 55), { px = 12, align = "center" })
			card.note = Ui.text(root, "", UDim2.new(1, -8, 0, 16), UDim2.new(0, 4, 1, -19), { px = 12, align = "center", bold = true })
			root.Activated:Connect(function()
				add(card.key)
			end)
			return card
		end, function(card: any, index: number)
			local id = entries[index]
			card.key = id
			local family = familyOf(id)
			local training = #id == 1
			Ui.show(card.view, not training)
			Ui.show(card.icon, training)
			if training then
				Ui.Glyph.set(card.icon, FAMILY_GLYPH[family], FAMILY_COLOR[family])
			else
				Ui.setPicture(card.view, "producer", id, nil)
			end
			local count = 0
			for _, other in team do
				if other == id then
					count += 1
				end
			end
			local limit = if training then A.MaxCopies else math.min(A.MaxCopies, owned[id] or 0)
			Ui.setText(card.name, cardName(id))
			Ui.setText(card.note, Locale.t("Family." .. family) .. " " .. A.Families[family].cost .. " · " .. count .. "/" .. limit, FAMILY_COLOR[family])
			card.edge.Color = if count > 0 then FAMILY_COLOR[family] else Theme.Slate
		end)
		grid = cards
		cards:set(#entries)
	end

	local function drawResults()
		local left, right = Parts.split(area :: any, { portrait = window.portrait, height = window.height - used }, 0, 0.42)
		local list = Ui.scroll(left, UDim2.fromScale(1, 1))
		Ui.column(list, 4)
		local summary = state.arena
		if not summary then
			Parts.note(list, 1, Locale.t("Arena.NoResult"), nil, 50)
		else
			Cards.heading(list, 1, Locale.t("Arena.Champion", { name = fighter(app, summary.champion, summary.championSeat) }))
			for index, match in summary.matches do
				local row = Ui.button(list, "", UDim2.new(1, -10, 0, 52), nil, {
					order = 1 + index,
					onTap = function()
						app.net:manage("arenaWatch", { amount = match.index }, function(ok: boolean, code: string?)
							if not ok then
								app.toast.code(code)
							end
						end)
					end,
				})
				local face = row:FindFirstChild("Face") :: Frame
				Ui.text(face, Locale.t("Arena.Round" .. match.round), UDim2.fromOffset(36, 30), UDim2.fromOffset(6, 9), { px = 12, color = Theme.Muted })
				Ui.text(face, fighter(app, match.left, match.leftSeat), UDim2.new(0.5, -46, 1, -12), UDim2.fromOffset(44, 6), { px = 14, bold = true, align = "center", color = if match.winner == 1 then Theme.Brass else Theme.Muted })
				Ui.text(face, "vs", UDim2.fromOffset(20, 20), UDim2.new(0.5, 4, 0, 14), { px = 12, align = "center", color = Theme.Muted })
				Ui.text(face, fighter(app, match.right, match.rightSeat), UDim2.new(0.5, -50, 1, -12), UDim2.new(0.5, 26, 0, 6), { px = 14, bold = true, align = "center", color = if match.winner == 2 then Theme.Brass else Theme.Muted })
				Ui.Glyph.draw("play", Theme.Mint, { Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -24, 0.5, -8), Parent = face })
			end
		end
		local stageBox = Ui.box(right, UDim2.new(1, -16, 1, -16), UDim2.fromOffset(8, 8))
		stageBox.Name = "Replay"
		local log = app.arenaLog
		if log then
			stop = replay(app, stageBox, log, function()
				app.toast.show(Locale.t("Arena.Won", { name = if log.winner == 1 then fighter(app, log.left, log.leftSeat) else fighter(app, log.right, log.rightSeat) }), "good")
			end)
		else
			local rows = Ui.scroll(stageBox, UDim2.fromScale(1, 1))
			Ui.column(rows, 3)
			Parts.note(rows, 1, Locale.t("Arena.Help"), Theme.Text, 66)
			for index, family in FAMILIES do
				local stats = A.Families[family]
				Cards.fact(rows, 1 + index, Locale.t("Family." .. family) .. " · " .. stats.cost, Locale.t("Arena.Stats", { hp = stats.hp, attack = stats.attack, count = stats.count }), FAMILY_COLOR[family])
				Parts.note(rows, 1 + index, Locale.t("FamilyInfo." .. family), nil, if window.portrait then 34 else 20)
			end
			local limits = state.parts.limits or {}
			Parts.note(rows, 20, Locale.t("Arena.Rewards", { used = limits.arenaRewards or 0, max = A.RewardsPerDay }), Theme.Brass, 40)
		end
	end

	local function clock()
		if status and status.Parent then
			local events = state.events or {}
			Ui.setText(status, Locale.t(if app.arenaJoined then "Arena.StartsIn" else "Arena.NextIn", { time = app.clock(events.arenaIn or 0) }))
		end
	end

	local lastKey = ""
	function redraw()
		local key = table.concat({ tab, state.inventoryRev, table.concat(team, ","), tostring(app.arenaJoined), tostring(state.arena and state.arena.id), tostring(app.arenaLog), tostring(state.switches.arena), Locale.Language }, "|")
		if key == lastKey then
			return
		end
		lastKey = key
		mark(tab)
		halt()
		status = nil
		Ui.clear(area)
		if tab == "team" then
			drawTeam()
			-- The team was filled while drawing.
			lastKey = table.concat({ tab, state.inventoryRev, table.concat(team, ","), tostring(app.arenaJoined), tostring(state.arena and state.arena.id), tostring(app.arenaLog), tostring(state.switches.arena), Locale.Language }, "|")
		else
			drawResults()
		end
		clock()
	end
	if not state.arena then
		app.net:manage("arenaWatch", nil, function(ok: boolean, _code: string?, data: any)
			if ok and data then
				state.arena = data
				state:fire("arena")
			end
		end)
	end
	return {
		refresh = redraw,
		tick = clock,
		close = function()
			halt()
			app.arenaLog = nil
		end,
	}
end
