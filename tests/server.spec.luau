-- What must always be true on the server, whatever players send and however characters load.
local function game(options)
	local w = roblox(SOURCES, options)
	w.buildArena()
	w.startServer()
	w.fighters = w.module("Server.Systems.Fighters")
	w.combat = w.module("Server.Systems.Combat")
	w.config = w.module("Shared.Config")
	w.state = w.service("ReplicatedStorage")
	return w
end
local function clean(w)
	assert(#w.errors == 0, w.errors[1])
end
local function mags(f) return if f.trigger then f.trigger.ammo else f.ammo end
local function phase(w) return w.state:GetAttribute("Phase") end
local function until_(w, seconds, check)
	for _ = 1, seconds * 60 do
		if check() then return true end
		w.step(1 / 60)
	end
	return false
end
-- Puts a fighter somewhere and stops the bots, so a test controls the whole scene.
local function still(w)
	w.noPhysics = true
	w.config.Bot.sight = 0
end
local function place(w, f, x, y, z)
	f.character:PivotTo(w.CFrame.new(x, y, z))
end

test("a round goes Waiting, Playing, Ended and round again, and nothing else", function()
	local w = roblox(SOURCES, { seed = 11 })
	w.buildArena()
	local seen = {}
	w.onAttribute = function(_, name, value)
		if name == "Phase" then table.insert(seen, value) end
	end
	w.startServer()
	w.module("Shared.Config").Match.length = 20
	local ann = w.join("Ann", 1)
	w.run(70)
	w.leave(ann)
	w.run(20)
	local bob = w.join("Bob", 2)
	w.run(40)
	clean(w)
	local after = { Waiting = "Playing", Playing = "Ended", Ended = "Playing" }
	for i = 2, #seen do
		local fine = after[seen[i - 1]] == seen[i] or (seen[i - 1] == "Ended" and seen[i] == "Waiting")
		assert(fine, seen[i - 1] .. " -> " .. seen[i])
	end
	assert(#seen >= 8, "only " .. #seen .. " phases")
end)

test("an empty arena waits; whoever joins next loads one body, not two", function()
	local w = game({ seed = 12 })
	local ann = w.join("Ann", 1)
	w.run(5)
	w.leave(ann)
	w.run(15)
	assert(phase(w) == "Waiting", "an empty arena is " .. phase(w))
	local loads = 0
	w.failLoad = function() loads += 1 return false end
	w.join("Bob", 2)
	w.run(1.5)
	clean(w)
	assert(loads == 1, loads .. " bodies loaded")
end)

test("nobody stays dead: a body that fails to load is tried again", function()
	local w = game({ seed = 13 })
	local fails = 0
	w.failLoad = function() fails += 1 return fails <= 2 end
	local ann = w.join("Ann", 1)
	assert(until_(w, 12, function() local f = w.fighters.of(ann) return f and f.alive end), "still dead after 12 s")
	clean(w)
end)

for seed = 1, 6 do
	test("a full match keeps every rule, seed " .. seed, function()
		local w = game({ seed = seed, latency = 0.04 })
		w.config.Match.length = 90
		w.config.Bot.hitChance, w.config.Bot.sight, w.config.Weapons.Thunder.damage = 0.8, 400, 30 -- plenty of deaths
		local players = { w.join("Ann", 1), w.join("Bob", 2) }
		w.failLoad = function() return math.random() < 0.1 end
		local dead, kills, counted = {}, 0, 0
		w.onClient = function(player, name, info)
			if name == "Kill" and player == players[1] then
				kills += 1
				if info.killer then counted += 1 end
			end
		end
		local ids = w.config.Order
		w.run(100, function()
			for _, player in players do -- both mash every button
				local f = w.fighters.of(player)
				if not f or not f.root then continue end
				local roll = math.random()
				if roll < 0.02 then w.send(player, "Equip", ids[math.random(#ids)])
				elseif roll < 0.03 then w.send(player, "Reload", f.weapon)
				elseif roll < 0.04 then w.send(player, "Rage")
				elseif roll < 0.05 then w.send(player, "Charge")
				elseif roll < 0.6 then
					local best
					for _, o in w.fighters.all() do if o ~= f and o.alive and o.root then best = o break end end
					if best then
						local at = f.root.Position
						local way = best.root.Position - at
						if way.Magnitude > 1 then w.send(player, "Shoot", f.weapon, at, way.Unit, best.id, math.random() < 0.5) end
					end
				end
			end
			for id, f in w.fighters.all() do
				for gun, count in mags(f) do assert(count >= 0 and count <= w.config.Weapons[gun].mag, id .. " has " .. count .. " " .. gun) end
				local energy = f.info:GetAttribute("Energy")
				assert(energy >= 0 and energy <= 100, "energy " .. energy)
				if f.alive then
					dead[id] = nil
					assert(f.humanoid.Health > 0, id .. " is alive with no health")
					assert(f.character == (if f.player then f.player.Character else f.character) , id .. " fights in an old body")
				else
					dead[id] = (dead[id] or 0) + 1 / 60
					assert(dead[id] < 8, id .. " dead for 8 s in " .. phase(w))
				end
			end
		end)
		clean(w)
		assert(kills > 20, "only " .. kills .. " kills")
	end)
end

test("the champion is the top of the scoreboard, and has scored", function()
	for seed = 1, 12 do
		local w = game({ seed = seed })
		still(w)
		w.config.Match.length = 3
		w.join("Ann", 1)
		w.join("Bob", 2)
		until_(w, 5, function() return phase(w) == "Playing" end)
		w.run(1)
		local top = math.random(0, 2)
		for _, f in w.fighters.all() do f.info:SetAttribute("Kills", math.random(0, top)) end
		until_(w, 5, function() return phase(w) == "Ended" end)
		local best, most = {}, 0
		for id, f in w.fighters.all() do
			local n = f.info:GetAttribute("Kills")
			if n > most then best, most = {}, n end
			if n == most then best[id] = f end
		end
		local champion = w.state:GetAttribute("WinnerId")
		if most == 0 then
			assert(champion == "", champion .. " won without a kill")
		else
			assert(best[champion], "the champion did not lead")
			-- a person never loses a tie to a bot
			for _, f in best do assert(not f.player or w.fighters.get(champion).player, "a bot took a tie from a person") end
		end
	end
end)

test("whoever shoots gives up the spawn shield, bots too", function()
	local w = game({ seed = 21 })
	w.config.Match.spawnShield = 30
	w.join("Ann", 1)
	local fire = w.combat.fire
	local shots = 0
	w.combat.fire = function(f, ...)
		fire(f, ...)
		shots += 1
		assert(w.clock() >= f.shieldUntil, f.id .. " shot from behind a shield")
		assert(not f.character:FindFirstChildOfClass("ForceField"), f.id .. " still shows the bubble")
	end
	-- every shield but the bots' own is down, so they have somebody to shoot
	w.noPhysics = true
	w.run(12, function()
		local ann, bot = w.fighters.get("p1"), w.fighters.get("bot1")
		if ann and bot and ann.alive and bot.alive then
			ann.shieldUntil, ann.humanoid.Health = 0, 100
			place(w, ann, 0, 60, 0)
			place(w, bot, 0, 60, 20)
		end
	end)
	clean(w)
	assert(shots > 0, "nobody shot")
end)

test("garbage from a client changes nothing and breaks nothing", function()
	local w = game({ seed = 22 })
	still(w)
	local ann = w.join("Ann", 1)
	until_(w, 5, function() local f = w.fighters.of(ann) return f and f.alive end)
	w.run(2)
	local nan, inf = 0 / 0, math.huge
	local V = w.Vector3.new
	local bad = { false, true, 0, -1, nan, inf, "", "Thunder", "Nope", "__index", {}, { "Thunder" }, V(nan, 0, 0), V(inf, 0, 0), V(0, 0, 0), V(1e9, 0, 0), ann }
	for _ = 1, 4000 do
		local remote = ({ "Shoot", "Charge", "Reload", "Equip", "Rage" })[math.random(5)]
		local args = {}
		for i = 1, math.random(0, 6) do args[i] = bad[math.random(#bad)] end
		w.send(ann, remote, table.unpack(args))
		if math.random() < 0.2 then w.step(1 / 60) end
	end
	w.run(1)
	clean(w)
	local f = w.fighters.of(ann)
	assert(f.alive and w.config.Weapons[f.weapon], "weapon is now " .. tostring(f.weapon))
	for _, count in mags(f) do assert(count == count and count >= 0) end
end)

test("no client can shoot faster than its gun, however it sends", function()
	for _, id in { "Thunder", "Dragon", "Rocket", "Frost" } do
		local w = game({ seed = 23 })
		still(w)
		local ann = w.join("Ann", 1)
		until_(w, 5, function() local f = w.fighters.of(ann) return f and f.alive end)
		w.send(ann, "Equip", id)
		w.run(1)
		local f = w.fighters.of(ann)
		local gun = w.config.Weapons[id]
		local fired = 0
		local fire = w.combat.fire
		w.combat.fire = function(...) fired += 1 fire(...) end
		local seconds = 6
		w.run(seconds, function()
			mags(f)[id] = gun.mag
			for _ = 1, 5 do w.send(ann, "Shoot", id, f.root.Position, w.Vector3.new(0, 0, 1)) end
		end)
		clean(w)
		local most = 1 + (seconds + 0.15) / gun.interval
		assert(fired <= most, `{id}: {fired} shots, {most} allowed`)
		assert(fired >= seconds / gun.interval * 0.8, `{id}: only {fired} shots`)
	end
end)

test("a cheater cannot fire every gun at once by switching between shots", function()
	local w = game({ seed = 26 })
	still(w)
	local ann = w.join("Ann", 1)
	until_(w, 5, function() local f = w.fighters.of(ann) return f and f.alive end)
	w.run(2)
	local f = w.fighters.of(ann)
	local fired, last = 0, "" -- counts changes: one gun may keep firing at its own pace
	local fire = w.combat.fire
	w.combat.fire = function(g, id, ...)
		if id ~= last then fired, last = fired + 1, id end
		fire(g, id, ...)
	end
	local seconds = 3
	w.run(seconds, function()
		for _, id in w.config.Order do
			mags(f)[id] = 5
			w.send(ann, "Equip", id)
			w.send(ann, "Shoot", id, f.root.Position, w.Vector3.new(0, 0, 1))
		end
	end)
	clean(w)
	assert(fired <= 1 + (seconds + 0.15) / 0.18, fired .. " guns in " .. seconds .. " s")
	assert(fired > 5, "only " .. fired .. " guns")
end)

test("the laser needs a fresh charge after every death", function()
	local w = game({ seed = 24 })
	still(w)
	local ann = w.join("Ann", 1)
	until_(w, 5, function() local f = w.fighters.of(ann) return f and f.alive end)
	w.run(2)
	w.send(ann, "Equip", "Rainbow")
	w.send(ann, "Charge")
	w.run(0.2)
	w.fighters.of(ann).humanoid.Health = 0
	w.run(1)
	assert(not w.fighters.of(ann).alive)
	until_(w, 5, function() return w.fighters.of(ann).alive end)
	local f = w.fighters.of(ann)
	w.send(ann, "Shoot", "Rainbow", f.root.Position, w.Vector3.new(0, 0, 1))
	w.run(0.2)
	clean(w)
	assert(mags(f).Rainbow == w.config.Weapons.Rainbow.mag, "fired on the charge of a previous life")
end)

test("frozen fighters thaw at their own speed and get their immunity", function()
	local w = game({ seed = 25 })
	still(w)
	local ann = w.join("Ann", 1)
	local bob = w.join("Bob", 2)
	until_(w, 6, function() local a, b = w.fighters.of(ann), w.fighters.of(bob) return a and b and a.alive and b.alive end)
	w.run(2)
	local a, b = w.fighters.of(ann), w.fighters.of(bob)
	place(w, a, 0, 60, 0)
	place(w, b, 0, 60, 20)
	local walk = b.humanoid.WalkSpeed
	local last, freezes = -math.huge, 0
	w.onClient = function(player, name)
		if name == "Freeze" and player == ann then
			assert(w.now - last >= w.config.Frost.freeze + w.config.Frost.immunity - 0.05, "frozen again after " .. (w.now - last))
			last = w.now
			freezes += 1
		end
	end
	w.send(ann, "Equip", "Frost")
	w.run(20, function()
		b.humanoid.Health = 100
		mags(a).Frost = 40
		w.send(ann, "Shoot", "Frost", a.root.Position, w.Vector3.new(0, 0, 1), b.id)
	end)
	w.run(2)
	clean(w)
	assert(freezes >= 3, freezes .. " freezes")
	assert(b.humanoid.WalkSpeed == walk, "walks at " .. b.humanoid.WalkSpeed)
end)
