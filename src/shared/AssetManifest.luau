--!strict
-- Every outside file the game may use. 0 means "not uploaded yet": the game then uses its own procedural model
-- or stays silent with a caption. Only rows marked "verified" are ever loaded.
-- Fill in the numbers after the owner has uploaded the files listed in docs/OWNER_SETUP.md.

export type Status = "pending" | "verified" | "blocked"
export type Entry = {
	id: string,
	source: string, -- internal, or the pack the file came from
	author: string,
	license: string,
	file: string, -- what to upload
	assetId: number,
	status: Status,
	fallback: string,
}

local AssetManifest = {}

AssetManifest.Version = 1

local function sound(id: string): Entry
	return {
		id = id,
		source = "internal",
		author = "project",
		license = "original",
		file = "art/exports/audio/" .. id .. ".wav",
		assetId = 0,
		status = "pending",
		fallback = "caption",
	}
end

-- Ten original effects. tools/audio/make_sounds.py generates the files.
AssetManifest.Sounds = {
	ratchet = sound("ratchet"),
	connect = sound("connect"),
	cell = sound("cell"),
	lost = sound("lost"),
	impact = sound("impact"),
	travel = sound("travel"),
	arrive = sound("arrive"),
	coin = sound("coin"),
	warning = sound("warning"),
	recovery = sound("recovery"),
} :: { [string]: Entry }

-- Meshes that replace a procedural model. Key: "<group>/<id>", for example "producer/F57" or "landmark/Hub01".
-- A verified row also needs the imported Model at ReplicatedStorage.STFImported.<group>.<id>, with one MeshPart
-- per joint named after the joint. Anything missing falls back to the procedural model of the same id.
AssetManifest.Models = {} :: { [string]: Entry }

-- Environment models assembled from a free pack by tools/blender/build_kit.py. They wait here as "pending":
-- after the upload, put the number in assetId and change the status to "verified".
local function kit(group: string, id: string)
	AssetManifest.Models[group .. "/" .. id] = {
		id = id,
		source = "Ultimate Modular Sci-Fi Pack",
		author = "Quaternius",
		license = "CC0-1.0",
		file = "art/exports/mesh/kit/" .. id .. "_02_model.fbx",
		assetId = 0,
		status = "pending",
		fallback = "procedural",
	}
end
for _, id in { "Cover01", "Desk01", "Kiosk01", "Node1", "Node2", "Node3", "Practice01", "Shed01" } do
	kit("landmark", id)
end
for level = 1, 8 do
	kit("decor", "stage_" .. level)
end

function AssetManifest.usable(entry: Entry?): boolean
	return entry ~= nil and entry.status == "verified" and entry.assetId > 0
end

function AssetManifest.soundId(id: string): string?
	local entry = AssetManifest.Sounds[id]
	return if AssetManifest.usable(entry) then "rbxassetid://" .. tostring(entry.assetId) else nil
end

return AssetManifest
