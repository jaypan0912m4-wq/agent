--!strict
-- Simple opponents that keep the arena busy when few people are online.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local States = require(ReplicatedStorage.Shared.States)
local Fighters = require(script.Parent.Fighters)
local Combat = require(script.Parent.Combat)
type Fighter = Fighters.Fighter

local RUN = "rbxassetid://913376220"
local NAMES = { "霓虹貓", "電光俠", "爆爆", "小黑洞", "彩虹哥", "雷霆", "星塵", "鐵鎚" }
local THINK = 0.15
local REACH = Config.ArenaHalf - 6
local UP_CLOSE = { "Dragon", "Dragon", "Saw" }
local FAR_AWAY = { "BlackHole", "Rainbow", "Rocket", "Rocket", "Orbital", "Saw" }

-- What a bot is up to. Roaming: nobody in sight. Aiming: sees somebody, but has only just noticed them or is still
-- settling after a big shot. Fighting: shoots every time it thinks.
type Mood = "Roaming" | "Aiming" | "Fighting"
local function mood(target: Fighter?, shootsFrom: number, now: number): Mood
	if not target or not target.root then
		return "Roaming"
	end
	return if now < shootsFrom then "Aiming" else "Fighting"
end

local Bots = {}
local count = 0

local function findTarget(f: Fighter): Fighter?
	local root = f.root :: BasePart
	local best: Fighter?, bestGap = nil, Config.Bot.sight
	for _, other in Fighters.all() do
		if other ~= f and other.life == "Alive" and other.root and os.clock() > other.shieldUntil then
			local gap = (other.root.Position - root.Position).Magnitude
			if gap < bestGap and Combat.clear(root.Position, other.root.Position) then
				best, bestGap = other, gap
			end
		end
	end
	return best
end

-- Mostly towards somebody, so fights keep finding each other in a big arena; otherwise anywhere.
local function wander(f: Fighter): Vector3
	local others = {}
	for _, other in Fighters.all() do
		if other ~= f and other.life == "Alive" and other.root then
			table.insert(others, other.root.Position)
		end
	end
	if #others > 0 and math.random() < 0.7 then
		return others[math.random(#others)]
	end
	return Vector3.new(math.random(-REACH, REACH), 3, math.random(-REACH, REACH))
end

local function playRun(f: Fighter): AnimationTrack?
	local animator = f.humanoid and f.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = RUN
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track:Play()
	return track
end

local function live(f: Fighter)
	local body: Model? = nil
	local run: AnimationTrack? = nil
	local goal, goalUntil, stuck = Vector3.zero, 0, 0
	local target: Fighter?, shootsFrom = nil, 0
	local nextSpecial = os.clock() + math.random(5, 12)
	while Fighters.get(f.id) == f do
		task.wait(THINK)
		local root, humanoid = f.root, f.humanoid
		if f.life ~= "Alive" or not root or not humanoid then
			continue
		end
		if body ~= f.character then
			body, run = f.character, playRun(f)
			target = nil
		end
		local now = os.clock()
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if run then
			run:AdjustSpeed(speed / 16)
		end

		local seen = findTarget(f)
		if seen ~= target then
			target, shootsFrom = seen, now + Config.Bot.reaction
		end
		local doing = mood(target, shootsFrom, now)

		-- Wander, or circle whoever is in sight
		stuck = if speed < 3 then stuck + THINK else 0
		if now > goalUntil or stuck > 0.6 then
			if stuck > 0.6 then
				humanoid.Jump = true
			end
			stuck = 0
			local angle = math.random() * math.pi * 2
			local spin = Vector3.new(math.cos(angle), 0, math.sin(angle))
			goal = if target and target.root then target.root.Position + spin * 28 else wander(f)
			goal = Vector3.new(math.clamp(goal.X, -REACH, REACH), 3, math.clamp(goal.Z, -REACH, REACH))
			goalUntil = now + (math.random() * 1.6 + 0.9) * (if doing == "Roaming" then 2.5 else 1)
			if math.random() < 0.2 then
				humanoid.Jump = true
			end
		end
		humanoid:MoveTo(goal)

		local enemy: Fighter? = target
		local enemyRoot = if enemy then enemy.root else nil
		if States.phase() ~= "Playing" or doing ~= "Fighting" or not enemyRoot then
			continue
		end
		local origin = root.Position + Vector3.new(0, 1.5, 0)
		local toTarget = enemyRoot.Position - origin
		if toTarget.Magnitude < 0.1 then
			continue
		end
		local direction = toTarget.Unit
		if now > nextSpecial then
			nextSpecial = now + math.random(7, 14)
			local choices = if toTarget.Magnitude < 32 then UP_CLOSE else FAR_AWAY
			local pick = choices[math.random(#choices)]
			if pick == "Rocket" or pick == "Orbital" then -- these want the ground at the target's feet
				direction = (toTarget - Vector3.new(0, 3, 0)).Unit
			end
			Fighters.equip(f, pick)
			Combat.fire(f, pick, origin, direction, nil, false, Config.Bot.damageScale)
			shootsFrom = now + 0.4 + Config.Bot.reaction
		else
			if f.weapon ~= "Thunder" then
				Fighters.equip(f, "Thunder")
			end
			local hits = math.random() < Config.Bot.hitChance
			local wobble = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.12
			Combat.fire(f, "Thunder", origin, if hits then direction else (direction + wobble).Unit, if hits then enemy else nil, false, Config.Bot.damageScale)
		end
	end
end

function Bots.add(): Fighter
	count += 1
	local f = Fighters.add("bot" .. count, NAMES[(count - 1) % #NAMES + 1], nil)
	task.spawn(live, f)
	return f
end

return Bots
