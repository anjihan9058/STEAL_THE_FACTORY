--!strict
-- Everything the client knows, mirrored from the server. Nothing here is ever sent back as a fact.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)
local Signal = require(Shared.Signal)
local Types = require(Shared.Types)

local State = {}
State.__index = State

export type State = typeof(setmetatable({} :: any, State))

function State.new(userId: number): State
	return setmetatable({
		userId = userId,
		seat = 0,
		ready = false, -- a full private snapshot has arrived
		round = nil :: any,
		actors = {} :: { [string]: any },
		nodes = {} :: { any },
		events = {} :: any,
		switches = {} :: { [string]: boolean },
		humans = 0,
		bots = 0,
		nodeTurn = 0,
		practice = false,
		readOnly = false,
		clockOffset = 0,
		roundAt = 0,
		wallet = { coins = 0, milli = 0, dust = 0, rate = 0 },
		walletAt = 0,
		items = {} :: { [string]: Types.Item },
		itemCount = 0,
		inventoryRev = 0,
		parts = {} :: { [string]: any },
		owned = {} :: { [string]: boolean },
		status = "loading",
		utc = 0,
		utcAt = 0,
		plots = {} :: { [number]: any },
		shop = nil :: any,
		trade = nil :: any,
		arena = nil :: any,
		signals = {} :: { [string]: Signal.Signal<...any> },
		seen = {} :: { [string]: boolean },
		seenOrder = {} :: { string },
	}, State) :: any
end

-- Signals -------------------------------------------------------------------------------

function State.on(self: any, topic: string, handler: (...any) -> ()): Signal.Connection
	local signal = self.signals[topic]
	if not signal then
		signal = Signal.new()
		self.signals[topic] = signal
	end
	return signal:Connect(handler)
end

function State.fire(self: any, topic: string, ...: any)
	local signal = self.signals[topic]
	if signal then
		signal:Fire(...)
	end
end

-- Clock ------------------------------------------------------------------------------------

local function localMs(): number
	return os.clock() * 1_000
end

function State.now(self: any): number
	return localMs() + self.clockOffset
end

function State.utcNow(self: any): number
	return self.utc + (os.clock() - self.utcAt)
end

-- Week 1 to 4 of the season, for the highlight on the factory menu.
function State.themeWeek(self: any): number
	local limits = self.parts.limits
	return Balance.themeWeek(if limits and limits.seasonEnds then limits.seasonEnds - self:utcNow() else 0)
end

-- Streams -------------------------------------------------------------------------------------

function State.applyRound(self: any, delta: any)
	if self.round and delta.revision < (self.revision or 0) then
		return
	end
	local before = self.round
	self.revision = delta.revision
	self.clockOffset = delta.clock - localMs()
	self.roundAt = os.clock()
	self.round = delta.round
	self.actors = delta.actors
	self.nodes = delta.nodes
	self.nodeTurn = delta.nodeTurn
	self.events = delta.events
	self.humans = delta.humans
	self.bots = delta.bots
	self.practice = delta.practice
	self.readOnly = delta.readOnly
	self.switches = delta.switches
	if not before or before.roundId ~= delta.round.roundId then
		self:fire("newRound", delta.round)
	end
	if not before or before.state ~= delta.round.state or before.roundId ~= delta.round.roundId then
		self:fire("roundState", delta.round)
	end
	if not before or before.owner ~= delta.round.owner then
		self:fire("owner", delta.round.owner, if before then before.owner else 0)
	end
	self:fire("round", delta.round)
end

local function indexCollection(list: { string }): { [string]: boolean }
	local owned = {}
	for _, key in list do
		owned[key] = true
	end
	return owned
end

function State.applyPrivate(self: any, delta: any)
	if delta.reply then
		self:fire("reply", delta.reply)
		return
	end
	if delta.full then
		self.items = {}
		self.parts = {}
	elseif not self.ready then
		-- A partial update before the first snapshot cannot be used.
		return
	end
	self.wallet = delta.wallet
	self.walletAt = os.clock()
	self.status = delta.status
	self.utc, self.utcAt = delta.utc, os.clock()
	local touched = delta.full == true
	for uid, item in delta.items do
		self.items[uid] = item
		touched = true
	end
	for _, uid in delta.removed do
		self.items[uid] = nil
		touched = true
	end
	self.inventoryRev = delta.inventoryRev
	local count = 0
	for _ in self.items do
		count += 1
	end
	self.itemCount = count
	for name, value in delta.parts do
		self.parts[name] = value
		if name == "collection" then
			self.owned = indexCollection(value)
		end
	end
	local first = not self.ready
	self.ready = true
	if delta.parts.settings or first then
		self:fire("settings", self.parts.settings)
	end
	if first then
		self:fire("ready")
	end
	self:fire("wallet")
	if touched or delta.parts.slots then
		self:fire("items")
	end
	for name in delta.parts do
		self:fire("part:" .. name, self.parts[name])
	end
	self:fire("private")
end

function State.applyPresentation(self: any, message: any)
	local id = message.eventId
	if id then
		if self.seen[id] then
			return
		end
		self.seen[id] = true
		table.insert(self.seenOrder, id)
		if #self.seenOrder > 200 then
			self.seen[table.remove(self.seenOrder, 1) :: string] = nil
		end
	end
	local anchors = message.anchors or {}
	self:fire("present", message.effectId, anchors)
	self:fire("present:" .. message.effectId, anchors)
end

function State.applyPlot(self: any, seat: number, display: any)
	self.plots[seat] = display
	if display.userId == self.userId and self.seat ~= seat then
		self.seat = seat
		self:fire("seat", seat)
	elseif self.seat == seat and display.userId ~= self.userId then
		self.seat = 0
	end
	self:fire("plot", seat, display)
end

-- Questions about the contest ----------------------------------------------------------------------

function State.remaining(self: any): number
	if not self.round then
		return 0
	end
	return math.max(0, self.round.remaining - (os.clock() - self.roundAt) * 1_000)
end

function State.charge(self: any, seat: number): number
	local round = self.round
	if not round then
		return 0
	end
	local charge = round.charges[tostring(seat)] or 0
	if round.owner == seat and round.state == "Contest" then
		-- Shown a little ahead between updates; the next update corrects it.
		charge += math.min(250, (os.clock() - self.roundAt) * 1_000)
	end
	return math.clamp(charge, 0, round.goal)
end

function State.cells(self: any, seat: number): number
	local round = self.round
	if not round then
		return 0
	end
	return math.floor(self:charge(seat) / (round.goal / Config.Capture.Cells))
end

-- Everyone with a seat, best first. Ties keep seat order so the list does not jump.
function State.standings(self: any): { { seat: number, charge: number, bot: boolean } }
	local rows = {}
	for seat = 1, Config.Session.Seats do
		local actor = self.actors[tostring(seat)]
		if actor then
			table.insert(rows, { seat = seat, charge = self:charge(seat), bot = actor.bot == true })
		end
	end
	table.sort(rows, function(a: any, b: any): boolean
		if a.charge ~= b.charge then
			return a.charge > b.charge
		end
		return a.seat < b.seat
	end)
	return rows
end

function State.me(self: any): any
	return self.actors[tostring(self.seat)]
end

function State.nameOf(self: any, seat: number): string
	local plot = self.plots[seat]
	return if plot then plot.name else ""
end

function State.contested(self: any): boolean
	return self.round ~= nil and (self.round.state == "Contest" or self.round.state == "Recovery")
end

-- Questions about my factory --------------------------------------------------------------------------

function State.coins(self: any): number
	local wallet = self.wallet
	if self.readOnly then
		return wallet.coins
	end
	local milli = wallet.milli + wallet.rate * (os.clock() - self.walletAt)
	return math.min(Config.Economy.CoinCap, wallet.coins + math.floor(milli / 1_000))
end

function State.slotOf(self: any, uid: string): number?
	for slot, placed in self.parts.slots or {} do
		if placed == uid then
			return tonumber(slot)
		end
	end
	return nil
end

function State.placed(self: any): { [string]: number }
	local map = {}
	for slot, uid in self.parts.slots or {} do
		map[uid] = tonumber(slot) or 0
	end
	return map
end

function State.slotCount(self: any): number
	local limits = self.parts.limits
	return if limits then limits.slotCount else Config.Economy.StartSlots
end

function State.freeSlot(self: any): number?
	local slots = self.parts.slots or {}
	for slot = 1, self:slotCount() do
		if slots[tostring(slot)] == nil then
			return slot
		end
	end
	return nil
end

-- Factory multiplier in percent, as used by the income formula.
function State.bonus(self: any): number
	local upgrades = self.parts.upgrades or {}
	return Balance.bonusPercent(upgrades.efficiency or 0, upgrades.rebirth or 0)
end

function State.rateOf(self: any, item: any): number
	return math.floor(Balance.itemRateMilli(item.catalogId, item.stars, item.mutation) * self:bonus() / 100)
end

function State.shards(self: any, catalogId: string): number
	return (self.parts.shards or {})[catalogId] or 0
end

function State.has(self: any, key: string): boolean
	return self.owned[key] == true
end

function State.unique(self: any): number
	local count = 0
	for _, producer in Catalogs.Producers do
		if self.owned["got:" .. producer.id] then
			count += 1
		end
	end
	return count
end

function State.inboxCount(self: any): number
	local total = 0
	for _, bundle in self.parts.inbox or {} do
		total += bundle.count
	end
	return total
end

-- Items sorted for lists. `filter` may be nil.
function State.list(self: any, order: string, filter: ((Types.Item) -> boolean)?): { Types.Item }
	local rows: { Types.Item } = {}
	for _, item in self.items do
		if not filter or filter(item) then
			table.insert(rows, item)
		end
	end
	local function rate(item: Types.Item): number
		return Balance.itemRateMilli(item.catalogId, item.stars, item.mutation)
	end
	table.sort(rows, function(a: Types.Item, b: Types.Item): boolean
		if order == "new" and a.createdAt ~= b.createdAt then
			return a.createdAt > b.createdAt
		elseif order == "id" and a.catalogId ~= b.catalogId then
			return a.catalogId < b.catalogId
		elseif order == "rateUp" and rate(a) ~= rate(b) then
			return rate(a) < rate(b)
		elseif rate(a) ~= rate(b) and order ~= "rateUp" then
			return rate(a) > rate(b)
		end
		return a.uid < b.uid
	end)
	return rows
end

return State
