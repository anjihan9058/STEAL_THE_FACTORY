--!strict
-- Event log for people only. No names, chat, addresses or raw receipts ever reach a record.

local AnalyticsService = {}
AnalyticsService.__index = AnalyticsService

local ALLOWED = {
	join_ready = { "loadMs", "humans", "bots", "input" },
	tutorial_claim = { "elapsed", "skipped" },
	center_seen = { "elapsed", "remaining", "roundType" },
	hold_attempt = { "elapsed", "remaining", "roundType" },
	capture_ok = { "ownMs", "source", "cause" },
	capture_lost = { "ownMs", "source", "cause" },
	reward_committed = { "tier", "place", "mode", "recovery", "humanCount" },
	placed = { "catalogId", "source", "cpsBand" },
	crafted = { "catalogId", "source", "cpsBand" },
	join_next = { "elapsed", "lastPlace" },
	economy_source = { "currency", "amount", "category", "balanceBand" },
	economy_sink = { "currency", "amount", "category", "balanceBand" },
	growth_wall = { "cause", "level" },
	trade_state = { "stage", "ageBand", "errorCode" },
	shop_open = { "sku", "entry", "experiment" },
	shop_preview = { "sku", "entry", "experiment" },
	shop_prompt = { "sku", "entry", "experiment" },
	receipt_applied = { "sku", "productKind", "attribution" },
	bot_replaced = { "role", "humanCount", "result" },
	bot_recovery = { "role", "humanCount", "result" },
	save_error = { "module", "retry", "reasonCode" },
	pattern_signal = { "kind", "count" },
} :: { [string]: { string } }
AnalyticsService.Allowed = ALLOWED

local FUNNEL = { "join_ready", "center_seen", "hold_attempt", "capture_ok", "reward_committed", "placed", "join_next" }

function AnalyticsService.new(ctx: any)
	return setmetatable({
		ctx = ctx,
		joinedAt = {} :: { [number]: number },
		once = {} :: { [string]: boolean },
		errors = {} :: { any },
		counts = {} :: { [string]: number },
	}, AnalyticsService)
end

function AnalyticsService.band(value: number): string
	if value < 1 then
		return "0"
	end
	return "1e" .. math.floor(math.log10(value))
end

-- `userId` 0 marks a server-level record.
function AnalyticsService.log(self: any, userId: number, name: string, fields: { [string]: any })
	local allowed = ALLOWED[name]
	if not allowed then
		return
	end
	local clean: { [string]: any } = {}
	for _, field in allowed do
		if fields[field] ~= nil then
			clean[field] = fields[field]
		end
	end
	self.counts[name] = (self.counts[name] or 0) + 1
	self.ctx.analyticsPort:record(userId, name, clean)
end

-- First-visit funnel: each step is reported once per session.
function AnalyticsService.funnel(self: any, userId: number, step: string, fields: { [string]: any }?)
	local key = userId .. ":" .. step
	if self.once[key] then
		return
	end
	self.once[key] = true
	local data: { [string]: any } = fields or {}
	data.elapsed = self:elapsed(userId)
	self:log(userId, step, data)
	local index = table.find(FUNNEL, step)
	if index then
		self.ctx.analyticsPort:funnel(userId, index, step)
	end
end

function AnalyticsService.elapsed(self: any, userId: number): number
	local at = self.joinedAt[userId]
	return if at then math.floor((self.ctx.clock.now() - at) / 1_000) else 0
end

function AnalyticsService.economy(self: any, userId: number, flow: "source" | "sink", currency: string, amount: number, category: string, balance: number)
	self:log(userId, "economy_" .. flow, { currency = currency, amount = amount, category = category, balanceBand = AnalyticsService.band(balance) })
	self.ctx.analyticsPort:economy(userId, flow, currency, amount, category, balance)
end

function AnalyticsService.saveError(self: any, module: string, retry: number, code: string)
	table.insert(self.errors, { module = module, retry = retry, code = code })
	if #self.errors > 200 then
		table.remove(self.errors, 1)
	end
	self:log(0, "save_error", { module = module, retry = retry, reasonCode = code })
end

function AnalyticsService.signal(self: any, kind: string, count: number)
	self:log(0, "pattern_signal", { kind = kind, count = count })
end

function AnalyticsService.forget(self: any, userId: number)
	self.joinedAt[userId] = nil
	local prefix = userId .. ":"
	for key in self.once do
		if string.sub(key, 1, #prefix) == prefix then
			self.once[key] = nil
		end
	end
end

return AnalyticsService
