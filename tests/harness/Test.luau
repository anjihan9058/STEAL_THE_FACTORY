-- Small test registry. A spec returns function(t) and calls t.test(name, body).
local Test = {}

function Test.collector()
	local t = { list = {} }
	function t.test(name, body)
		table.insert(t.list, { name = name, body = body })
	end
	function t.eq(actual, expected, label)
		if actual ~= expected then
			error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
		end
	end
	function t.ok(value, label)
		if not value then
			error((label or "condition") .. " was not true", 2)
		end
		return value
	end
	function t.no(value, label)
		if value then
			error((label or "condition") .. " should be false but was " .. tostring(value), 2)
		end
	end
	function t.near(actual, expected, tolerance, label)
		if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
			error(string.format("%s: expected %s ± %s, got %s", label or "value", tostring(expected), tostring(tolerance), tostring(actual)), 2)
		end
	end
	function t.code(answer, code, label)
		if answer.ok or answer.code ~= code then
			error(string.format("%s: expected refusal %s, got ok=%s code=%s", label or "answer", code, tostring(answer.ok), tostring(answer.code)), 2)
		end
	end
	function t.good(answer, label)
		if not answer.ok then
			error(string.format("%s: expected success, got %s", label or "answer", tostring(answer.code)), 2)
		end
		return answer
	end
	return t
end

function Test.run(name, spec)
	local t = Test.collector()
	spec(t)
	local passed, failed = 0, {}
	for _, case in t.list do
		local started = os.clock()
		local ok, problem = xpcall(case.body, function(message)
			return tostring(message) .. "\n" .. debug.traceback()
		end)
		local took = os.clock() - started
		if ok then
			passed += 1
			print(string.format("  PASS  %s (%.2fs)", case.name, took))
		else
			table.insert(failed, { name = case.name, problem = problem })
			print(string.format("  FAIL  %s (%.2fs)\n        %s", case.name, took, problem))
		end
	end
	print(string.format("%s: %d passed, %d failed", name, passed, #failed))
	return passed, failed
end

return Test
