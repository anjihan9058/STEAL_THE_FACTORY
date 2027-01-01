--!strict
-- Tap a producer anywhere to read one sentence: what it makes and where it comes from.

local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)
local Config = require(Shared.Config)
local Locale = require(Shared.Locale)
local WorldLayout = require(Shared.WorldLayout)
local Cards = require(script.Parent.Parent.Ui.Cards)

local Inspect = {}

local REACH = 90
local PICK_PIXELS = 46
local TAP_SECONDS = 0.35

-- One short sentence for the whole origin of a producer.
function Inspect.sentence(catalogId: string): string
	local producer = Catalogs.mustProducer(catalogId)
	local from
	if producer.tier == "special" then
		from = Locale.t("Inspect.Recipe")
	elseif (Config.Odds.central[producer.tier] or 0) > 0 then
		from = Locale.t("Inspect.Centre")
	elseif Balance.directPrice(catalogId) then
		from = Locale.t("Inspect.Desk")
	else
		from = Locale.t("Inspect.Node")
	end
	return Locale.t("Inspect.Line", { name = Cards.name(catalogId), product = Cards.product(catalogId), from = from })
end

local function candidates(app: any): { { id: string, at: Vector3 } }
	local found = {}
	local round = app.state.round
	if round then
		for _, prize in round.prizes do
			table.insert(found, { id = prize.catalogId, at = Vector3.new(0, 9, 0) })
		end
	end
	for seat, plot in app.state.plots do
		for slot, item in plot.slots or {} do
			local x, z = WorldLayout.slotPosition(seat, tonumber(slot) or 1)
			table.insert(found, { id = item.c, at = Vector3.new(x, 3, z) })
		end
	end
	return found
end

-- Finds the closest producer to a point on the screen.
function Inspect.pick(app: any, point: Vector2): string?
	local camera = Workspace.CurrentCamera
	local best, bestScore = nil :: string?, math.huge
	for _, entry in candidates(app) do
		local distance = (entry.at - camera.CFrame.Position).Magnitude
		if distance <= REACH then
			local screen, visible = camera:WorldToViewportPoint(entry.at)
			if visible then
				local off = (Vector2.new(screen.X, screen.Y) - point).Magnitude
				-- Nearer bodies look bigger, so they get a bigger target.
				local allowed = PICK_PIXELS * math.clamp(40 / math.max(distance, 8), 0.7, 2.6)
				if off <= allowed and off < bestScore then
					best, bestScore = entry.id, off
				end
			end
		end
	end
	return best
end

function Inspect.start(app: any)
	local downAt: { [InputObject]: { at: number, where: Vector3 } } = {}
	local function busy(): boolean
		-- Inside the fighting ring a tap is a fight, not a question.
		local feet: Vector3? = app.body:position()
		return app.screens:isOpen() or (feet ~= nil and WorldLayout.radius(feet.X, feet.Z) < Config.World.ArenaRadius)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if not handled and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			downAt[input] = { at = os.clock(), where = input.Position }
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local began = downAt[input]
		downAt[input] = nil
		if not began or os.clock() - began.at > TAP_SECONDS or (input.Position - began.where).Magnitude > 12 or busy() then
			return
		end
		local inset = game:GetService("GuiService"):GetGuiInset()
		local id = Inspect.pick(app, Vector2.new(input.Position.X + inset.X, input.Position.Y + inset.Y))
		if id then
			app.toast.show(Inspect.sentence(id), "plain")
		end
	end)
end

return Inspect
