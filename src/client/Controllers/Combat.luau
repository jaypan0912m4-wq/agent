--!strict
-- Shows what the server says happened: other people's shots, hits, deaths and black holes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Color = require(ReplicatedStorage.Shared.Theme).Color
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

local orbs: { [string]: () -> () } = {}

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
	FX.ball(info.position, color or Color.white, 6, 0.3)
	FX.ring(info.position, Color.white, 12, 0.4)
	FX.flash(info.position, color or Color.white, 36, 0.35)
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

-- Outlines opponents so they stand out against the dark arena; raging ones cycle through colours.
local function updateOutlines()
	local fighters = ReplicatedStorage:FindFirstChild("Fighters")
	if not fighters then
		return
	end
	for _, info in fighters:GetChildren() do
		local character: Model? = nil
		if info:GetAttribute("Bot") then
			for _, model in workspace:GetChildren() do
				if model:IsA("Model") and model:GetAttribute("FighterId") == info.Name then
					character = model
				end
			end
		else
			for _, other in Players:GetPlayers() do
				if other:GetAttribute("FighterId") == info.Name then
					character = other.Character
				end
			end
		end
		if character and info.Name ~= me() then
			local outline = character:FindFirstChild("Outline") :: Highlight?
			if not outline then
				outline = Instance.new("Highlight")
				outline.Name = "Outline"
				outline.DepthMode = Enum.HighlightDepthMode.Occluded
				outline.Parent = character
			end
			local mark = outline :: Highlight
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local raging = workspace:GetServerTimeNow() < ((info:GetAttribute("RageUntil") or 0) :: number)
			local color = if raging then Color3.fromHSV(os.clock() % 1, 1, 1) else Color.dangerOutline
			mark.Enabled = humanoid ~= nil and humanoid.Health > 0
			mark.OutlineColor = color
			mark.FillColor = color
			mark.FillTransparency = if raging then 0.35 else 0.75
		end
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
	Net.get("Projectile").OnClientEvent:Connect(function(shooter: string, from: Vector3, velocity: Vector3)
		if orbs[shooter] then
			orbs[shooter]()
		end
		orbs[shooter] = FX.orb(from + velocity.Unit * 3, velocity)
		if shooter ~= me() then
			Sounds.play("BlackHole", from)
		end
	end)
	Net.get("Hole").OnClientEvent:Connect(function(shooter: string, at: Vector3)
		if orbs[shooter] then
			orbs[shooter]()
			orbs[shooter] = nil
		end
		FX.hole(at, Config.BlackHole.pullTime)
		Sounds.play("Hole", at)
		if shooter ~= me() then
			Movement.pull(at, Config.BlackHole.pullTime)
		end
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
	task.spawn(function()
		while true do
			updateOutlines()
			task.wait(0.1)
		end
	end)
end

return Combat
