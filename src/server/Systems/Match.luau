--!strict
-- Rounds, scores, respawning, and topping the arena up with bots.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local State = require(ReplicatedStorage.Shared.State)
local Fighters = require(script.Parent.Fighters)
local Combat = require(script.Parent.Combat)
local Bots = require(script.Parent.Bots)
type Fighter = Fighters.Fighter

local Match = {}
local round = 0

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
		if State.phase() ~= "Waiting" then -- otherwise the round start brings it in
			task.spawn(Fighters.enter, bot)
		end
	end
	for i = #bots, wanted + 1, -1 do
		Fighters.remove(bots[i])
	end
end

-- The top of the scoreboard; nobody until somebody has scored.
local function leader(): (Fighter?, number)
	local best: Fighter? = nil
	for _, f in Fighters.all() do
		if not best or State.ahead(f.info, best.info) then
			best = f
		end
	end
	local kills = if best then State.number(best.info, "Kills") else 0
	return if kills > 0 then best else nil, kills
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
	if State.phase() ~= "Waiting" then -- otherwise the round start brings them in
		Fighters.enter(f)
	end
end

local function playRound()
	round += 1
	Combat.clearProjectiles()
	for _, f in Fighters.all() do
		Fighters.resetScore(f)
		f.alive = false
	end
	State.enter("Playing", Config.Match.length)
	for _, f in Fighters.all() do
		task.spawn(Fighters.enter, f)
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
	State.enter("Ended", Config.Match.endScreen)
	task.wait(Config.Match.endScreen)
end

function Match.start()
	Combat.onKill = function(victim)
		local thisRound = round
		task.delay(Config.Match.respawn, function()
			if round == thisRound then
				Fighters.enter(victim)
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
			State.enter("Waiting", 0)
			while not next(Fighters.all()) do
				task.wait(0.5)
			end
			while next(Fighters.all()) do
				playRound()
			end
		end
	end)
end

return Match
