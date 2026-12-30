--!strict
-- Shows what the server says happened: other people's shots, hits, deaths and black holes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local State = require(ReplicatedStorage.Shared.State)
local FX = require(script.Parent.FX)
local Movement = require(script.Parent.Movement)
local Sounds = require(script.Parent.Sounds)
local Weapon = require(script.Parent.Weapon)

export type KillInfo = {
	victim: string,
	victimName: string,
	killer: string?,
	killerName: string?,
	weapon: string,
	position: Vector3,
	multi: number,
	streak: number,
}

local player = Players.LocalPlayer
local Combat = {}
Combat.lastHit = 0
Combat.lastHitHead = false
Combat.lastHurt = 0
Combat.onKill = nil :: ((KillInfo) -> ())?
Combat.onFrozen = nil :: ((seconds: number) -> ())?

local flying: { [number]: () -> () } = {} -- shots in the air, each with the function that removes it

local function me(): string
	return (player:GetAttribute("FighterId") or "") :: string
end

local function onShot(shooter: string, kind: string, from: Vector3, to: Vector3)
	if (to - from).Magnitude < 0.1 then
		return
	end
	local weapon = Config.Weapons[kind]
	local direction = (to - from).Unit
	local start = from + direction * 3
	if kind == "Chain" then
		FX.lightning(from, to, Config.Weapons.Thunder.color, 0.35)
		FX.ball(to, Config.Weapons.Thunder.accent, 1.5, 0.2)
		Sounds.play("Chain", to)
		return
	elseif kind == "Thunder" then
		FX.lightning(start, to, weapon.color, 0.2)
	elseif kind == "Frost" then
		FX.frost(start, to)
	elseif kind == "Dragon" then
		FX.fire(start, direction)
	elseif kind == "Rainbow" then
		FX.rainbow(start, to)
	end
	Sounds.play(kind, from)
end

local function onKill(info: KillInfo)
	local weapon = Config.Weapons[info.weapon]
	local color = if weapon then weapon.color else nil
	FX.chunks(info.position, color, 34, 42, Vector3.new(0, 18, 0))
	FX.ball(info.position, color or Color3.new(1, 1, 1), 6, 0.3)
	FX.ring(info.position, Color3.new(1, 1, 1), 12, 0.4)
	FX.flash(info.position, color or Color3.new(1, 1, 1), 36, 0.35)
	Sounds.play("Kill", info.position)
	if info.killer == me() and info.victim ~= me() then
		FX.shake(0.6 + math.min(info.multi, 5) * 0.15)
		FX.kick(6 + math.min(info.multi, 5) * 1.5)
		Sounds.streak(info.multi)
	end
	if Combat.onKill then
		Combat.onKill(info)
	end
end

function Combat.start()
	Net.get("Shot").OnClientEvent:Connect(onShot)
	Net.get("Kill").OnClientEvent:Connect(onKill)
	Net.get("Hit").OnClientEvent:Connect(function(at: Vector3, damage: number, head: boolean, dead: boolean)
		Combat.lastHit = os.clock()
		Combat.lastHitHead = head or dead
		FX.number(at, damage, head, dead)
		Sounds.play(if head then "Head" else "Hit")
	end)
	Net.get("Hurt").OnClientEvent:Connect(function(_from: Vector3, damage: number)
		Combat.lastHurt = os.clock()
		FX.shake(math.min(damage / 60, 0.9))
	end)
	-- Sent when a shot is fired, and again each time it bounces.
	Net.get("Projectile").OnClientEvent:Connect(function(id: number, kind: string, shooter: string, from: Vector3, velocity: Vector3)
		local bounced = flying[id]
		if bounced then
			bounced()
			FX.chunks(from, Config.Weapons[kind].color, 5, 20)
			Sounds.play("Bounce", from)
		else
			from += velocity.Unit * 3
			if shooter ~= me() then
				Sounds.play(kind, from)
			end
		end
		flying[id] = FX.fly(kind, from, velocity)
	end)
	Net.get("Land").OnClientEvent:Connect(function(id: number, kind: string, shooter: string, at: Vector3)
		if flying[id] then
			flying[id]()
			flying[id] = nil
		end
		local color = Config.Weapons[kind].color
		if kind == "BlackHole" then
			FX.hole(at, Config.BlackHole.pullTime)
			Sounds.play("Hole", at)
			if shooter ~= me() then
				Movement.pull(at, Config.BlackHole.pullTime)
			end
		elseif kind == "Rocket" then
			FX.explosion(at, color, Config.Rocket.radius)
			Sounds.play("Boom", at)
		else
			FX.chunks(at, color, 10, 25)
		end
	end)
	Net.get("Strike").OnClientEvent:Connect(function(at: Vector3, seconds: number)
		FX.strike(at, seconds)
		Sounds.play("Orbital", at)
		task.delay(seconds, function()
			Sounds.play("Strike", at)
		end)
	end)
	Net.get("Freeze").OnClientEvent:Connect(function(id: string, at: Vector3, seconds: number)
		Sounds.play("Freeze", at)
		if id ~= me() then
			FX.ice(at, seconds)
			return
		end
		Movement.frozenUntil = os.clock() + seconds
		FX.shake(0.6)
		if Combat.onFrozen then
			Combat.onFrozen(seconds)
		end
	end)
	-- The server drops whatever is in the air when a round starts, without a landing for each.
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if State.phase() ~= "Playing" then -- after the whistle the last shots still land
			return
		end
		for _, remove in flying do
			remove()
		end
		table.clear(flying)
	end)
	Net.get("Boom").OnClientEvent:Connect(function(at: Vector3)
		FX.explosion(at, Config.Weapons.BlackHole.color, 20)
		Sounds.play("Boom", at)
	end)

	local raging = false
	RunService.Heartbeat:Connect(function()
		local now = Weapon.raging()
		if now ~= raging then
			raging = now
			FX.setRage(now)
			FX.fovBonus = if now then 10 else 0
			if now then
				Sounds.play("Rage")
				FX.shake(1.4)
			end
		end
	end)
end

return Combat
