--!strict
-- What the server says about the round and about each fighter, read the same way on both sides.
--   Round:  Waiting -> Playing -> Ended -> Playing, or back to Waiting once everybody has left
--   Rage:   calm (Energy below full) -> ready (full) -> raging (until RageUntil) -> calm; dying ends it early
-- The round lives in attributes on ReplicatedStorage, a fighter in attributes on ReplicatedStorage.Fighters.<id>.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Config)

export type Phase = "Waiting" | "Playing" | "Ended"

local State = {}

function State.phase(): Phase
	return (ReplicatedStorage:GetAttribute("Phase") or "Waiting") :: Phase
end

-- Server only.
function State.enter(phase: Phase, seconds: number)
	ReplicatedStorage:SetAttribute("EndsAt", workspace:GetServerTimeNow() + seconds)
	ReplicatedStorage:SetAttribute("Phase", phase)
end

-- Seconds until this phase ends.
function State.left(): number
	return math.max(0, ((ReplicatedStorage:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow())
end

function State.number(info: Instance, name: string): number
	return (info:GetAttribute(name) or 0) :: number
end

-- Seconds of rage left; 0 when calm.
function State.rage(info: Instance?): number
	return if info then math.max(0, State.number(info, "RageUntil") - workspace:GetServerTimeNow()) else 0
end

function State.canRage(info: Instance?): boolean
	return info ~= nil and State.number(info, "Energy") >= Config.Rage.full
end

-- Scoreboard order, which is also who wins: kills, then fewer deaths, then people before bots.
function State.ahead(a: Instance, b: Instance): boolean
	local killsA, killsB = State.number(a, "Kills"), State.number(b, "Kills")
	if killsA ~= killsB then
		return killsA > killsB
	end
	local deathsA, deathsB = State.number(a, "Deaths"), State.number(b, "Deaths")
	if deathsA ~= deathsB then
		return deathsA < deathsB
	end
	local botA, botB = a:GetAttribute("Bot") == true, b:GetAttribute("Bot") == true
	if botA ~= botB then
		return botB
	end
	return a.Name < b.Name
end

return State
