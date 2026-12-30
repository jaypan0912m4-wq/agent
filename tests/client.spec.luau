-- What must always be true on a player's own screen. Runs the whole client: input, guns, effects, HUD.
local function game(options)
	options.newestFirst = options.seed % 2 == 0
	local w = roblox(SOURCES, options)
	w.viewport = w.Vector2.new(1280, 720)
	w.buildArena()
	w.startServer()
	w.fighters = w.module("Server.Systems.Fighters")
	w.config = w.module("Shared.Config")
	w.state = w.service("ReplicatedStorage")
	w.ann = w.join("Ann", 1)
	w.look = w.CFrame.identity
	w.camera = function()
		local head = w.ann.Character and w.ann.Character:FindFirstChild("Head")
		if head then w.workspace.CurrentCamera.CFrame = w.CFrame.new(head.CFrame.Position) * w.look end
	end
	w.startClient(w.ann)
	w.client = function(name) return w.module("Client.Controllers." .. name, "Ann") end
	w.hud = w.ann.PlayerGui.Hud
	return w
end
-- Everything drawn over the game, whichever ScreenGui it is in.
local function drawn(w)
	local all = {}
	for _, gui in w.ann.PlayerGui:GetChildren() do
		for _, entry in layout(w, gui) do table.insert(all, entry) end
	end
	return all
end
local function resize(w, x, y)
	w.viewport = w.Vector2.new(x, y)
	for _, gui in w.ann.PlayerGui:GetChildren() do w.signalOf(gui, "changed AbsoluteSize"):fire() end
end
local function clean(w) assert(#w.errors == 0, w.errors[1]) end
local function mags(f) return if f.trigger then f.trigger.ammo else f.ammo end
local function ammo(w, id)
	local weapon = w.client("Weapon")
	return if weapon.trigger then weapon.trigger.ammo[id] else weapon.ammo[id]
end
local function me(w) return w.fighters.of(w.ann) end
local function start(w)
	for _ = 1, 600 do
		if me(w) and me(w).alive and w.state:GetAttribute("Phase") == "Playing" then break end
		w.step(1 / 60)
	end
	w.run(0.5)
end
local function texts(w)
	local all = {}
	for _, entry in drawn(w) do
		if entry.seen and entry.tx and entry.item.TextTransparency < 1 then table.insert(all, entry) end
	end
	return all
end
local function find(w, words)
	for _, entry in texts(w) do if string.find(entry.item.Text, words, 1, true) then return entry end end
	return nil
end

test("the gun on screen is the gun the server has, and never promises extra bullets", function()
	for seed = 1, 4 do
		local w = game({ seed = seed, latency = 0.08 })
		w.jitter = 0.05
		w.config.Bot.sight = 0
		start(w)
		for _ = 1, 40 do
			local roll = math.random()
			if roll < 0.35 then w.press("Slot" .. math.random(8))
			elseif roll < 0.45 then w.press("Reload")
			elseif roll < 0.5 then w.press("Next")
			elseif roll < 0.55 then me(w).info:SetAttribute("Energy", 100) w.press("Rage") end
			w.hold("Fire", math.random() < 0.7)
			w.run(math.random() * 0.6)
		end
		w.hold("Fire", false)
		w.run(4)
		clean(w)
		local weapon = w.client("Weapon")
		assert(weapon.current == me(w).weapon, `holding {weapon.current}, server says {me(w).weapon}`)
		for id in w.config.Weapons do
			-- a reload the server has not booked yet still counts as full
			local server = if (if me(w).trigger then me(w).trigger.reloadDone else me(w).reloadDone)[id] > 0 then w.config.Weapons[id].mag else mags(me(w))[id]
			assert(ammo(w, id) <= server, `{id}: screen {ammo(w, id)}, server {server}`)
		end
	end
end)

test("the server takes every shot an honest player fires", function()
	for seed = 1, 4 do
		local w = game({ seed = seed, latency = 0.06 })
		w.jitter = 0.06
		w.config.Bot.sight = 0
		start(w)
		local fired = 0
		local combat = w.module("Server.Systems.Combat")
		local fire = combat.fire
		combat.fire = function(f, ...) if f == me(w) then fired += 1 end fire(f, ...) end
		local before = w.sent.Shoot or 0
		for _ = 1, 60 do
			if math.random() < 0.6 then w.press("Slot" .. math.random(8)) end
			w.hold("Fire", true)
			w.run(0.1 + math.random() * 0.6)
		end
		w.hold("Fire", false)
		w.run(1)
		clean(w)
		local sent = w.sent.Shoot - before
		assert(sent > 30 and fired == sent, `{sent} shots sent, {fired} taken`)
	end
end)

test("every shot in the air is launched once and taken away once", function()
	for seed = 1, 3 do
		local w = game({ seed = seed })
		w.config.Match.length = 4
		w.config.Bot.sight = 0
		w.config.Weapons.Saw.interval = 0.2
		local launches, shots = 0, 0
		local sounds = w.client("Sounds")
		local play = sounds.play
		sounds.play = function(name, at, ...)
			if name == "Saw" and at then launches += 1 end
			return play(name, at, ...)
		end
		local combat = w.module("Server.Systems.Combat")
		start(w)
		-- a bot fires saws right up to the whistle, so some are still bouncing when it blows
		local bot = w.fighters.get("bot1")
		w.run(8, function()
			if w.state:GetAttribute("Phase") == "Playing" and bot.root and math.random() < 0.1 then
				shots += 1
				combat.fire(bot, "Saw", bot.root.Position, w.Vector3.new(math.random() - 0.5, -0.1, math.random() - 0.5).Unit, nil, false, 1)
			end
		end)
		clean(w)
		assert(shots > 5 and launches == shots, `{shots} saws, {launches} launches heard`)
	end
end)

test("the touch buttons come back when the Roblox menu closes", function()
	local w = game({ seed = 31 })
	start(w)
	local gui, user = w.service("GuiService"), w.service("UserInputService")
	gui.MenuIsOpen = true
	w.signalOf(gui, "MenuOpened"):fire()
	user.PreferredInput = w.Enum.PreferredInput.Touch
	w.run(0.2)
	assert(not find(w, "開火"), "buttons over the menu")
	gui.MenuIsOpen = false
	w.signalOf(gui, "MenuClosed"):fire()
	w.run(0.2)
	assert(find(w, "開火"), "no fire button")
	gui.MenuIsOpen = true
	w.signalOf(gui, "MenuOpened"):fire()
	w.run(0.2)
	assert(not find(w, "開火"), "buttons over the menu")
	clean(w)
end)

test("a hint names a key the player really has", function()
	local w = game({ seed = 32 })
	start(w)
	me(w).info:SetAttribute("Energy", 100)
	w.run(0.2)
	assert(find(w, "Q"), "no hint on a keyboard")
	for _, input in { "Gamepad", "Touch" } do
		w.service("UserInputService").PreferredInput = w.Enum.PreferredInput[input]
		w.run(0.2)
		for _, entry in texts(w) do
			local text = entry.item.Text
			assert(not string.find(text, "按 Q") and not string.find(text, "Shift"), `{input} is told "{text}"`)
		end
	end
	clean(w)
end)

local SCREENS = { { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1080 }, { 1024, 768 }, { 3840, 2160 } }
local PHONES = { { 844, 390 }, { 932, 430, { left = 59, right = 59, bottom = 21 } }, { 667, 375 }, { 1180, 820 } } -- the second has a notch
-- The busiest the HUD gets: everything at once, with the longest names Roblox allows.
local LONG = string.rep("霓", 20)
local MOMENTS = {
	fighting = function(w)
		for i = 1, 6 do
			w.combat.onKill({ victim = "bot1", victimName = LONG, killer = "p1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = i, streak = i })
		end
		w.run(0.5)
	end,
	dead = function(w)
		w.combat.onKill({ victim = "p1", victimName = LONG, killer = "bot1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = 1, streak = 1 })
		me(w).humanoid.Health = 0
		w.run(1.8) -- the shout and the kill note are gone
	end,
	-- The kill that ends the match, and the player trying out the settings under the winner's name
	results = function(w)
		w.combat.onKill({ victim = "bot1", victimName = LONG, killer = "p1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = 6, streak = 6 })
		w.state:SetAttribute("Winner", LONG)
		w.state:SetAttribute("EndsAt", w.workspace:GetServerTimeNow() + 9)
		w.state:SetAttribute("Phase", "Ended")
		w.run(0.1)
		w.press("Effects")
		w.press("Effects")
		w.run(0.2)
	end,
	-- Shot at the whistle
	["dead at the end"] = function(w)
		w.combat.onKill({ victim = "p1", victimName = LONG, killer = "bot1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = 1, streak = 1 })
		me(w).humanoid.Health = 0
		w.state:SetAttribute("Winner", LONG)
		w.state:SetAttribute("EndsAt", w.workspace:GetServerTimeNow() + 9)
		w.state:SetAttribute("Phase", "Ended")
		w.run(0.3)
	end,
	-- Trading kills
	trading = function(w)
		w.combat.onKill({ victim = "bot1", victimName = LONG, killer = "p1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = 1, streak = 1 })
		w.combat.onKill({ victim = "p1", victimName = LONG, killer = "bot1", killerName = LONG, weapon = "Rainbow", position = w.Vector3.zero, multi = 1, streak = 1 })
		me(w).humanoid.Health = 0
		w.run(0.3)
	end,
}

local function crossing(boxes, where)
	for i, a in boxes do
		for j = i + 1, #boxes do
			local b = boxes[j]
			local apart = a.x + a.w <= b.x + 1 or b.x + b.w <= a.x + 1 or a.y + a.h <= b.y + 1 or b.y + b.h <= a.y + 1
			assert(apart, `"{a.name}" and "{b.name}" overlap {where}`)
		end
	end
end

for moment, prepare in MOMENTS do
	test(`no words run under other words while {moment}, on any screen`, function()
		for _, touch in { false, true } do
			for _, size in if touch then PHONES else SCREENS do
				local w = game({ seed = 33 + #moment % 2 })
				local where = `at {size[1]}x{size[2]}`
				w.notch = size[3]
				resize(w, size[1], size[2])
				w.service("UserInputService").PreferredInput = w.Enum.PreferredInput[if touch then "Touch" else "KeyboardAndMouse"]
				w.combat = w.client("Combat")
				w.config.Bot.sight = 0
				start(w)
				w.run(2)
				me(w).info:SetAttribute("Energy", 100)
				for _, f in w.fighters.all() do f.info:SetAttribute("Kills", math.random(0, 24)) end
				w.press("Slot4")
				prepare(w)
				local words, buttons = {}, {}
				for _, a in texts(w) do
					local text = a.item.Text
					assert(a.tx >= -1 and a.ty >= -1 and a.tx + a.tw <= size[1] + 1 and a.ty + a.th <= size[2] + 1, `"{text}" leaves the screen {where}`)
					table.insert(words, { x = a.tx, y = a.ty, w = a.tw, h = a.th, name = text })
				end
				crossing(words, where)
				if touch then -- what a thumb could hit by mistake, Roblox's own jump button included
					local jump = if math.min(size[1], size[2]) <= 500 then 70 else 120
					local safe = size[3] or { right = 0, bottom = 0 }
					table.insert(buttons, { x = size[1] - safe.right - (jump * 1.5 - 10), y = size[2] - safe.bottom - jump - 20, w = jump, h = jump, name = "Roblox jump" })
					for _, e in drawn(w) do
						if e.seen and e.item.ClassName == "TextButton" then
							assert(math.min(e.w, e.h) >= 43, `"{e.item.Text}" is {math.round(e.w)}x{math.round(e.h)}, too small for a thumb {where}`)
							table.insert(buttons, { x = e.x, y = e.y, w = e.w, h = e.h, name = e.item.Text })
						end
					end
					crossing(buttons, where)
				end
				clean(w)
			end
		end
	end)
end

test("the crosshair is in the true middle, notch or not", function()
	for _, notch in { false, { left = 59, right = 0, bottom = 21 } } do
		local w = game({ seed = 36 })
		w.notch = notch or nil
		resize(w, 932, 430)
		start(w)
		local dot
		for _, e in drawn(w) do if e.seen and e.item.Size.X.Offset == 3 and e.item.Size.Y.Offset == 3 then dot = e end end
		assert(dot, "no crosshair")
		assert(math.abs(dot.x + dot.w / 2 - 466) < 0.6 and math.abs(dot.y + dot.h / 2 - 215) < 0.6, `crosshair at {dot.x + dot.w / 2}, {dot.y + dot.h / 2}`)
	end
end)

test("what a key press reports is what just changed", function()
	for seed = 1, 2 do -- once with the HUD hearing the key last, once first
		local w = game({ seed = seed })
		start(w)
		for _ = 1, 4 do
			w.press("Effects")
			w.run(0.05)
			assert(find(w, "特效：" .. w.client("FX").levelName()), "the note is about the old level")
			w.press("Music")
			w.run(0.05)
			assert(find(w, "音樂：" .. if w.client("Sounds").musicOn() then "開" else "關"), "the note is about the old setting")
		end
	end
end)

test("nobody comes back to life still firing from a button that was taken away", function()
	local w = game({ seed = 37 })
	w.service("UserInputService").PreferredInput = w.Enum.PreferredInput.Touch
	start(w)
	w.hold("Fire", true)
	w.run(0.3)
	local input = w.client("Input")
	assert(input.held("Fire"))
	me(w).humanoid.Health = 0
	w.run(0.2)
	assert(not input.held("Fire"), "still firing while dead")
	w.hold("Fire", false) -- what the real action does when it is switched off
	w.run(5)
	assert(me(w).alive and not input.held("Fire"))
	w.hold("Fire", true)
	w.run(0.1)
	assert(input.held("Fire"), "the button never works again")
	clean(w)
end)

test("a gun that lost a part is replaced, and the others keep updating", function()
	local w = game({ seed = 38 })
	w.config.Bot.sight = 0
	start(w)
	local bot = w.fighters.get("bot1")
	local swap = function(id) w.fighters.equip(bot, id) w.run(0.3) return bot.character:FindFirstChild("HeldGun") end
	local gun = swap("Rocket")
	gun:GetChildren()[3].Grip:Destroy()
	swap("Saw")
	swap("Rocket")
	local now = bot.character:FindFirstChild("HeldGun")
	assert(now and now:GetAttribute("Weapon") == "Rocket" and now ~= gun, "still the broken gun")
	assert(swap("Frost"):GetAttribute("Weapon") == "Frost", "guns stopped changing")
	clean(w)
end)

test("the last body's story is not told to the next one", function()
	local w = game({ seed = 39 })
	w.config.Bot.sight = 0
	start(w)
	w.client("Combat").onKill({ victim = "p1", victimName = "Ann", killer = "bot1", killerName = "Bot", weapon = "Rocket", position = w.Vector3.zero, multi = 1, streak = 1 })
	w.run(0.05)
	assert(find(w, "轟飛"), "the news came before the body fell, and was dropped")
	me(w).humanoid.Health = 0
	w.run(1)
	local function told() return find(w, "轟飛") or find(w, "你自爆了") end
	assert(told(), "dead, and nothing says so")
	w.run(4)
	assert(me(w).alive and not told(), "alive, and still reading about it")
end)

test("getting hurt never colours the middle of the screen", function()
	local w = game({ seed = 34 })
	start(w)
	me(w).humanoid.Health = 10
	w.run(0.1)
	local red = 0
	for _, entry in drawn(w) do
		local c = entry.item.BackgroundColor3
		if entry.seen and entry.item.BackgroundTransparency < 1 and c.R > 0.9 and c.G < 0.2 and c.B < 0.3 and entry.h > 100 then
			red += 1
			local middle = entry.x < 1280 * 0.7 and entry.x + entry.w > 1280 * 0.3 and entry.y < 720 * 0.7 and entry.y + entry.h > 720 * 0.3
			assert(not middle, "red over the crosshair")
		end
	end
	assert(red == 4, red .. " red edges")
end)

test("nothing on the HUD flickers", function()
	for seed = 1, 3 do
		local w = game({ seed = seed, latency = 0.06 })
		w.jitter = 0.04
		w.config.Bot.hitChance, w.config.Bot.sight, w.config.Weapons.Thunder.damage = 0.5, 400, 20
		start(w)
		local shown, before, pressed = {}, {}, 0
		w.run(40, function()
			if w.now % 0.25 < 1 / 60 then w.hold("Fire", math.random() < 0.8) end
			local roll = math.random()
			if roll < 0.02 or w.now % 0.25 < 1 / 60 then pressed = w.now end -- what the player just did may show at once
			if roll < 0.01 then w.press("Slot" .. math.random(8)) elseif roll < 0.015 then w.press("Reload") elseif roll < 0.02 then w.press("Rage") end
			for _, item in w.ann.PlayerGui:GetDescendants() do
				local now = `{item.props.Visible}|{item.props.Text}`
				assert(w.now - pressed < 0.05 or not (before[item] == now and shown[item] ~= now), `{item.Name} went from {before[item]} to {shown[item]} and back in two frames`)
				before[item], shown[item] = shown[item], now
			end
		end)
		clean(w)
	end
end)

test("a minute of fighting leaves nothing behind", function()
	local w = game({ seed = 35 })
	w.config.Bot.hitChance = 0
	start(w)
	w.hold("Fire", true)
	local function count() return #w.workspace:GetDescendants() + #w.service("SoundService"):GetChildren() end
	w.run(30, function() if math.random() < 0.02 then w.press("Slot" .. math.random(8)) end end)
	local early = count()
	w.run(60, function()
		if math.random() < 0.02 then w.press("Slot" .. math.random(8)) end
		local busy = {} -- a used part never serves two effects at once
		for _, tween in w.tweens do
			if tween.item.ClassName == "Part" then
				assert(not busy[tween.item], "one part, two effects")
				busy[tween.item] = true
			end
		end
	end)
	clean(w)
	assert(count() < early * 1.35 + 150, `{early} instances, then {count()}`)
end)
