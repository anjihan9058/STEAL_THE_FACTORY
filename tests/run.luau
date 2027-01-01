-- Runs every spec in its own process, four at a time, and writes build/test-results.json.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local filter = process.args[1]
local specs = {}
for _, folder in { "unit", "integration" } do
	for _, file in fs.readDir("tests/" .. folder) do
		local name = string.match(file, "^(.-)%.spec%.luau$")
		if name and (not filter or string.find(folder .. "/" .. name, filter, 1, true)) then
			table.insert(specs, folder .. "/" .. name)
		end
	end
end
table.sort(specs)

local results = {}
local started = os.clock()
local nextIndex, active = 1, 0
local function worker()
	active += 1
	while nextIndex <= #specs do
		local name = specs[nextIndex]
		nextIndex += 1
		local began = os.clock()
		local result = process.exec("lune", { "run", "tests/spec", name })
		results[name] = { ok = result.ok, seconds = os.clock() - began, output = result.stdout .. result.stderr }
		print(string.format("%s %s (%.1fs)", if result.ok then "PASS" else "FAIL", name, os.clock() - began))
		if not result.ok then
			print(result.stdout .. result.stderr)
		end
	end
	active -= 1
end
for _ = 1, 4 do
	task.spawn(worker)
end
while active > 0 do
	task.wait(0.05)
end

local passed, failed, cases = 0, 0, {}
for _, name in specs do
	for line in string.gmatch(results[name].output, "[^\n]+") do
		local status, title = string.match(line, "^  (%u+)  (.+) %(")
		if status then
			table.insert(cases, { spec = name, name = title, status = status })
			if status == "PASS" then
				passed += 1
			else
				failed += 1
			end
		end
	end
	if not results[name].ok and not string.find(results[name].output, "failed") then
		failed += 1
		table.insert(cases, { spec = name, name = "(spec did not finish)", status = "FAIL" })
	end
end
if not fs.isDir("build") then
	fs.writeDir("build")
end
if not filter then
	fs.writeFile("build/test-results.json", serde.encode("json", { passed = passed, failed = failed, cases = cases }, true))
end
print(string.format("\n%d passed, %d failed, %d specs, %.1fs", passed, failed, #specs, os.clock() - started))
process.exit(if failed > 0 then 1 else 0)
