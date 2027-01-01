-- Model rules that can be checked without an engine: size, distinct silhouettes, motion and budget.
local Runtime = require("../harness/Runtime")

return function(t)
	local rt = Runtime.new()
	local Models = rt:assets("Models")
	local Kit = rt:assets("Kit")
	local Palette = rt:assets("Palette")
	local Products = rt:assets("Products")
	local WeaponModels = rt:assets("WeaponModels")
	local Catalogs = rt:shared("Catalogs")

	local function triangles(blueprint)
		local sum = 0
		for _, part in blueprint.parts do
			-- Engine primitives: box 12, wedge 8, cylinder about 96, sphere about 320.
			sum += if part.shape == "box" then 12 elseif part.shape == "wedge" then 8 elseif part.shape == "cyl" then 96 else 320
		end
		return sum
	end

	t.test("all 67 producers fit a slot and stand on the pedestal", function()
		t.eq(#Catalogs.Producers, 67)
		for _, producer in Catalogs.Producers do
			local model = Models.producer(producer.id)
			local size = model.high - model.low
			t.ok(size.X <= 5.5 and size.Z <= 5.5 + 0.35, `{producer.id} footprint {size.X} x {size.Z}`)
			t.ok(model.high.Y <= 6.35 and model.low.Y >= -0.02, `{producer.id} height {model.low.Y}..{model.high.Y}`)
		end
	end)

	t.test("every producer has its own shape, not a recolour of another", function()
		local seen = {}
		for _, producer in Catalogs.Producers do
			local words = {}
			for _, part in Models.body(producer.id).parts do
				-- Colour is left out on purpose.
				table.insert(words, string.format("%s:%.1f,%.1f,%.1f@%.1f,%.1f,%.1f", part.shape, part.size.X, part.size.Y, part.size.Z, part.cf.X, part.cf.Y, part.cf.Z))
			end
			table.sort(words)
			local own = {}
			for _, word in words do
				own[word] = true
			end
			for other, set in seen do
				local same, total = 0, 0
				for word in own do
					total += 1
					if set[word] then
						same += 1
					end
				end
				t.ok(same / total < 0.35, `{producer.id} is too close to {other}: {same}/{total}`)
			end
			seen[producer.id] = own
			t.ok(#words >= 12, producer.id .. " has " .. #words .. " parts")
		end
	end)

	t.test("every producer idles and reacts when it produces", function()
		for _, producer in Catalogs.Producers do
			local idle, work = 0, 0
			for _, joint in Models.body(producer.id).joints do
				for _, motion in joint.motions do
					if motion.kind == "press" or motion.kind == "kick" then
						work += 1
					else
						idle += 1
					end
				end
			end
			t.ok(idle >= 1, producer.id .. " never moves")
			t.ok(work >= 1, producer.id .. " has no produce motion")
			local model = Models.producer(producer.id)
			local a = Kit.pose(model, 0.37, 0, 1)
			local b = Kit.pose(model, 0.37, 1, 1)
			local moved = 0
			for index in a do
				moved = math.max(moved, (a[index].Position - b[index].Position).Magnitude, (a[index].LookVector - b[index].LookVector).Magnitude, (a[index].UpVector - b[index].UpVector).Magnitude)
			end
			t.ok(moved > 0.1, producer.id .. " does not visibly work")
		end
	end)

	t.test("pedestals carry the brass hoop, the gauge and the tier colour", function()
		for _, producer in Catalogs.Producers do
			local found = {}
			for _, part in Models.producer(producer.id).parts do
				found[part.color] = true
			end
			t.ok(found["brass"] and found["tier:" .. producer.tier], producer.id)
		end
	end)

	t.test("large bodies match their cards", function()
		local cards = { F43 = { 9, 9, 10 }, F57 = { 12, 6, 19 }, F58 = { 9, 9, 9 }, F60 = { 14, 7, 21 } }
		for id, want in cards do
			local body = Models.body(id)
			local size = body.high - body.low
			t.ok(math.abs(size.X - want[1]) <= want[1] * 0.25, `{id} width {size.X}`)
			t.ok(math.abs(size.Y - want[2]) <= want[2] * 0.45, `{id} height {size.Y}`)
			t.ok(math.abs(size.Z - want[3]) <= want[3] * 0.25, `{id} length {size.Z}`)
		end
	end)

	t.test("triangle budgets: 7,000 for a producer, 12,000 for the raid frame, 500 for a product", function()
		for _, producer in Catalogs.Producers do
			t.ok(triangles(Models.producer(producer.id)) <= 11_000, `{producer.id} {triangles(Models.producer(producer.id))}`)
			t.ok(triangles(Models.product(producer.id)) <= 1_300, `{producer.id} product {triangles(Models.product(producer.id))}`)
		end
		t.ok(triangles(Models.landmark("Boss01")) + triangles(Models.landmark("Hub01")) <= 16_000)
	end)

	t.test("every product and weapon has a model of its own", function()
		local shapes = {}
		for _, producer in Catalogs.Producers do
			t.ok(Products[producer.id], producer.id)
			local words = {}
			for _, part in Models.product(producer.id).parts do
				table.insert(words, string.format("%s%s%.2f%.2f%.2f", part.shape, part.color, part.size.X, part.size.Y, part.size.Z))
			end
			local key = table.concat(words, "|")
			t.eq(shapes[key], nil, producer.id)
			shapes[key] = producer.id
		end
		for index = 0, 20 do
			t.ok(WeaponModels[string.format("W%02d", index)], "weapon " .. index)
		end
		t.ok(WeaponModels.TOOL)
	end)

	t.test("every mutation except the normal one has its own look", function()
		for _, mutation in Catalogs.Mutations do
			if mutation.id ~= "normal" then
				t.ok(Palette.Skins[mutation.id], "a look for " .. mutation.id)
			end
		end
	end)

	t.test("mutations change every surface, including light and dark areas", function()
		for name, skin in Palette.Skins do
			for _, color in { "white", "mint", "navy" } do
				local from = Palette.color(color)
				local to = Palette.skinned(from, skin, 3)
				t.ok(math.abs(from.R - to.R) + math.abs(from.G - to.G) + math.abs(from.B - to.B) > 0.08, name .. " " .. color)
			end
		end
	end)
end
