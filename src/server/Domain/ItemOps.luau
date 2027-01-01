--!strict
-- Inventory, slots and inbox rules. Every function checks first and changes second, so a refusal changes nothing.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Catalogs = require(Shared.Catalogs)
local Table = require(Shared.Table)

type Profile = Types.Profile
type Item = Types.Item
export type Deps = { uid: () -> string, utc: number }
export type Attrs = { catalogId: string, stars: number?, mutation: string?, source: string, bound: boolean?, noDust: boolean? }

local ItemOps = {}

function ItemOps.slotOf(profile: Profile, uid: string): string?
	for slot, placed in profile.slots do
		if placed == uid then
			return slot
		end
	end
	return nil
end

function ItemOps.placedSet(profile: Profile): { [string]: boolean }
	local set = {}
	for _, uid in profile.slots do
		set[uid] = true
	end
	return set
end

function ItemOps.storedCount(profile: Profile): number
	return Table.count(profile.inventory) - Table.count(profile.slots)
end

function ItemOps.hasRoom(profile: Profile): boolean
	return ItemOps.storedCount(profile) < Balance.storageCapacity(profile)
end

-- New crafting and trading pause while the inbox holds too many bundles.
function ItemOps.inboxBlocked(profile: Profile): boolean
	return #profile.inbox >= Config.Economy.InboxBlockBundles
end

function ItemOps.discover(profile: Profile, item: { catalogId: string, stars: number, mutation: string })
	profile.collection["got:" .. item.catalogId] = true
	profile.collection["star:" .. item.catalogId .. ":" .. item.stars] = true
	profile.collection["mut:" .. item.catalogId .. ":" .. item.mutation] = true
end

local function make(attrs: Attrs, deps: Deps): Item
	return {
		uid = deps.uid(),
		catalogId = attrs.catalogId,
		stars = attrs.stars or 1,
		mutation = attrs.mutation or "normal",
		source = attrs.source,
		bound = attrs.bound == true,
		favorite = false,
		createdAt = deps.utc,
		tradeHold = nil,
		noDust = if attrs.noDust then true else nil,
	}
end
ItemOps.make = make

function ItemOps.toInbox(profile: Profile, attrs: Attrs, count: number, deps: Deps)
	local stars = attrs.stars or 1
	local mutation = attrs.mutation or "normal"
	for _, bundle in profile.inbox do
		if
			bundle.catalogId == attrs.catalogId
			and bundle.stars == stars
			and bundle.mutation == mutation
			and bundle.source == attrs.source
			and bundle.bound == (attrs.bound == true)
			and (bundle.noDust == true) == (attrs.noDust == true)
		then
			bundle.count += count
			return
		end
	end
	table.insert(profile.inbox, {
		id = deps.uid(),
		catalogId = attrs.catalogId,
		stars = stars,
		mutation = mutation,
		source = attrs.source,
		bound = attrs.bound == true,
		noDust = if attrs.noDust then true else nil,
		count = count,
		createdAt = deps.utc,
	})
end

-- Always succeeds: storage first, then the unlimited inbox.
function ItemOps.grant(profile: Profile, attrs: Attrs, deps: Deps): ("storage" | "inbox", string?)
	ItemOps.discover(profile, { catalogId = attrs.catalogId, stars = attrs.stars or 1, mutation = attrs.mutation or "normal" })
	if ItemOps.hasRoom(profile) then
		local item = make(attrs, deps)
		profile.inventory[item.uid] = item
		return "storage", item.uid
	end
	ItemOps.toInbox(profile, attrs, 1, deps)
	return "inbox", nil
end

function ItemOps.firstEmptySlot(profile: Profile): number?
	for slot = 1, Balance.slotCount(profile) do
		if profile.slots[tostring(slot)] == nil then
			return slot
		end
	end
	return nil
end

-- Ready to be spent: in storage, not favourite, not held by a trade.
function ItemOps.spendable(profile: Profile, uid: string): (Item?, string?)
	local item = profile.inventory[uid]
	if not item then
		return nil, "item_missing"
	end
	if item.tradeHold then
		return nil, "item_held"
	end
	if item.favorite then
		return nil, "item_locked"
	end
	if ItemOps.slotOf(profile, uid) then
		return nil, "item_placed"
	end
	return item, nil
end

-- Resolves a list of spendable items and refuses duplicates.
function ItemOps.spendList(profile: Profile, uids: { string }?): ({ Item }?, string?)
	if not uids or #uids == 0 then
		return nil, "nothing_selected"
	end
	local seen, items = {}, {}
	for _, uid in uids do
		if seen[uid] then
			return nil, "duplicate_item"
		end
		seen[uid] = true
		local item, reason = ItemOps.spendable(profile, uid)
		if not item then
			return nil, reason
		end
		table.insert(items, item)
	end
	return items, nil
end

-- The last producer is never destroyed or handed away.
function ItemOps.keepsOne(profile: Profile, removing: number): boolean
	return Table.count(profile.inventory) - removing >= 1
end

function ItemOps.place(profile: Profile, uid: string, slot: number): (boolean, string?)
	local item = profile.inventory[uid]
	if not item then
		return false, "item_missing"
	end
	if item.tradeHold then
		return false, "item_held"
	end
	if slot < 1 or slot > Balance.slotCount(profile) then
		return false, "slot_locked"
	end
	local key = tostring(slot)
	local from = ItemOps.slotOf(profile, uid)
	if from == key then
		return true, nil
	end
	local displaced = profile.slots[key]
	if displaced and (profile.inventory[displaced] :: Item).tradeHold then
		return false, "item_held"
	end
	if from then
		-- Moving between slots swaps both items.
		profile.slots[from] = displaced :: any
	end
	profile.slots[key] = uid
	profile.collection["placed:" .. item.catalogId] = true
	return true, nil
end

function ItemOps.unplace(profile: Profile, slot: number): (boolean, string?)
	local key = tostring(slot)
	local uid = profile.slots[key]
	if not uid then
		return false, "slot_empty"
	end
	if Table.count(profile.slots) <= 1 then
		return false, "last_producer"
	end
	if not ItemOps.hasRoom(profile) then
		return false, "storage_full"
	end
	profile.slots[key] = nil
	return true, nil
end

function ItemOps.claimInbox(profile: Profile, bundleId: string, amount: number, deps: Deps): (boolean, string?, number?)
	for index, bundle in profile.inbox do
		if bundle.id == bundleId then
			local room = Balance.storageCapacity(profile) - ItemOps.storedCount(profile)
			local take = math.min(amount, bundle.count, room)
			if take <= 0 then
				return false, "storage_full", nil
			end
			for _ = 1, take do
				local item = make(bundle :: any, deps)
				item.createdAt = bundle.createdAt
				profile.inventory[item.uid] = item
			end
			bundle.count -= take
			if bundle.count <= 0 then
				table.remove(profile.inbox, index)
			end
			return true, nil, take
		end
	end
	return false, "item_missing", nil
end

function ItemOps.recycle(profile: Profile, uids: { string }?): (boolean, string?, number?)
	local items, reason = ItemOps.spendList(profile, uids)
	if not items then
		return false, reason, nil
	end
	if not ItemOps.keepsOne(profile, #items) then
		return false, "last_producer", nil
	end
	local dust = 0
	for _, item in items do
		dust += Balance.recycleDust(item)
		profile.inventory[item.uid] = nil
	end
	profile.dust += dust
	return true, nil, dust
end

function ItemOps.recycleInbox(profile: Profile, bundleId: string, amount: number): (boolean, string?, number?)
	for index, bundle in profile.inbox do
		if bundle.id == bundleId then
			local take = math.min(amount, bundle.count)
			local dust = Balance.recycleDust(bundle) * take
			profile.dust += dust
			bundle.count -= take
			if bundle.count <= 0 then
				table.remove(profile.inbox, index)
			end
			return true, nil, dust
		end
	end
	return false, "item_missing", nil
end

function ItemOps.favorite(profile: Profile, uid: string, value: boolean): (boolean, string?)
	local item = profile.inventory[uid]
	if not item then
		return false, "item_missing"
	end
	item.favorite = value
	return true, nil
end

-- How many copies of each producer the player holds, including placed and inbox copies.
function ItemOps.owned(profile: Profile): { [string]: number }
	local owned = {}
	for _, item in profile.inventory do
		owned[item.catalogId] = (owned[item.catalogId] or 0) + 1
	end
	for _, bundle in profile.inbox do
		owned[bundle.catalogId] = (owned[bundle.catalogId] or 0) + bundle.count
	end
	return owned
end

function ItemOps.knownProducer(catalogId: string?): boolean
	return catalogId ~= nil and Catalogs.producer(catalogId) ~= nil
end

return ItemOps
