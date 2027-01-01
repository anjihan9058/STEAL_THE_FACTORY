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

function AssetManifest.usable(entry: Entry?): boolean
	return entry ~= nil and entry.status == "verified" and entry.assetId > 0
end

function AssetManifest.soundId(id: string): string?
	local entry = AssetManifest.Sounds[id]
	return if AssetManifest.usable(entry) then "rbxassetid://" .. tostring(entry.assetId) else nil
end

return AssetManifest
