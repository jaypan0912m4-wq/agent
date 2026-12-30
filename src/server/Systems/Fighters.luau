--!strict
-- Everyone in the arena, players and bots alike. Scores replicate as attributes on ReplicatedStorage.Fighters.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local State = require(ReplicatedStorage.Shared.State)
local Trigger = require(ReplicatedStorage.Shared.Trigger)

export type Fighter = {
	id: string,
	name: string,
	player: Player?,
	character: Model?,
	humanoid: Humanoid?,
	root: BasePart?,
	-- dead -> loading (a new body is on its way) -> alive -> dead
	alive: boolean,
	loading: boolean,
	shieldUntil: number,
	weapon: string,
	trigger: Trigger.Trigger,
	chill: number, -- ice shards taken in a row
	chilledAt: number,
	thawsAt: number,
	lastKill: number,
	multi: number,
	info: Configuration,
}

local Fighters = {}
local all: { [string]: Fighter } = {}
local byPlayer: { [Player]: Fighter } = {}
local folder = Instance.new("Folder")
folder.Name = "Fighters"
folder.Parent = ReplicatedStorage

-- Set by Combat, so a character that dies on its own (reset, falling) still counts.
Fighters.onDied = nil :: ((Fighter) -> ())?

function Fighters.all(): { [string]: Fighter }
	return all
end
function Fighters.get(id: string): Fighter?
	return all[id]
end
function Fighters.of(player: Player): Fighter?
	return byPlayer[player]
end

function Fighters.resetScore(f: Fighter)
	for _, stat in { "Kills", "Deaths", "Streak", "Energy", "RageUntil" } do
		f.info:SetAttribute(stat, 0)
	end
end

function Fighters.add(id: string, name: string, player: Player?): Fighter
	local info = Instance.new("Configuration")
	info.Name = id
	info:SetAttribute("DisplayName", name)
	info:SetAttribute("Bot", player == nil)
	info:SetAttribute("Weapon", "Thunder")
	local f: Fighter = {
		id = id,
		name = name,
		player = player,
		character = nil,
		humanoid = nil,
		root = nil,
		alive = false,
		loading = false,
		shieldUntil = 0,
		weapon = "Thunder",
		trigger = Trigger.new(),
		chill = 0,
		chilledAt = 0,
		thawsAt = 0,
		lastKill = 0,
		multi = 0,
		info = info,
	}
	Fighters.resetScore(f)
	info.Parent = folder
	all[id] = f
	if player then
		byPlayer[player] = f
	end
	return f
end

function Fighters.remove(f: Fighter)
	all[f.id] = nil
	f.alive = false
	if f.player then
		byPlayer[f.player] = nil
	elseif f.character then
		f.character:Destroy()
	end
	f.info:Destroy()
end

function Fighters.raging(f: Fighter): boolean
	return State.rage(f.info) > 0
end

function Fighters.stat(f: Fighter, name: string, change: number, max: number?): number
	local value = math.min(State.number(f.info, name) + change, max or math.huge)
	f.info:SetAttribute(name, value)
	return value
end

-- Only the name travels. Each client puts the gun in the hand itself (client Rivals): a gun is about
-- fifty parts, and sending those on every swap was most of what the server replicated.
function Fighters.equip(f: Fighter, weapon: string)
	f.weapon = weapon
	f.info:SetAttribute("Weapon", weapon)
end

-- Shooting gives the spawn shield up, and the bubble goes with it so everyone can see that.
function Fighters.dropShield(f: Fighter)
	f.shieldUntil = 0
	local bubble = f.character and f.character:FindFirstChildOfClass("ForceField")
	if bubble then
		bubble:Destroy()
	end
end

-- Holds the fighter in place for a moment. They can still aim and shoot.
function Fighters.freeze(f: Fighter, seconds: number)
	local humanoid = f.humanoid
	if not humanoid then
		return
	end
	local speed, jump = humanoid.WalkSpeed, humanoid.JumpHeight
	humanoid.WalkSpeed, humanoid.JumpHeight = 0, 0
	task.delay(seconds, function()
		humanoid.WalkSpeed, humanoid.JumpHeight = speed, jump
	end)
end

-- A spawn point well away from every living opponent, but not so far that finding a fight takes long.
local function pickSpawn(f: Fighter): CFrame
	local best, bestScore = CFrame.new(0, 25, 0), -1
	for _, point in (workspace :: any).Arena.Spawns:GetChildren() do
		local spot = (point :: BasePart).CFrame
		local nearest = 100
		for _, other in all do
			if other ~= f and other.alive and other.root then
				nearest = math.min(nearest, (other.root.Position - spot.Position).Magnitude)
			end
		end
		local score = nearest + math.random() * 40
		if score > bestScore then
			best, bestScore = spot, score
		end
	end
	return best
end

local botTemplate: Model? = nil
local function newBotCharacter(f: Fighter): Model
	if not botTemplate then
		local look = Instance.new("HumanoidDescription")
		botTemplate = Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R15)
	end
	local character = (botTemplate :: Model):Clone()
	character.Name = f.name
	local color = Color3.fromHSV(math.random(), 0.75, 1)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = color
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.WalkSpeed = 22
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 9
	return character
end

-- Gives the fighter a fresh body. Yields while the character loads. False when that did not work.
local function spawn(f: Fighter): boolean
	local spot = pickSpawn(f)
	local character: Model
	if f.player then
		f.player:LoadCharacterAsync()
		if not f.player.Character then
			return false
		end
		character = f.player.Character
	else
		if f.character then
			f.character:Destroy()
		end
		character = newBotCharacter(f)
		character:PivotTo(spot)
		character.Parent = workspace
	end
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not humanoid or not root or all[f.id] ~= f then
		if not f.player then
			character:Destroy()
		end
		return false
	end
	character:PivotTo(spot)
	character:SetAttribute("FighterId", f.id)
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	f.character, f.humanoid, f.root = character, humanoid, root
	f.shieldUntil = os.clock() + Config.Match.spawnShield
	f.chill, f.thawsAt = 0, 0
	Trigger.refill(f.trigger)
	f.trigger.chargedSince = 0
	f.alive = true
	if not f.player then
		root:SetNetworkOwner(nil)
	end

	local bubble = Instance.new("ForceField")
	bubble.Parent = character
	task.delay(Config.Match.spawnShield, function()
		bubble:Destroy()
	end)
	humanoid.Died:Once(function()
		if f.alive and f.humanoid == humanoid and Fighters.onDied then
			Fighters.onDied(f)
		end
	end)
	return true
end

-- Brings a dead fighter in. A body can fail to load, so this keeps trying; calls while one is loading do nothing.
function Fighters.enter(f: Fighter)
	if f.loading then
		return
	end
	f.loading = true
	while all[f.id] == f and not f.alive do
		local ok, result = pcall(spawn, f)
		if not ok or not result then
			warn("Could not spawn", f.name, if ok then "" else result)
			task.wait(1)
		end
	end
	f.loading = false
end

-- Hides the body; clients draw the burst.
function Fighters.hide(f: Fighter)
	local character, root = f.character, f.root
	if not character or not root then
		return
	end
	root.Anchored = true
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = 1
			item.CanCollide = false
			item.CanQuery = false
		elseif item:IsA("Decal") then
			item.Transparency = 1
		end
	end
end

return Fighters
