--!strict
-- Appearance-only store. Prices and ownership always come from the platform; receipts are applied once.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Skus = require(Shared.Catalogs.Skus)
local Catalogs = require(Shared.Catalogs)
local ServerConfig = require(script.Parent.Parent.ServerConfig)

local CommerceService = {}
CommerceService.__index = CommerceService

function CommerceService.new(ctx: any)
	local ids = ServerConfig.Skus[ctx.env.name] or {}
	if ctx.env.skuOverride then
		ids = ctx.env.skuOverride -- test adapter only; never set by the live bootstrap
	end
	local byProduct: { [number]: string } = {}
	local byPass: { [number]: string } = {}
	for key, id in ids do
		local sku = Skus.get(key)
		if sku and id > 0 then
			if sku.kind == "product" then
				byProduct[id] = key
			else
				byPass[id] = key
			end
		end
	end
	for id, key in ServerConfig.RetiredProducts do
		byProduct[id] = byProduct[id] or key
	end
	return setmetatable({
		ctx = ctx,
		ids = ids,
		byProduct = byProduct,
		byPass = byPass,
		prices = {} :: { [string]: { price: number?, at: number } },
		passState = {} :: { [number]: { [string]: "owned" | "none" | "unknown" } },
		uses = {} :: { [string]: boolean },
	}, CommerceService)
end

-- Passes ---------------------------------------------------------------------------

-- An error keeps whatever was known before. Only a definite "no" removes access, and items are never deleted.
function CommerceService.refreshPasses(self: any, session: any)
	local states: { [string]: "owned" | "none" | "unknown" } = {}
	self.passState[session.userId] = states
	local changes: { [string]: boolean } = {}
	for id, key in self.byPass do
		local ok, owned = self.ctx.commercePort:ownsPass(session.userId, id)
		if not ok then
			states[key] = "unknown"
		else
			states[key] = if owned then "owned" else "none"
			if (session.profile.entitlements[key] == true) ~= owned then
				changes[key] = owned
			end
		end
	end
	if next(changes) then
		self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
			for key, owned in changes do
				profile.entitlements[key] = if owned then true else nil :: any
			end
			return true, nil
		end, true)
		self.ctx.plots:publishUser(session.userId)
	end
end

function CommerceService.passPromptFinished(self: any, userId: number, passId: number, purchased: boolean)
	local key = self.byPass[passId]
	if not key or not purchased then
		return
	end
	-- The prompt result is only a hint. Ownership is read back from the platform.
	task.spawn(function()
		for attempt = 1, 6 do
			local session = self.ctx.sessions:get(userId)
			if not session then
				return
			end
			self:refreshPasses(session)
			if session.profile.entitlements[key] then
				self.ctx.sessions:saveNow(session)
				self.ctx.net:presentTo(userId, "purchase", { sku = key, state = "owned" })
				self.ctx.analytics:log(userId, "receipt_applied", { sku = key, productKind = "pass" })
				return
			end
			task.wait(attempt * 2)
		end
		self.ctx.net:presentTo(userId, "purchase", { sku = key, state = "checking" })
	end)
end

-- Receipts ---------------------------------------------------------------------------

-- Returns true only after the ticket and the receipt mark are saved together.
function CommerceService.processReceipt(self: any, receipt: { PlayerId: number, ProductId: number, PurchaseId: string }): boolean
	local key = self.byProduct[receipt.ProductId]
	if not key then
		self.ctx.analytics:saveError("receipt", 0, "unknown_product")
		return false
	end
	if self.ctx.env.private then
		return false -- practice servers never save, so the platform will ask again in a public server
	end
	local session = self.ctx.sessions:get(receipt.PlayerId)
	if not session or session.status ~= "ready" then
		return false
	end
	local purchaseId = tostring(receipt.PurchaseId)
	local fresh = session.profile.receipts[purchaseId] == nil
	if fresh then
		local ok = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
			if profile.receipts[purchaseId] == nil then
				profile.receipts[purchaseId] = true
				profile.tickets[key] = (profile.tickets[key] or 0) + 1
			end
			return true, nil
		end, true)
		if not ok then
			return false
		end
	end
	if not self.ctx.sessions:saveNow(session) then
		self.ctx.analytics:saveError("receipt", 0, "save_failed")
		return false
	end
	if fresh then
		self.ctx.net:presentTo(receipt.PlayerId, "purchase", { sku = key, state = "ticket" })
		self.ctx.analytics:log(receipt.PlayerId, "receipt_applied", { sku = key, productKind = "product" })
	end
	return true
end

-- Store front --------------------------------------------------------------------------

function CommerceService.saleOpen(self: any): boolean
	return self.ctx.flags:get("StoreEnabled") == true and not self.ctx.env.private and not self.ctx.flags:get("EconomyReadOnly")
end

local function price(self: any, key: string): number?
	local id = self.ids[key] or 0
	local sku = Skus.get(key)
	if id <= 0 or not sku then
		return nil
	end
	local utc = self.ctx.clock.utc()
	local cached = self.prices[key]
	if cached and utc - cached.at < (if cached.price then 300 else 30) then
		return cached.price
	end
	local ok, value, forSale = self.ctx.commercePort:price(id, sku.kind)
	local result = if ok and forSale and type(value) == "number" then value else nil
	self.prices[key] = { price = result, at = utc }
	return result
end

function CommerceService.view(self: any, userId: number): { any }
	local session = self.ctx.sessions:get(userId)
	local rows = {}
	local open = self:saleOpen()
	for _, sku in Skus.List do
		local amount = if open then price(self, sku.key) else nil
		local owned: boolean = sku.kind == "pass" and session ~= nil and session.profile.entitlements[sku.key] == true
		table.insert(rows, {
			key = sku.key,
			price = amount, -- nil means "cannot be bought right now"; no number is ever guessed
			owned = owned,
			tickets = if session then session.profile.tickets[sku.key] or 0 else 0,
			available = amount ~= nil and not owned,
		})
	end
	return rows
end

function CommerceService.prompt(self: any, userId: number, key: string?): (boolean, string?)
	local sku = if key then Skus.get(key) else nil
	if not sku or not key then
		return false, "store_unavailable"
	end
	if not self:saleOpen() or price(self, key) == nil then
		return false, "store_unavailable"
	end
	local session = self.ctx.sessions:get(userId)
	if not session or session.status ~= "ready" then
		return false, "saving_paused"
	end
	if sku.kind == "pass" and session.profile.entitlements[key] then
		return false, "already_owned"
	end
	self.ctx.commercePort:prompt(userId, self.ids[key], sku.kind)
	return true, nil
end

-- Tickets --------------------------------------------------------------------------------

-- A ticket still marked as starting when its server closed goes back to the player.
function CommerceService.restoreUses(self: any, session: any)
	if next(session.profile.pendingUses) == nil then
		return
	end
	self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		for requestId, use in profile.pendingUses do
			profile.tickets[use.sku] = (profile.tickets[use.sku] or 0) + 1
			profile.pendingUses[requestId] = nil
		end
		return true, nil
	end, true)
	self.ctx.net:presentTo(session.userId, "toast", { key = "Shop.Restored", tone = "good" })
end

function CommerceService.showAllowed(self: any): boolean
	local state = self.ctx.round.state
	return state ~= "Contest" and state ~= "Recovery" and state ~= "Boss" and state ~= "BossWarning"
end

function CommerceService.useTicket(self: any, userId: number, key: string?, requestId: string, picks: { string }?): (boolean, string?)
	local session = self.ctx.sessions:get(userId)
	local seat = self.ctx.plots:seatOf(userId)
	if not session or not seat or (key ~= "D01" and key ~= "D02") then
		return false, "store_unavailable"
	end
	if not self:showAllowed() then
		return false, "show_later"
	end
	local useKey = userId .. ":" .. requestId
	if self.uses[useKey] then
		return false, "already_used"
	end
	local parade: { string } = {}
	if key == "D02" then
		for _, id in picks or {} do
			if Catalogs.producer(id) and session.profile.collection["got:" .. id] and not table.find(parade, id) then
				table.insert(parade, id)
			end
		end
		if #parade ~= 3 then
			return false, "parade_three"
		end
	end
	local sku = key :: string
	local ok, reason = self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		if (profile.tickets[sku] or 0) < 1 then
			return false, "no_ticket"
		end
		profile.tickets[sku] -= 1
		profile.useSeq += 1
		profile.pendingUses[requestId] = { sku = sku, atUtc = self.ctx.clock.utc() }
		return true, nil
	end, true)
	if not ok then
		return false, reason
	end
	self.uses[useKey] = true
	if not self.ctx.sessions:saveNow(session) then
		return false, "save_failed" -- the waiting record returns the ticket on the next join
	end
	self.ctx.net:present(if sku == "D01" then "skyShow" else "parade", { seat = seat.index, picks = parade, ms = 20_000 })
	self.ctx.sessions:transact(session, function(profile: Types.Profile): (boolean, string?)
		profile.pendingUses[requestId] = nil :: any
		return true, nil
	end, true)
	self.ctx.sessions:saveSoon(session)
	return true, nil
end

function CommerceService.forget(self: any, userId: number)
	self.passState[userId] = nil
end

return CommerceService
