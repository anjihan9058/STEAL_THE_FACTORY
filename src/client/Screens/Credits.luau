--!strict
-- Who made what. Every outside pack the game really loads is listed once; procedural models are our own.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AssetManifest = require(Shared.AssetManifest)
local Locale = require(Shared.Locale)
local Ui = require(script.Parent.Parent.Ui.Ui)
local Cards = require(script.Parent.Parent.Ui.Cards)
local Parts = require(script.Parent.Parts)

return function(_app: any, body: Frame, _window: any)
	local list = Ui.scroll(body, UDim2.fromScale(1, 1))
	Ui.column(list, 5)
	Cards.heading(list, 1, "STEAL THE FACTORY")
	Parts.note(list, 2, Locale.t("Credits.Own"), Ui.Theme.Text, 60)
	Cards.heading(list, 3, Locale.t("Credits.Outside"))
	local packs: { [string]: string }, names: { string } = {}, {}
	for _, row in AssetManifest.Models do
		if row.source ~= "internal" and AssetManifest.usable(row) and not packs[row.source] then
			packs[row.source] = row.author .. " · " .. row.license
			table.insert(names, row.source)
		end
	end
	table.sort(names)
	for index, name in names do
		Cards.fact(list, 10 + index, name, packs[name])
	end
	if #names == 0 then
		Parts.note(list, 4, Locale.t("Credits.None"), nil, 40)
	end
	Cards.heading(list, 200, Locale.t("Credits.Sounds"))
	Parts.note(list, 201, Locale.t("Credits.SoundsOwn"), nil, 40)
	Parts.note(list, 202, Locale.t("Credits.Roblox"), nil, 40)
	return {}
end
