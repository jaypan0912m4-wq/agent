--!strict
-- The gun in the player's hands: aiming, firing, ammo, and how it moves on screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)
local FX = require(script.Parent.FX)
local Input = require(script.Parent.Input)
local Movement = require(script.Parent.Movement)
local Sounds = require(script.Parent.Sounds)

local player = Players.LocalPlayer
local Weapon = {}
Weapon.current = "Thunder"
Weapon.ammo = {} :: { [string]: number }
Weapon.reloadEnds = {} :: { [string]: number }
Weapon.charge = 0 -- 0 to 1, rainbow laser only
Weapon.lastShot = 0

local HOLD = CFrame.new(1.25, -1.2, -2.3)
local guns: { [string]: WeaponModels.Gun } = {}
local shown: WeaponModels.Gun? = nil
local nextFire: { [string]: number } = {}
local chargeStarted: number? = nil
local equippedAt = 0
local back, tilt, spin, spinAngle = 0, 0, 0, 0
local sway = CFrame.new()
local lastLook = CFrame.new()

function Weapon.raging(): boolean
	local info = Weapon.info()
	return info ~= nil and workspace:GetServerTimeNow() < ((info:GetAttribute("RageUntil") or 0) :: number)
end

function Weapon.info(): Instance?
	local id = player:GetAttribute("FighterId")
	local folder = ReplicatedStorage:FindFirstChild("Fighters")
	return if id and folder then folder:FindFirstChild(id :: string) else nil
end

local function rate(): number
	return if Weapon.raging() then Config.Rage.fireRate else 1
end

local function muzzle(): Vector3
	if shown and shown.model.Parent then
		return (shown.model:GetPivot() * shown.muzzle).Position
	end
	return (FX.aim * CFrame.new(0.6, -0.5, -3)).Position
end

local function refill()
	for id, weapon in Config.Weapons do
		Weapon.ammo[id] = weapon.mag
		Weapon.reloadEnds[id] = nil
	end
end

local function cancelCharge()
	chargeStarted = nil
	Weapon.charge = 0
end

function Weapon.equip(id: string)
	if shown then
		shown.model.Parent = nil
	end
	Weapon.current = id
	equippedAt = os.clock()
	cancelCharge()
	shown = guns[id]
	guns[id].model.Parent = workspace.CurrentCamera
	Net.get("Equip"):FireServer(id)
	Sounds.play("Reload")
end

function Weapon.reload()
	local id = Weapon.current
	local weapon = Config.Weapons[id]
	if Weapon.reloadEnds[id] or Weapon.ammo[id] >= weapon.mag or not Movement.body() then
		return
	end
	Weapon.reloadEnds[id] = os.clock() + weapon.reload
	cancelCharge()
	Net.get("Reload"):FireServer(id)
	Sounds.play("Reload")
end

local function fighterOf(part: Instance?): Model?
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model and not model:GetAttribute("FighterId") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return model
end

-- What the crosshair is on. A thin ray first, then a fatter one so near misses still feel fair.
local function look(range: number, direction: Vector3): (Vector3, Model?, boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any, workspace.CurrentCamera, (workspace :: any).Effects }
	local origin = FX.aim.Position
	local ray = workspace:Raycast(origin, direction * range, params)
	local model = ray and fighterOf(ray.Instance)
	if not model then
		local wide = workspace:Spherecast(origin, 1.1, direction * range, params)
		local near = wide and fighterOf(wide.Instance)
		if wide and near then
			return wide.Position, near, false
		end
	end
	local head = model ~= nil and ray ~= nil and (ray.Instance.Name == "Head" or ray.Instance:FindFirstAncestorOfClass("Accessory") ~= nil)
	return if ray then ray.Position else origin + direction * range, model, head
end

local function shoot(id: string)
	local weapon = Config.Weapons[id]
	local now = os.clock()
	nextFire[id] = now + weapon.interval / rate()
	Weapon.lastShot = now
	if not Weapon.raging() then
		Weapon.ammo[id] -= 1
	end
	local direction = FX.aim.LookVector
	local from = muzzle()
	if id == "Thunder" or id == "Frost" then
		local finish, model, head = look(weapon.range, direction)
		Net.get("Shoot"):FireServer(id, FX.aim.Position, direction, if model then model:GetAttribute("FighterId") else nil, head)
		if id == "Frost" then
			FX.frost(from, finish)
		else
			FX.lightning(from, finish, weapon.color, 0.22)
			FX.lightning(from, finish, weapon.accent, 0.1)
			FX.ball(finish, weapon.color, 0.9, 0.15)
		end
		FX.ball(from, weapon.accent, 0.35, 0.06)
	else
		Net.get("Shoot"):FireServer(id, FX.aim.Position, direction)
		if id == "Dragon" then
			FX.fire(from, direction)
		elseif id == "Rainbow" then
			FX.rainbow(from, (look(weapon.range, direction)))
		else
			FX.ball(from, weapon.color, 2, 0.25)
		end
	end
	FX.recoil(weapon.recoil)
	FX.shake(weapon.shake)
	FX.kick(weapon.recoil * 0.9)
	back = math.min(back + 0.12 + weapon.recoil * 0.1, 1.1)
	tilt = math.min(tilt + weapon.recoil * 0.06, 0.55)
	spin = math.min(spin + 6, 40)
	Sounds.play(id)
end

local function tryFire()
	local id = Weapon.current
	local weapon = Config.Weapons[id]
	local now = os.clock()
	local reload = Weapon.reloadEnds[id]
	if reload then
		if now < reload then
			return
		end
		Weapon.reloadEnds[id] = nil
		Weapon.ammo[id] = weapon.mag
		Sounds.play("Ready")
	end
	if not Input.held("Fire") or not Movement.body() or ReplicatedStorage:GetAttribute("Phase") ~= "Playing" then
		cancelCharge()
		return
	end
	if now < (nextFire[id] or 0) or now - equippedAt < 0.18 then
		return
	end
	if Weapon.ammo[id] <= 0 and not Weapon.raging() then
		Weapon.reload()
		return
	end
	if id == "Rainbow" then
		if not chargeStarted then
			chargeStarted = now
			Net.get("Charge"):FireServer()
			Sounds.play("Charge", nil, rate())
		end
		Weapon.charge = math.clamp((now - (chargeStarted :: number)) / (Config.Rainbow.charge / rate()), 0, 1)
		FX.shake(Weapon.charge * 0.03)
		if Weapon.charge < 1 then
			return
		end
		cancelCharge()
	end
	shoot(id)
end

local function draw(dt: number)
	local gun = shown
	local humanoid, root = Movement.body()
	if not gun then
		return
	end
	if not humanoid or not root then
		gun.model.Parent = nil
		return
	end
	local camera = workspace.CurrentCamera
	if gun.model.Parent ~= camera then
		gun.model.Parent = camera
	end
	local now = os.clock()
	back *= math.exp(-dt * 11)
	tilt *= math.exp(-dt * 10)
	spin = math.max(if Weapon.raging() then 14 else 1.5, spin * math.exp(-dt * 2.5), Weapon.charge * 36)
	spinAngle += spin * dt

	local turned = lastLook:ToObjectSpace(FX.aim)
	lastLook = FX.aim
	local rx, ry = turned:ToOrientation()
	sway = sway:Lerp(CFrame.Angles(math.clamp(-rx * 1.6, -0.2, 0.2), math.clamp(-ry * 1.6, -0.25, 0.25), 0), math.min(dt * 14, 1))
	local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local walking = if humanoid.FloorMaterial ~= Enum.Material.Air then math.min(speed / 26, 1) else 0
	local bob = CFrame.new(math.sin(now * 9) * 0.06 * walking, math.abs(math.cos(now * 9)) * 0.07 * walking, 0)

	local drop = 1 - math.clamp((now - equippedAt) / 0.18, 0, 1)
	local reload = Weapon.reloadEnds[Weapon.current]
	local roll = 0
	if reload then
		local left = math.clamp((reload - now) / Config.Weapons[Weapon.current].reload, 0, 1)
		drop = math.max(drop, math.sin(left * math.pi) * 0.6)
		roll = (1 - left) * math.pi * 2 -- a full showy spin
	end
	local jitter = Weapon.charge * 0.05
	local shiver = CFrame.new((math.random() - 0.5) * jitter, (math.random() - 0.5) * jitter, 0)
	local base = camera.CFrame
		* sway
		* bob
		* shiver
		* HOLD
		* CFrame.new(0, -drop * 1.2, back)
		* CFrame.Angles(tilt - drop * 0.6, 0.05, roll)
	gun.model.WorldPivot = base
	for _, piece in gun.pieces do
		local offset = piece.offset
		if piece.spin ~= 0 then -- turns around the barrel, which runs along z at y = 0.2
			local axis = CFrame.new(0, 0.2, 0)
			offset = axis * CFrame.Angles(0, 0, spinAngle * piece.spin / 7) * axis:Inverse() * offset
		end
		piece.part.CFrame = base * offset
	end
end

function Weapon.start()
	for _, id in Config.Order do
		local gun = WeaponModels.build(id)
		for _, piece in gun.pieces do
			piece.part.Anchored = true
		end
		guns[id] = gun
		Input.on("Slot" .. Config.Weapons[id].slot, function()
			if Weapon.current ~= id then
				Weapon.equip(id)
			end
		end)
	end
	refill()
	Weapon.equip(Weapon.current)
	Input.on("Reload", Weapon.reload)
	Input.on("Next", function()
		local slot = Config.Weapons[Weapon.current].slot
		Weapon.equip(Config.Order[slot % #Config.Order + 1])
	end)
	Input.on("Rage", function()
		local info = Weapon.info()
		if info and ((info:GetAttribute("Energy") or 0) :: number) >= Config.Rage.full then
			Net.get("Rage"):FireServer()
			refill()
		end
	end)
	Net.get("Ammo").OnClientEvent:Connect(function(id: string, count: number)
		Weapon.ammo[id] = count
	end)
	-- The server marks the new body once it is ready to fight.
	local function onCharacter(character: Model)
		if not character:GetAttribute("FighterId") then
			character:GetAttributeChangedSignal("FighterId"):Wait()
		end
		refill()
		Weapon.equip(Weapon.current)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	RunService:BindToRenderStep("Weapon", Enum.RenderPriority.Camera.Value + 2, function(dt)
		tryFire()
		draw(dt)
	end)
end

return Weapon
