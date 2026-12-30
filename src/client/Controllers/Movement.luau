--!strict
-- Dash, double jump, jump pads, and being thrown around. Players simulate their own bodies, so this is client-side.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local FX = require(script.Parent.FX)
local Input = require(script.Parent.Input)
local Sounds = require(script.Parent.Sounds)

local player = Players.LocalPlayer
local Movement = {}
Movement.dashReadyAt = 0
Movement.frozenUntil = 0
Movement.foundDouble = false -- the HUD stops explaining it then

local dashUntil, dashWay = 0, Vector3.zero
local usedDouble, leftGround, lastRequest, padReady = false, 0, 0, 0
local pulls: { { at: Vector3, ends: number } } = {}

function Movement.body(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") and not root.Anchored then
		return humanoid, root
	end
	return nil, nil
end

function Movement.pull(at: Vector3, time: number)
	table.insert(pulls, { at = at, ends = os.clock() + time })
end

local function dash()
	local humanoid, root = Movement.body()
	if not humanoid or not root or os.clock() < math.max(Movement.dashReadyAt, Movement.frozenUntil) then
		return
	end
	local way = humanoid.MoveDirection
	if way.Magnitude < 0.1 then
		way = FX.aim.LookVector * Vector3.new(1, 0, 1)
	end
	if way.Magnitude < 0.01 then
		return
	end
	dashWay = way.Unit
	dashUntil = os.clock() + Config.Move.dashTime
	Movement.dashReadyAt = os.clock() + Config.Move.dashCooldown
	FX.kick(14)
	Sounds.play("Dash")
end

local function setUpward(root: BasePart, speed: number)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, speed, v.Z)
end

local function jumpRequested()
	local now = os.clock()
	local fresh = now - lastRequest > 0.08 -- the request repeats while the key is held
	lastRequest = now
	local humanoid, root = Movement.body()
	if not fresh or not humanoid or not root or usedDouble or now < Movement.frozenUntil then
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air and now - leftGround > 0.12 then
		usedDouble, Movement.foundDouble = true, true
		setUpward(root, Config.Move.doubleJump)
		FX.ring(root.Position - Vector3.new(0, 3, 0), Color3.fromRGB(0, 229, 255), 6, 0.35)
		Sounds.play("Jump")
	end
end

local function step()
	local humanoid, root = Movement.body()
	if not humanoid or not root then
		table.clear(pulls)
		return
	end
	local now = os.clock()
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		usedDouble, leftGround = false, now
	end
	if now < dashUntil then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(dashWay.X * Config.Move.dashSpeed, math.max(v.Y, 0), dashWay.Z * Config.Move.dashSpeed)
	end
	for i = #pulls, 1, -1 do
		local pull = pulls[i]
		local toHole = pull.at - root.Position
		if now > pull.ends then
			table.remove(pulls, i)
		elseif toHole.Magnitude < Config.BlackHole.radius and toHole.Magnitude > 2 then
			root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(toHole.Unit * Config.BlackHole.pullSpeed, 0.35)
		end
	end
	if now > padReady and now > Movement.frozenUntil then
		for _, pad in (workspace :: any).Arena.JumpPads:GetChildren() do
			local offset = root.Position - pad.Position
			if math.abs(offset.X) < 4.5 and math.abs(offset.Z) < 4.5 and offset.Y > 0 and offset.Y < 5 then
				padReady = now + 0.6
				usedDouble = false
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				setUpward(root, Config.Move.padSpeed)
				FX.ring(pad.Position, pad.Color, 12, 0.5)
				FX.kick(10)
				Sounds.play("Pad")
				break
			end
		end
	end
end

function Movement.start()
	Input.on("Dash", dash)
	UserInputService.JumpRequest:Connect(jumpRequested)
	RunService.Heartbeat:Connect(step)
	Net.get("Push").OnClientEvent:Connect(function(velocity: Vector3)
		local humanoid, root = Movement.body()
		if humanoid and root then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			root.AssemblyLinearVelocity += velocity
		end
	end)
end

return Movement
