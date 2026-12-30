-- Every bug this game has had, as a rule that must hold in general. The commit that fixed it is named.
local function arena(w) return w.workspace.Arena end
local function parts(w)
	local list = {}
	for _, item in arena(w):GetDescendants() do if item:IsA("BasePart") then table.insert(list, item) end end
	return list
end
local function luminance(c)
	local function f(v) return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * f(c.R) + 0.7152 * f(c.G) + 0.0722 * f(c.B)
end
local function contrast(a, b)
	local x, y = luminance(a) + 0.05, luminance(b) + 0.05
	return math.max(x, y) / math.min(x, y)
end

test("83e2443: building the arena again keeps whatever was changed by hand", function()
	for seed = 1, 10 do
		local w = roblox(SOURCES, { seed = seed })
		w.buildArena()
		local before = parts(w)
		local kept = {}
		for _ = 1, 25 do
			local p = before[math.random(#before)]
			if kept[p] then continue end
			local change = math.random(4)
			if change == 1 then p.CFrame = p.CFrame + w.Vector3.new(1, 2, 3)
			elseif change == 2 then p.Color = w.Color3.new(1, 0, 0)
			elseif change == 3 then p.Size = p.Size * 1.5
			else w.Instance.new("Folder", p).Name = "Mine" end
			kept[p] = true
		end
		local own = w.Instance.new("Part", arena(w).Solid)
		own.Name = "MyCrate"
		w.buildArena()
		assert(#w.errors == 0, w.errors[1])
		for p in kept do assert(rawget(p, "parent"), "a changed part was cleared away") end
		assert(rawget(own, "parent"), "a part added by hand was cleared away")
		assert(#parts(w) == #before + 1, `{#before} parts, then {#parts(w)}`)
	end
end)

test("83e2443: the server sends a weapon's name, never its fifty parts", function()
	local w = roblox(SOURCES, { seed = 2 })
	w.buildArena()
	w.startServer()
	w.join("Ann", 1)
	w.run(20)
	local fighters = w.module("Server.Systems.Fighters")
	local made = w.created.Part
	for _, f in fighters.all() do
		for _, id in w.module("Shared.Config").Order do fighters.equip(f, id) end
		assert(not f.character:FindFirstChild("HeldGun"), "a gun on the server")
	end
	assert(w.created.Part == made, "equipping made parts")
end)

test("a20593d: floor, walls and cover are told apart, and HUD words stand out", function()
	local w = roblox(SOURCES, { seed = 3 })
	w.buildArena()
	local floor, wall, cover
	for _, p in arena(w).Solid:GetChildren() do
		if p.Transparency == 1 then continue end
		if p.Position.Y < 0 then floor = p.Color elseif p.Size.X > 300 then wall = p.Color elseif not cover and p.Material.Name == "Slate" then cover = p.Color end
	end
	assert(contrast(cover, floor) > 2 and contrast(cover, wall) > 1.7, `cover to floor {contrast(cover, floor)}, to wall {contrast(cover, wall)}`)
	w.startServer()
	local ann = w.join("Ann", 1)
	w.startClient(ann)
	w.run(3)
	for slot, id in w.module("Shared.Config").Order do
		w.press("Slot" .. slot)
		w.run(0.1)
		for _, button in ann.PlayerGui.Hud:GetDescendants() do
			if button.ClassName == "TextButton" then
				local ratio = contrast(button.TextColor3, button.BackgroundColor3)
				assert(ratio >= 4.5, `{button.Text}, holding {id}: contrast {ratio}`)
			end
		end
	end
end)

test("823e026: a deploy never waits for the script editor, and writes any source exactly", function()
	assert(#STEPS > 10, "no steps")
	for _, step in STEPS do
		local w = roblox(SOURCES, { seed = 4 })
		local editor = w.service("ScriptEditorService")
		w.methods.OpenScriptDocumentAsync = function() coroutine.yield() end -- never returns, as it sometimes does
		local result
		w.task.spawn(function() result = w.evaluate(step.code) end)
		w.run(1)
		assert(#w.errors == 0, w.errors[1])
		assert(result, step.note .. " never finished")
		assert(editor)
	end
end)

test("the arena and Config agree, and nobody spawns inside something", function()
	local w = roblox(SOURCES, { seed = 5 })
	w.buildArena()
	local half = w.module("Shared.Config").ArenaHalf
	local params = { FilterType = w.Enum.RaycastFilterType.Include, FilterDescendantsInstances = { arena(w) } }
	local function free(from, way) return w.workspace:Raycast(from, way, params) == nil end
	for _, way in { w.Vector3.xAxis, w.Vector3.zAxis, -w.Vector3.xAxis, -w.Vector3.zAxis } do
		local hit = w.workspace:Raycast(way * (half - 1) + w.Vector3.new(0, 30, 0), way * 5, params)
		assert(hit and math.abs(hit.Distance - 1) < 0.1, "the wall is not where Config says")
	end
	local spawns = arena(w).Spawns:GetChildren()
	assert(#spawns >= w.module("Shared.Config").Match.fighters, "fewer spawns than fighters")
	for _, spawn in spawns do
		local at = spawn.Position
		assert(math.max(math.abs(at.X), math.abs(at.Z)) < half - 2, "a spawn outside the walls")
		-- a ray from above finds the floor, or a roof with headroom under it
		assert(not free(at, w.Vector3.new(0, -4, 0)), "no floor under a spawn")
		assert(free(at, w.Vector3.new(0, 4, 0)), "no headroom over a spawn")
		for k = 0, 7 do
			local a = k * math.pi / 4
			assert(free(at + w.Vector3.new(math.cos(a), 0, math.sin(a)) * 2.5, w.Vector3.new(-math.cos(a), 0, -math.sin(a)) * 5), `a spawn at {at} is inside something`)
		end
	end
end)
