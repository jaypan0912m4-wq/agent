--!strict
-- Everyone in the arena, players and bots alike. Scores replicate as attributes on ReplicatedStorage.Fighters.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)

export type Fighter = {
	id: string,
	name: string,
	player: Player?,
	character: Model?,
	humanoid: Humanoid?,
	root: BasePart?,
	alive: boolean,
	shieldUntil: number,
	weapon: string,
	ammo: { [string]: number },
	nextFire: { [string]: number },
	reloadDone: { [string]: number },
	chargedAt: number,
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

function Fighters.refill(f: Fighter)
	for id, weapon in Config.Weapons do
		f.ammo[id] = weapon.mag
		f.reloadDone[id] = 0
	end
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
	local f: Fighter = {
		id = id,
		name = name,
		player = player,
		character = nil,
		humanoid = nil,
		root = nil,
		alive = false,
		shieldUntil = 0,
		weapon = "Thunder",
		ammo = {},
		nextFire = {},
		reloadDone = {},
		chargedAt = 0,
		lastKill = 0,
		multi = 0,
		info = info,
	}
	Fighters.resetScore(f)
	Fighters.refill(f)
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
	return workspace:GetServerTimeNow() < (f.info:GetAttribute("RageUntil") :: number)
end

function Fighters.stat(f: Fighter, name: string, change: number, max: number?): number
	local value = (f.info:GetAttribute(name) :: number) + change
	value = math.min(value, max or math.huge)
	f.info:SetAttribute(name, value)
	return value
end

-- The gun other players see in this fighter's hand.
function Fighters.equip(f: Fighter, weapon: string)
	f.weapon = weapon
	local character = f.character
	local hand = character and character:FindFirstChild("RightHand")
	if not character or not hand or not hand:IsA("BasePart") then
		return
	end
	local old = character:FindFirstChild("HeldGun")
	if old then
		old:Destroy()
	end
	local gun = WeaponModels.build(weapon)
	gun.model.Name = "HeldGun"
	local grip = hand.CFrame * CFrame.new(0, -0.2, -0.3) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, piece in gun.pieces do
		piece.part.CFrame = grip * piece.offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = piece.part
		weld.Parent = piece.part
	end
	gun.model.Parent = character
end

-- The spawn point farthest from every living opponent.
local function pickSpawn(f: Fighter): CFrame
	local best, bestScore = CFrame.new(0, 25, 0), -1
	for _, point in (workspace :: any).Arena.Spawns:GetChildren() do
		local spot = (point :: BasePart).CFrame
		local nearest = 400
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

-- Gives the fighter a fresh body. Yields while the character loads.
function Fighters.spawn(f: Fighter): boolean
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
	Fighters.refill(f)
	f.alive = true
	if not f.player then
		root:SetNetworkOwner(nil)
	end
	Fighters.equip(f, f.weapon)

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
	local gun = character:FindFirstChild("HeldGun")
	if gun then
		gun:Destroy()
	end
end

return Fighters
