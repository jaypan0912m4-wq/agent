--!strict
-- Checks src/shared/States.luau without Roblox Studio: lune run tests/states
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

-- Just enough of Roblox for Config and States to load.
local warnings: { string } = {}
local attributes: { [string]: any } = {}
local shared: { [string]: any } = {}
local replicated = {
	Shared = { Config = "Config", States = "States" },
	GetAttribute = function(_, name: string)
		return attributes[name]
	end,
}
local function load(name: string): any
	if not shared[name] then
		shared[name] = luau.load(fs.readFile(`src/shared/{name}.luau`), {
			debugName = name,
			environment = {
				Color3 = roblox.Color3,
				require = load,
				warn = function(message: string)
					table.insert(warnings, message)
				end,
				game = {
					GetService = function()
						return replicated
					end,
				},
			},
		})()
	end
	return shared[name]
end
local States, Config = load("States"), load("Config")

local failed, passed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL  {name}\n      {problem}`)
	end
end
local function same(got: any, want: any, what: string?)
	local close = type(got) == "number" and type(want) == "number" and math.abs(got - want) < 1e-9
	if got ~= want and not close then
		error(`{what or "value"}: got {got}, want {want}`, 2)
	end
end

-- Moves that are stored ------------------------------------------------------

test("every state that can be entered is itself on the list", function()
	for _, list in { States.Phase, States.Life } do
		for from, nexts in list do
			for _, to in nexts do
				assert(list[to], `{from} leads to {to}, which is not a state`)
			end
		end
	end
end)

test("a move on the list is allowed quietly", function()
	table.clear(warnings)
	same(States.allow("Ann", States.Life, "Out", "Spawning"), true)
	same(#warnings, 0, "warnings")
end)

test("a move off the list is refused, and says who, from where and to where", function()
	table.clear(warnings)
	same(States.allow("Ann", States.Life, "Spawning", "Spawning"), false, "two bodies at once")
	same(States.allow("Ann", States.Life, "Gone", "Alive"), false, "back from the dead")
	same(States.allow("Match", States.Phase, "Waiting", "Ended"), false, "a result without a round")
	same(#warnings, 3, "warnings")
	assert(string.find(warnings[1], "Ann cannot go from Spawning to Spawning", 1, true), warnings[1])
end)

test("the phase is Waiting until the server says otherwise", function()
	attributes.Phase = nil
	same(States.phase(), "Waiting")
	attributes.Phase = "Playing"
	same(States.phase(), "Playing")
end)

-- Guns -----------------------------------------------------------------------

test("a gun goes Loaded, Cooling, Loaded ... Empty, Reloading, Loaded", function()
	local gun, now = States.newGun("Dragon"), 100
	local spec = Config.Weapons.Dragon
	for shot = 1, spec.mag do
		same(States.gun(gun, now, false), "Loaded", `before shot {shot}`)
		States.fire(gun, "Dragon", now, false)
		same(States.gun(gun, now, false), "Cooling", `after shot {shot}`)
		now += spec.interval
	end
	same(States.gun(gun, now, false), "Empty")
	same(States.startReload(gun, "Dragon", now), true, "reload starts")
	same(States.gun(gun, now, false), "Reloading")
	same(States.startReload(gun, "Dragon", now), false, "a second reload")
	same(States.finishReload(gun, "Dragon", now + spec.reload - 0.01), false, "finished early")
	same(States.finishReload(gun, "Dragon", now + spec.reload), true, "finished on time")
	same(States.finishReload(gun, "Dragon", now + spec.reload), false, "finished twice")
	same(States.gun(gun, now + spec.reload, false), "Loaded")
	same(gun.ammo, spec.mag, "ammo")
end)

test("a full gun has nothing to reload", function()
	same(States.startReload(States.newGun("Saw"), "Saw", 100), false)
end)

test("reloading shows even while the last shot is still cooling", function()
	local gun = States.newGun("Orbital")
	States.fire(gun, "Orbital", 100, false)
	States.startReload(gun, "Orbital", 100)
	same(States.gun(gun, 100, false), "Reloading")
end)

test("raging spends no ammo, fires faster, and an empty gun still shoots", function()
	local gun = States.newGun("Rocket")
	gun.ammo = 0
	same(States.gun(gun, 100, true), "Loaded")
	States.fire(gun, "Rocket", 100, true)
	same(gun.ammo, 0, "ammo")
	same(gun.coolsAt, 100 + Config.Weapons.Rocket.interval / Config.Rage.fireRate, "coolsAt")
end)

test("shots that arrive early cannot beat the long-run rate", function()
	local gun = States.newGun("Rocket")
	States.fire(gun, "Rocket", 100, false)
	States.fire(gun, "Rocket", 100.75, false) -- 0.1 early
	same(gun.coolsAt, 100 + 2 * Config.Weapons.Rocket.interval, "coolsAt")
end)

test("a refill ends a reload", function()
	local gun = States.newGun("Frost")
	gun.ammo = 3
	States.startReload(gun, "Frost", 100)
	States.refill(gun, "Frost")
	same(States.gun(gun, 100, false), "Loaded")
	same(gun.ammo, Config.Weapons.Frost.mag, "ammo")
end)

test("the laser charges from 0 to 1, twice as fast while raging", function()
	local needed = Config.Rainbow.charge
	same(States.charge(nil, 100, false), 0, "not charging")
	same(States.charge(100, 100, false), 0, "just started")
	same(States.charge(100, 100 + needed / 2, false), 0.5, "half way")
	same(States.charge(100, 100 + needed / 2, true), 1, "half the time, raging")
	same(States.charge(100, 100 + needed * 3, false), 1, "held on")
end)

-- Rage -----------------------------------------------------------------------

local function info(energy: number?, untilTime: number?): any
	local values: { [string]: any } = { Energy = energy, RageUntil = untilTime }
	return {
		GetAttribute = function(_, name: string)
			return values[name]
		end,
	}
end

test("rage goes Building, Full, Raging, and says how full the bar is", function()
	local function check(entry: any, state: string, power: number)
		local gotState, gotPower = States.rage(entry, 1000)
		same(gotState, state)
		same(gotPower, power, "bar")
	end
	check(nil, "Building", 0)
	check(info(nil, nil), "Building", 0)
	check(info(Config.Rage.full / 2, 0), "Building", 0.5)
	check(info(Config.Rage.full, 0), "Full", 1)
	check(info(0, 1000 + Config.Rage.duration / 2), "Raging", 0.5)
	check(info(0, 1000), "Building", 0) -- over the moment the time is up
end)

-- Frost ----------------------------------------------------------------------

test("shards in a row freeze, then nothing sticks until the immunity is over", function()
	local ice, chill, now = Config.Frost, States.newChill(), 100
	same(States.chill(chill, now), "Warm")
	for shard = 1, ice.shards - 1 do
		same(States.addShard(chill, now), false, `shard {shard}`)
		same(States.chill(chill, now), "Chilled")
		now += 0.1
	end
	same(States.addShard(chill, now), true, "the last shard")
	same(States.chill(chill, now), "Frozen")
	same(States.addShard(chill, now), false, "a shard while frozen")
	now += ice.freeze + 0.01
	same(States.chill(chill, now), "Immune")
	same(States.addShard(chill, now), false, "a shard while immune")
	same(chill.shards, 0, "shards kept")
	now += ice.immunity
	same(States.chill(chill, now), "Warm")
end)

test("a gap between shards starts the count again", function()
	local chill = States.newChill()
	States.addShard(chill, 100)
	States.addShard(chill, 100.1)
	same(States.chill(chill, 100.1 + Config.Frost.fadeAfter + 0.01), "Warm")
	States.addShard(chill, 100.1 + Config.Frost.fadeAfter + 0.01)
	same(chill.shards, 1, "shards")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
