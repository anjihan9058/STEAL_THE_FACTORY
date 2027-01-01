-- Every sentence the game can show exists in Korean and English, and the localization table is up to date.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Runtime = require("../harness/Runtime")

local function sources(folder, out)
	for _, name in fs.readDir(folder) do
		local path = folder .. "/" .. name
		if fs.isDir(path) then
			sources(path, out)
		elseif string.match(name, "%.luau$") then
			out[path] = fs.readFile(path)
		end
	end
	return out
end

return function(t)
	local rt = Runtime.new()
	local Text = rt:shared("LocaleText")
	local Locale = rt:shared("Locale")
	local Catalogs = rt:shared("Catalogs")
	local Config = rt:shared("Config")
	local client = sources("src/client", {})
	local server = sources("src/server", {})
	local shared = sources("src/shared", {})
	shared["src/shared/LocaleText.luau"] = nil

	-- First words of our keys; anything quoted that starts with one of them must be a key.
	local heads = {}
	for key in Text do
		heads[string.match(key, "^(%w+)%.")] = true
	end

	t.test("keys written in the code exist", function()
		local missing = {}
		for _, files in { client, server, shared } do
			for path, source in files do
				for key in string.gmatch(source, '"(%u%w+%.[%w%.]*%w)"') do
					local head = string.match(key, "^(%w+)%.")
					if heads[head] and not Text[key] and not Text[key .. "1"] then
						table.insert(missing, path .. ": " .. key)
					end
				end
				for key in string.gmatch(source, 'Locale%.t%("([%w%.]+)"[,%)]') do
					if not Text[key] and not Text[key .. "1"] then
						table.insert(missing, path .. ": " .. key)
					end
				end
			end
		end
		t.eq(table.concat(missing, "\n"), "", "missing keys")
	end)

	t.test("keys built from data exist", function()
		local missing = {}
		local function need(key)
			if not Text[key] then
				table.insert(missing, key)
			end
		end
		for _, producer in Catalogs.Producers do
			need("Tier." .. producer.tier)
			need("Family." .. rt:shared("ArenaSim").familyOf(producer.id))
			need("FamilyInfo." .. rt:shared("ArenaSim").familyOf(producer.id))
		end
		for _, name in Config.Events.Order do
			need("Event." .. name)
			need("EventInfo." .. name)
		end
		for _, cosmetic in Catalogs.Cosmetics.List do
			need("Slot." .. cosmetic.slot)
			need("SlotInfo." .. cosmetic.slot)
		end
		for _, mutation in Catalogs.Mutations do
			need("Mutation." .. mutation.id)
		end
		for stage = 1, 8 do
			need("Stage." .. stage)
		end
		for _, kind in { "regular", "rainbow", "everyone", "bossPrize", "chaos", "jackpot" } do
			need("Kind." .. kind)
		end
		for _, state in { "Sleep", "Preview", "Contest", "Recovery", "Resolve", "Delivery", "Reset", "Boss", "BossWarning", "Stopped" } do
			need("Round." .. state)
		end
		for name in rt:shared("AssetManifest").Sounds do
			need("Caption." .. name)
		end
		for _, kind in { "daily", "weekly" } do
			for goal in Config.Season[if kind == "daily" then "Daily" else "Weekly"] do
				need("Goal." .. kind .. "." .. goal)
			end
		end
		for path, source in server do
			for name in string.gmatch(source, 'source = "(%w+)"') do
				-- The kernel uses the same field name for an analytics label.
				if path ~= "src/server/Kernel.luau" then
					need("Source." .. name)
				end
			end
		end
		t.eq(table.concat(missing, "\n"), "", "missing keys")
	end)

	t.test("every refusal has its own sentence", function()
		local missing = {}
		-- Answers between server modules; players never see them.
		local internal = { already_applied = true, already_claimed = true }
		for path, source in server do
			if string.find(path, "/Persistence/", 1, true) then
				continue
			end
			for code in string.gmatch(source, 'false, "([%l_]+)"') do
				if not Text["Code." .. code] and not internal[code] then
					table.insert(missing, path .. ": " .. code)
				end
			end
			for code in string.gmatch(source, 'refuse%([^\n]-"([%l_]+)"%)') do
				if not Text["Code." .. code] and not internal[code] then
					table.insert(missing, path .. ": " .. code)
				end
			end
		end
		for code in string.gmatch(shared["src/shared/ArenaSim.luau"], 'false, "([%l_]+)"') do
			if not Text["Code." .. code] then
				table.insert(missing, "ArenaSim: " .. code)
			end
		end
		t.eq(table.concat(missing, "\n"), "", "refusals without text")
	end)

	t.test("both languages use the same values", function()
		local problems = {}
		for key, row in Text do
			if type(row[1]) ~= "string" or type(row[2]) ~= "string" or row[1] == "" or row[2] == "" then
				table.insert(problems, key .. ": empty")
			else
				local inKorean, inEnglish = {}, {}
				for name in string.gmatch(row[1], "{(%w+)}") do
					inKorean[name] = true
				end
				for name in string.gmatch(row[2], "{(%w+)}") do
					inEnglish[name] = true
				end
				for name in inKorean do
					if not inEnglish[name] and not string.match(key, "%.one$") and not string.match(key, "^Goal%.") then
						table.insert(problems, key .. ": English lacks " .. name)
					end
				end
				for name in inEnglish do
					if not inKorean[name] then
						table.insert(problems, key .. ": Korean lacks " .. name)
					end
				end
				if string.find(row[2], "[\234-\237][\128-\191][\128-\191]") and key ~= "Set.language.ko" then
					table.insert(problems, key .. ": Korean letters in the English text")
				end
			end
		end
		t.eq(table.concat(problems, "\n"), "", "text problems")
	end)

	t.test("required sentences match the design document", function()
		local required = {
			["Capture.Hold"] = { "1초 눌러 연결", "Hold 1s to connect" },
			["Capture.Remain"] = { "{s}초 더 버텨요", "Hold for {s}s" },
			["Recovery.Open"] = { "로봇이 놓친 경품을 회수하세요", "Recover the prize" },
			["Storage.Full"] = { "수령함에 안전하게 보관했어요", "Saved to inbox" },
			["Save.Pending"] = { "저장 확인 중", "Saving" },
			["Store.Unavailable"] = { "현재 구매할 수 없어요", "Purchase unavailable" },
		}
		for key, row in required do
			t.eq(Text[key][1], row[1], key)
			t.eq(Text[key][2], row[2], key)
		end
	end)

	t.test("numbers, plurals and language choice", function()
		Locale.use("en")
		t.eq(Locale.t("Storage.Bundles", { n = 1 }), "1 bundle")
		t.eq(Locale.t("Storage.Bundles", { n = 2 }), "2 bundles")
		t.eq(Locale.t("Crown.Bounty", { amount = 12345 }), "Crown bounty +12,345D")
		Locale.use("ko")
		t.eq(Locale.t("Storage.Bundles", { n = 1 }), "1묶음")
		t.eq(Locale.resolve("auto", "ko-kr"), "ko")
		t.eq(Locale.resolve("auto", "ja-jp"), "en")
		t.eq(Locale.code("made_up"), Text["Code.unknown"][1])
	end)

	t.test("the localization table is up to date", function()
		local result = process.exec("lune", { "run", "tools/build/localization", "--check" })
		t.ok(result.ok, result.stdout)
	end)
end
