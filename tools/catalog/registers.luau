-- Writes the two tables the owner needs, straight from the game data:
--   art/licenses/asset_register.csv   every model, sound and texture, who made it and what replaces it
--   docs/PRODUCTS.csv                 the eight products to create in Creator Dashboard
-- Run after tools/blender/build_all.py and tools/audio/make_sounds.py:  lune run tools/catalog/registers
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Runtime = require("../../tests/harness/Runtime")

local rt = Runtime.new()
local Manifest = rt:shared("AssetManifest")
local Catalogs = rt:shared("Catalogs")
local models = serde.decode("json", fs.readFile("build/models.json"))

local function cell(value)
	local text = tostring(value)
	return if string.find(text, '[,"\n]') then '"' .. string.gsub(text, '"', '""') .. '"' else text
end
local function line(values)
	local cells = {}
	for index = 1, #values do
		cells[index] = cell(values[index])
	end
	return table.concat(cells, ",")
end
local function sha(path)
	return serde.hash("sha256", fs.readFile(path))
end
local function rows(path)
	local out, head = {}, nil
	for text in string.gmatch(fs.readFile(path), "[^\r\n]+") do
		local cells = string.split(text, ",")
		if head then
			local row = {}
			for index, name in head do
				row[name] = cells[index]
			end
			table.insert(out, row)
		else
			head = cells
		end
	end
	return out
end

local NAMES = { producers = "producer", products = "product", bodies = "body", weapons = "weapon", landmarks = "landmark", decor = "decor" }
local BUILDERS = {
	producers = "Models.producer",
	products = "Models.product",
	bodies = "Models.body",
	weapons = "Models.weapon",
	landmarks = "Models.landmark",
	decor = "Models.decor",
}
-- Outside packs: where the unchanged originals are kept and when they were fetched.
local PACKS = {
	["Ultimate Modular Sci-Fi Pack"] = { folder = "art/source/quaternius_scifi", retrievedAt = "2027-01-02", report = "art/exports/mesh/kit/report_kit.csv" },
}
-- Scenery the map places again and again. Left out: what the design keeps original (crane, lever, rails),
-- characters, and decorations players collect.
local REPEATED = {
	landmarks = { "Cover01", "Desk01", "Dock01", "Kiosk01", "Node1", "Node2", "Node3", "Practice01", "Rock01", "Shed01", "Statue01" },
	decor = { "stage_1", "stage_2", "stage_3", "stage_4", "stage_5", "stage_6", "stage_7", "stage_8", "dock_classic", "seller_classic", "env_observatory", "season_light", "season_seller" },
}
local kits = {}
for name, pack in PACKS do
	kits[name] = {}
	for _, row in rows(pack.report) do
		kits[name][row.id] = row
	end
end
local out = { "id,file,source,author,license,archiveHash,retrievedAt,modifications,owner,assetId,status,fallback,triangles" }
local total, outside = 0, 0
for _, group in { "landmarks", "producers", "bodies", "products", "weapons", "decor" } do
	local report = {}
	for _, row in rows(`art/exports/mesh/{group}/report_{group}.csv`) do
		report[row.id] = row
	end
	for _, model in models[group] do
		local key = NAMES[group] .. "/" .. model.id
		local entry, seen = Manifest.Models[key], report[model.id]
		assert(seen, "no mesh report for " .. key)
		total += 1
		local pack = if entry and entry.source ~= "internal" then assert(PACKS[entry.source], "unknown pack " .. entry.source) else nil
		local file, how = `art/exports/mesh/{group}/{seen.file_prefix}_model.fbx`, "made from src/assets by tools/blender/build_meshes.py"
		if pack then
			outside += 1
			seen = assert(kits[entry.source][model.id], "not in the kit report: " .. key)
			file, how = entry.file, `{seen.modules}: resized, project colours, fewer triangles, joined with project parts by tools/blender/build_kit.py`
			assert(seen.checks == "ok" and file == `art/exports/mesh/kit/{seen.file_prefix}_model.fbx`, "wrong file for " .. key)
		end
		table.insert(
			out,
			line({
				key,
				file,
				if entry then entry.source else "internal",
				if entry then entry.author else "project",
				if entry then entry.license else "original",
				if pack then sha(pack.folder .. "/SHA256SUMS") else "",
				if pack then pack.retrievedAt else "",
				how,
				"",
				if entry then entry.assetId else 0,
				if entry then entry.status else "pending",
				`{BUILDERS[group]}("{model.id}")`,
				seen.lod0,
			})
		)
	end
end
local function plain(key, file, how, entry, fallback)
	total += 1
	table.insert(out, line({ key, file, "internal", "project", "original", sha(file), "", how, "", if entry then entry.assetId else 0, if entry then entry.status else "pending", fallback, "" }))
end
local names = {}
for name in Manifest.Sounds do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	plain("sound/" .. name, Manifest.Sounds[name].file, "synthesised by tools/audio/make_sounds.py, no recordings", Manifest.Sounds[name], "caption text")
end
plain("texture/palette", "art/exports/mesh/producers/palette_512.png", "written by tools/blender/build_meshes.py", nil, "part colours")
fs.writeFile("art/licenses/asset_register.csv", table.concat(out, "\n") .. "\n")

local products = { "key,type,suggested_robux,name_ko,name_en,description_ko,description_en,dev_id,stage_id,live_id" }
for _, sku in Catalogs.Skus do
	table.insert(products, line({ sku.key, if sku.kind == "pass" then "pass" else "developer product", sku.suggested, sku.nameKo, sku.nameEn, sku.detailKo, sku.detailEn, 0, 0, 0 }))
end
fs.writeFile("docs/PRODUCTS.csv", table.concat(products, "\n") .. "\n")
local repeated, prepared, used = 0, 0, 0
for group, ids in REPEATED do
	for _, id in ids do
		local entry = Manifest.Models[NAMES[group] .. "/" .. id]
		repeated += 1
		prepared += if entry and entry.source ~= "internal" then 1 else 0
		used += if entry and entry.source ~= "internal" and Manifest.usable(entry) then 1 else 0
	end
end
print(`{total} assets registered, {outside} from outside packs; {#products - 1} products`)
print(string.format("repeated scenery from CC0 packs: %d of %d prepared (%.0f%%), %d approved and loaded", prepared, repeated, prepared / repeated * 100, used))
