--!strict
-- Korean and English text. LocaleText is the single source; tools/build/localization.luau writes the same rows to
-- src/localization/STF.csv, which Rojo turns into the LocalizationTable of the place.

local LocaleText = require(script.Parent.LocaleText)
local Format = require(script.Parent.Format)

local Locale = {}

Locale.Language = "ko"
Locale.Missing = {} :: { [string]: boolean }

-- "auto" follows the device language: Korean for ko-*, English for everything else.
function Locale.resolve(setting: string?, device: string?): string
	if setting == "ko" or setting == "en" then
		return setting
	end
	return if string.sub(string.lower(device or "ko"), 1, 2) == "ko" then "ko" else "en"
end

function Locale.use(language: string)
	Locale.Language = if language == "en" then "en" else "ko"
end

function Locale.has(key: string): boolean
	return LocaleText[key] ~= nil
end

function Locale.pick(korean: string, english: string): string
	return if Locale.Language == "en" then english else korean
end

-- Numbers in `args` are grouped automatically. English counts use "<key>.one" when n is exactly 1.
function Locale.t(key: string, args: { [string]: any }?): string
	local row = LocaleText[key]
	if args and args.n == 1 and Locale.Language == "en" and LocaleText[key .. ".one"] then
		row = LocaleText[key .. ".one"]
	end
	if not row then
		Locale.Missing[key] = true
		return key
	end
	local text = if Locale.Language == "en" then row[2] else row[1]
	if args then
		text = string.gsub(text, "{(%w+)}", function(name: string): string
			local value = args[name]
			if type(value) == "number" and value == math.floor(value) then
				return Format.group(value)
			end
			return if value == nil then "" else tostring(value)
		end)
	end
	return text
end

-- Sentence for a refusal code from the server.
function Locale.code(code: string?): string
	local key = "Code." .. (code or "unknown")
	return if LocaleText[key] then Locale.t(key) else Locale.t("Code.unknown")
end

return Locale
