-- Everything that has to pass before a build is handed over, on Windows, macOS and Linux:
--   lune run tools/build/check          all checks and both place files
--   lune run tools/build/check save     the same, and keeps the log in docs/logs
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")

local DEFINITIONS = ".cache/globalTypes.d.luau"
local SOURCE = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau"

for _, folder in { "build", ".cache" } do
	if not fs.isDir(folder) then
		fs.writeDir(folder)
	end
end

local function run(program, args)
	local ok, result = pcall(process.exec, program, args)
	if not ok then
		return false, program .. " could not start. Install the versions in rokit.toml.\n" .. tostring(result)
	end
	return result.ok, result.stdout .. result.stderr
end

local function types()
	if not fs.isFile(DEFINITIONS) then
		-- curl trusts the certificates of this computer, which office networks often need.
		run("curl", { "-sfL", SOURCE, "-o", DEFINITIONS })
	end
	if not fs.isFile(DEFINITIONS) then
		local net = require("@lune/net")
		local ok, answer = pcall(net.request, SOURCE)
		if not ok or not answer.ok then
			return false, "could not download the Roblox type definitions: " .. tostring(if ok then answer.statusMessage else answer)
		end
		fs.writeFile(DEFINITIONS, answer.body)
	end
	for _, pair in { { "default.project.json", "src" }, { "studio-tests.project.json", "tests/studio" } } do
		local map = "build/sourcemap-" .. string.gsub(pair[2], "/", "-") .. ".json"
		local ok, text = run("rojo", { "sourcemap", pair[1], "-o", map })
		if not ok then
			return false, text
		end
		ok, text = run("luau-lsp", { "analyze", "--platform=roblox", "--sourcemap=" .. map, "--definitions=@roblox=" .. DEFINITIONS, "--base-luaurc=.luaurc", pair[2] })
		if not ok then
			return false, text
		end
	end
	return true, "strict, no problems"
end

local function build(project, out)
	return function()
		local ok, text = run("rojo", { "build", project, "-o", out })
		if not ok then
			return false, text
		end
		return true, string.format("%s, %d KB", out, math.floor(#fs.readFile(out) / 1024))
	end
end

local function last(text)
	local line = ""
	for found in string.gmatch(text, "[^\r\n]+") do
		line = if string.match(found, "%S") then found else line
	end
	return line
end

local steps = {
	{ "types", types },
	{ "lint", function()
		local ok, text = run("selene", { "src", "tests", "tools" })
		return ok, if ok then "0 errors, 0 warnings" else text
	end },
	{ "format", function()
		local ok, text = run("stylua", { "--check", "src", "tests", "tools" })
		return ok, if ok then "clean" else text
	end },
	{ "place", build("default.project.json", "StealTheFactory.rbxlx") },
	{ "studio checks place", build("studio-tests.project.json", "build/StealTheFactoryChecks.rbxlx") },
	{ "tests", function()
		local ok, text = run("lune", { "run", "tests/run" })
		return ok, if ok then last(text) else text
	end },
}

local began, lines, failed, open = os.clock(), {}, 0, #steps
for index, step in steps do
	task.spawn(function()
		local at = os.clock()
		local ok, text = step[2]()
		failed += if ok then 0 else 1
		lines[index] = string.format("%s  %-20s %s (%.1f s)", if ok then "PASS" else "FAIL", step[1], if ok then text else "\n" .. text, os.clock() - at)
		print(lines[index])
		open -= 1
	end)
end
while open > 0 do
	task.wait(0.05)
end
local summary = string.format("%d of %d steps passed in %.1f s", #steps - failed, #steps, os.clock() - began)
print(summary)
if process.args[1] == "save" then
	if not fs.isDir("docs/logs") then
		fs.writeDir("docs/logs")
	end
	local versions = {}
	for _, tool in { "rojo", "lune", "luau-lsp", "selene", "stylua" } do
		local _, text = run(tool, { "--version" })
		table.insert(versions, tool .. " " .. (string.match(text, "%d+%.%d+%.%d+") or "?"))
	end
	fs.writeFile("docs/logs/check.txt", table.concat({
		"Real output of: lune run tools/build/check save",
		"System: " .. process.os .. " " .. process.arch .. ", " .. table.concat(versions, ", "),
		"",
		table.concat(lines, "\n"),
		summary,
		"",
	}, "\n"))
end
process.exit(if failed == 0 then 0 else 1)
