--!strict
-- Rounds, scores, respawning, and topping the arena up with bots.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Fighters = require(script.Parent.Fighters)
local Combat = require(script.Parent.Combat)
local Bots = require(script.Parent.Bots)
type Fighter = Fighters.Fighter

local Match = {}
local round = 0

local function setPhase(phase: string, seconds: number)
	ReplicatedStorage:SetAttribute("EndsAt", workspace:GetServerTimeNow() + seconds)
	ReplicatedStorage:SetAttribute("Phase", phase)
end

local function spawnFighter(f: Fighter)
	local ok, problem = pcall(Fighters.spawn, f)
	if not ok then
		warn("Could not spawn", f.name, problem)
	end
end

local function balanceBots()
	local people, bots = 0, {} :: { Fighter }
	for _, f in Fighters.all() do
		if f.player then
			people += 1
		else
			table.insert(bots, f)
		end
	end
	local wanted = if people == 0 then 0 else math.max(0, Config.Match.fighters - people)
	for _ = #bots + 1, wanted do
		local bot = Bots.add()
		if ReplicatedStorage:GetAttribute("Phase") ~= "Waiting" then -- otherwise the round start spawns it
			task.spawn(spawnFighter, bot)
		end
	end
	for i = #bots, wanted + 1, -1 do
		Fighters.remove(bots[i])
	end
end

local function leader(): (Fighter?, number)
	local best: Fighter?, bestKills = nil, -1
	for _, f in Fighters.all() do
		local kills = f.info:GetAttribute("Kills") :: number
		if kills > bestKills then
			best, bestKills = f, kills
		end
	end
	return best, bestKills
end

local function onPlayer(player: Player)
	-- Someone may still be watching the loading screen; wait until they can actually play.
	local deadline = os.clock() + 60
	while player.Parent and player.Presence ~= Enum.PlayerPresence.Connected and os.clock() < deadline do
		task.wait(0.2)
	end
	if not player.Parent then
		return
	end
	local f = Fighters.add("p" .. player.UserId, player.DisplayName, player)
	player:SetAttribute("FighterId", f.id)
	balanceBots()
	if ReplicatedStorage:GetAttribute("Phase") ~= "Waiting" then -- otherwise the round start spawns them
		spawnFighter(f)
	end
end

local function playRound()
	round += 1
	Combat.clearProjectiles()
	for _, f in Fighters.all() do
		Fighters.resetScore(f)
		f.alive = false
	end
	setPhase("Playing", Config.Match.length)
	for _, f in Fighters.all() do
		task.spawn(spawnFighter, f)
	end
	local endsAt = os.clock() + Config.Match.length
	while os.clock() < endsAt and next(Fighters.all()) do
		task.wait(0.1)
		local _, kills = leader()
		if kills >= Config.Match.killsToWin then
			break
		end
	end
	local winner = leader()
	ReplicatedStorage:SetAttribute("Winner", if winner then winner.name else "")
	ReplicatedStorage:SetAttribute("WinnerId", if winner then winner.id else "")
	setPhase("Ended", Config.Match.endScreen)
	task.wait(Config.Match.endScreen)
end

function Match.start()
	setPhase("Waiting", 0)
	Combat.onKill = function(victim)
		local thisRound = round
		task.delay(Config.Match.respawn, function()
			if round == thisRound and Fighters.get(victim.id) == victim and not victim.alive then
				spawnFighter(victim)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local f = Fighters.of(player)
		if f then
			Fighters.remove(f)
			balanceBots()
		end
	end)
	task.spawn(function()
		while true do
			if next(Fighters.all()) then
				playRound()
			else
				task.wait(0.5)
			end
		end
	end)
end

return Match
