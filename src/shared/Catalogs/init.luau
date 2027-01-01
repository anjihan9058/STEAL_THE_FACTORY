--!strict
-- Joined view over every content table. Producers and recipes are generated from the master document.

local Types = require(script.Parent.Types)
local Producers = require(script.Producers)
local Weapons = require(script.Weapons)
local Cosmetics = require(script.Cosmetics)
local Skus = require(script.Skus)

local Catalogs = {}

Catalogs.Producers = Producers.List
Catalogs.Recipes = Producers.Recipes
Catalogs.Weapons = Weapons.List
Catalogs.Cosmetics = Cosmetics
Catalogs.Skus = Skus.List

Catalogs.TierOrder = { "common", "uncommon", "rare", "epic", "legendary", "mythic", "secret", "special" } :: { string }

local producerById: { [string]: Types.Producer } = {}
local byTier: { [string]: { Types.Producer } } = {}
for _, producer in Producers.List do
	producerById[producer.id] = producer
	local bucket = byTier[producer.tier]
	if not bucket then
		bucket = {}
		byTier[producer.tier] = bucket
	end
	table.insert(bucket, producer)
end

local weaponById: { [string]: Types.Weapon } = {}
local weaponsByTier: { [string]: { Types.Weapon } } = {}
for _, weapon in Weapons.List do
	weaponById[weapon.id] = weapon
	local bucket = weaponsByTier[weapon.tier]
	if not bucket then
		bucket = {}
		weaponsByTier[weapon.tier] = bucket
	end
	table.insert(bucket, weapon)
end

local recipeById: { [string]: Types.Recipe } = {}
for _, recipe in Producers.Recipes do
	recipeById[recipe.id] = recipe
end

Catalogs.Mutations = {
	{ id = "normal", weight = 880, mult100 = 100, researchCost = 0, rank = 1 },
	{ id = "gold", weight = 60, mult100 = 115, researchCost = 30, rank = 2 },
	{ id = "diamond", weight = 30, mult100 = 130, researchCost = 70, rank = 3 },
	{ id = "lava", weight = 15, mult100 = 145, researchCost = 140, rank = 4 },
	{ id = "ice", weight = 8, mult100 = 160, researchCost = 260, rank = 5 },
	{ id = "rainbow", weight = 4, mult100 = 180, researchCost = 450, rank = 6 },
	{ id = "cosmic", weight = 2, mult100 = 200, researchCost = 750, rank = 7 },
	{ id = "glitch", weight = 1, mult100 = 225, researchCost = 1_200, rank = 8 },
} :: { Types.Mutation }

local mutationById: { [string]: Types.Mutation } = {}
for _, mutation in Catalogs.Mutations do
	mutationById[mutation.id] = mutation
end

-- Ownership is always shown as colour + emblem + number.
Catalogs.Seats = {
	{ id = 1, key = "red", emblem = "▲", color = { 235, 87, 87 }, nameKo = "빨강 삼각", nameEn = "Red Triangle" },
	{ id = 2, key = "blue", emblem = "◆", color = { 72, 140, 240 }, nameKo = "파랑 마름모", nameEn = "Blue Diamond" },
	{ id = 3, key = "green", emblem = "☘", color = { 76, 187, 110 }, nameKo = "초록 잎", nameEn = "Green Leaf" },
	{ id = 4, key = "yellow", emblem = "★", color = { 245, 200, 66 }, nameKo = "노랑 별", nameEn = "Yellow Star" },
	{ id = 5, key = "purple", emblem = "☾", color = { 155, 108, 230 }, nameKo = "보라 달", nameEn = "Purple Moon" },
	{ id = 6, key = "orange", emblem = "⚡", color = { 244, 140, 56 }, nameKo = "주황 번개", nameEn = "Orange Bolt" },
	{ id = 7, key = "pink", emblem = "♥", color = { 240, 120, 180 }, nameKo = "분홍 하트", nameEn = "Pink Heart" },
	{ id = 8, key = "white", emblem = "❄", color = { 232, 240, 245 }, nameKo = "흰색 눈꽃", nameEn = "White Snow" },
}

Catalogs.TierColor = {
	common = { 160, 174, 186 },
	uncommon = { 104, 199, 140 },
	rare = { 84, 160, 240 },
	epic = { 178, 120, 240 },
	legendary = { 255, 178, 56 },
	mythic = { 255, 98, 130 },
	secret = { 60, 226, 226 },
	special = { 250, 222, 120 },
} :: { [string]: { number } }

function Catalogs.producer(id: string): Types.Producer?
	return producerById[id]
end

function Catalogs.mustProducer(id: string): Types.Producer
	local producer = producerById[id]
	assert(producer, "unknown producer " .. tostring(id))
	return producer
end

function Catalogs.tier(tier: string): { Types.Producer }
	return byTier[tier] or {}
end

function Catalogs.weapon(id: string): Types.Weapon?
	return weaponById[id]
end

function Catalogs.weaponTier(tier: string): { Types.Weapon }
	return weaponsByTier[tier] or {}
end

function Catalogs.recipe(id: string): Types.Recipe?
	return recipeById[id]
end

function Catalogs.mutation(id: string): Types.Mutation?
	return mutationById[id]
end

return Catalogs
