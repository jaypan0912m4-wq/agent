--!strict
-- Everything that flashes, explodes or shakes. Nothing here affects the outcome of a fight.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Input = require(script.Parent.Input)

local WHITE = Color3.new(1, 1, 1)
local ICE = Color3.fromRGB(90, 200, 255)
local FLAME = Color3.fromRGB(255, 90, 10)
local LIME = Color3.fromRGB(150, 255, 30)
local BASE_FOV = 88
local LEVELS = { { "全開", 1, 1 }, { "普通", 0.55, 0.5 }, { "低（不晃動）", 0.25, 0 } }

local FX = {}
FX.level = 1
FX.aim = CFrame.new() -- where the player is really looking, without the shake
FX.fovBonus = 0

local folder: Folder
local shake, kick, recoil, settle = 0, 0, 0, 0
local lastShake = CFrame.new()
local grade: ColorCorrectionEffect

local function amount(): number
	return LEVELS[FX.level][2] :: number
end
function FX.levelName(): string
	return LEVELS[FX.level][1] :: string
end

function FX.shake(strength: number)
	shake = math.min(shake + strength * (LEVELS[FX.level][3] :: number), 2.2)
end
function FX.kick(degrees: number)
	kick = math.min(kick + degrees * (0.3 + 0.7 * (LEVELS[FX.level][3] :: number)), 16)
end
function FX.recoil(degrees: number)
	recoil += degrees
end

-- Faded parts, by shape, waiting invisibly to be used again: a busy fight goes through hundreds a second.
local spare: { [Enum.PartType]: { Part } } = {}
local function glow(size: Vector3, cf: CFrame, color: Color3, form: Enum.PartType?): Part
	local shape = form or Enum.PartType.Block
	local used = spare[shape] and table.remove(spare[shape])
	local part = used or Instance.new("Part")
	if not used then
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Shape = shape
		part.Parent = folder
	end
	part.Material = Enum.Material.Neon
	part.Size, part.CFrame, part.Color, part.Transparency = size, cf, color, 0
	return part
end

-- Call once per use, or two effects end up sharing the part. Not for a part with something inside it.
local function retire(part: Part)
	part.Transparency = 1
	local list = spare[part.Shape] or {}
	spare[part.Shape] = list
	table.insert(list, part)
end

local function fade(part: Part, time: number, goal: { [string]: any })
	goal.Transparency = 1
	local tween = TweenService:Create(part, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween.Completed:Once(function()
		retire(part)
	end)
	tween:Play()
end

function FX.flash(at: Vector3, color: Color3, range: number, time: number)
	local spot = glow(Vector3.one * 0.1, CFrame.new(at), color)
	spot.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range, 2.5
	light.Parent = spot
	TweenService:Create(light, TweenInfo.new(time), { Brightness = 0 }):Play()
	Debris:AddItem(spot, time)
end

-- A straight glowing line between two points.
local function rod(a: Vector3, b: Vector3, width: number, color: Color3, time: number)
	local length = (b - a).Magnitude
	if length < 0.05 then
		return
	end
	local part = glow(Vector3.new(width, width, length), CFrame.lookAt((a + b) / 2, b), color)
	fade(part, time, { Size = Vector3.new(width * 0.1, width * 0.1, length) })
end

function FX.lightning(a: Vector3, b: Vector3, color: Color3, width: number)
	local length = (b - a).Magnitude
	local steps = math.clamp(math.floor(length / 9 * amount()) + 1, 2, 12)
	local jag = math.min(length * 0.05, 1.8)
	local last = a
	for i = 1, steps do
		local point = a:Lerp(b, i / steps)
		if i < steps then
			point += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * jag
		end
		rod(last, point, width, if i % 3 == 0 then WHITE else color, 0.12)
		last = point
	end
end

function FX.ring(at: Vector3, color: Color3, radius: number, time: number)
	local ring = glow(Vector3.new(0.4, 2, 2), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.PartType.Cylinder)
	ring.Transparency = 0.3
	fade(ring, time, { Size = Vector3.new(0.1, radius * 2, radius * 2) })
end

function FX.ball(at: Vector3, color: Color3, radius: number, time: number)
	local ball = glow(Vector3.one, CFrame.new(at), color, Enum.PartType.Ball)
	ball.Transparency = 0.15
	fade(ball, time, { Size = Vector3.one * radius * 2 })
end

-- Tumbling neon cubes, moved by hand so they cost no physics.
type Chunk = { part: Part, velocity: Vector3, spin: Vector3, born: number, life: number, size: number }
local chunks: { Chunk } = {}
function FX.chunks(at: Vector3, color: Color3?, count: number, speed: number, push: Vector3?)
	count = math.ceil(count * amount())
	for i = 1, count do
		if #chunks > 260 then
			return
		end
		local direction = Vector3.new(math.random() - 0.5, math.random() * 0.9 - 0.1, math.random() - 0.5).Unit
		local size = 0.3 + math.random() * 0.8
		local tint = if color and i % 4 ~= 0 then color else Color3.fromHSV(math.random(), 0.8, 1)
		table.insert(chunks, {
			part = glow(Vector3.one * size, CFrame.new(at + direction), tint),
			velocity = direction * speed * (0.4 + math.random()) + (push or Vector3.zero),
			spin = Vector3.new(math.random(), math.random(), math.random()) * 14,
			born = os.clock(),
			life = 0.7 + math.random() * 0.7,
			size = size,
		})
	end
end
local function stepChunks(dt: number)
	local now = os.clock()
	for i = #chunks, 1, -1 do
		local c = chunks[i]
		local age = (now - c.born) / c.life
		if age >= 1 then
			retire(c.part)
			chunks[i] = chunks[#chunks]
			chunks[#chunks] = nil
		else
			c.velocity -= Vector3.new(0, 90 * dt, 0)
			local position = c.part.Position + c.velocity * dt
			if position.Y < 0.3 and c.velocity.Y < 0 then
				c.velocity = Vector3.new(c.velocity.X * 0.7, -c.velocity.Y * 0.5, c.velocity.Z * 0.7)
			end
			c.part.CFrame = CFrame.new(position)
				* c.part.CFrame.Rotation
				* CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
			c.part.Size = Vector3.one * c.size * (1 - age)
		end
	end
end

local function particles(cf: CFrame, texture: string, count: number, setup: (ParticleEmitter) -> ())
	local spot = Instance.new("Attachment")
	spot.CFrame = cf
	spot.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Enabled = false
	emitter.LightEmission = 1
	emitter.EmissionDirection = Enum.NormalId.Front
	setup(emitter)
	emitter.Parent = spot
	emitter:Emit(math.ceil(count * amount()))
	Debris:AddItem(spot, 2)
end

function FX.fire(from: Vector3, direction: Vector3)
	local cf = CFrame.lookAt(from, from + direction)
	particles(cf, "rbxasset://textures/particles/fire_main.dds", 70, function(e)
		e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 50, 0))
		e.Size = NumberSequence.new(1.2, 6)
		e.Transparency = NumberSequence.new(0.1, 1)
		e.Lifetime = NumberRange.new(0.25, 0.55)
		e.Speed = NumberRange.new(60, 120)
		e.Drag = 2
		e.SpreadAngle = Vector2.new(14, 14)
		e.Rotation = NumberRange.new(0, 360)
	end)
	for _ = 1, math.ceil(12 * amount()) do
		local spread = CFrame.Angles((math.random() - 0.5) * 0.4, (math.random() - 0.5) * 0.4, 0)
		local way = (cf * spread).LookVector
		rod(from + way * 2, from + way * (22 + math.random() * 24), 0.18, Color3.fromRGB(255, math.random(90, 220), 30), 0.22)
	end
	FX.flash(from + direction * 4, Color3.fromRGB(255, 130, 30), 34, 0.3)
end

function FX.rainbow(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local cf = CFrame.lookAt((from + to) / 2, to)
	fade(glow(Vector3.new(1.4, 1.4, length), cf, WHITE), 0.55, { Size = Vector3.new(0.1, 0.1, length) })
	for i = 0, 6 do
		local around = CFrame.Angles(0, 0, math.pi * 2 / 7 * i)
		local beam = glow(Vector3.new(1.1, 1.1, length), cf * around * CFrame.new(0, 1.3, 0), Color3.fromHSV(i / 7, 0.9, 1))
		beam.Transparency = 0.1
		fade(beam, 0.7, { CFrame = cf * around * CFrame.Angles(0, 0, 2) * CFrame.new(0, 4.5, 0), Size = Vector3.new(0.05, 0.05, length) })
	end
	local rings = math.min(math.floor(length / 14 * amount()), 14)
	for i = 1, rings do
		task.delay(i * 0.012, function()
			local at = from:Lerp(to, i / (rings + 1))
			local ring = glow(Vector3.new(0.3, 3, 3), CFrame.lookAt(at, to) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromHSV(i / rings, 0.8, 1), Enum.PartType.Cylinder)
			ring.Transparency = 0.5
			fade(ring, 0.4, { Size = Vector3.new(0.05, 13, 13) })
		end)
	end
	FX.explosion(to, nil, 9)
end

function FX.explosion(at: Vector3, color: Color3?, radius: number)
	FX.ball(at, color or WHITE, radius * 0.8, 0.35)
	FX.ball(at, color or Color3.fromHSV(math.random(), 0.8, 1), radius, 0.5)
	FX.ring(at, WHITE, radius * 1.6, 0.45)
	FX.chunks(at, color, math.ceil(radius * 1.8), radius * 3.2)
	FX.flash(at, color or WHITE, math.min(radius * 3, 60), 0.4)
	local distance = (workspace.CurrentCamera.CFrame.Position - at).Magnitude
	FX.shake(math.clamp(1.6 - distance / 60, 0, 1.4))
end

-- What each flying shot is made of, as parts placed around its centre and facing along -Z.
local FLYING: { [string]: { trail: Color3, width: number, spin: Vector3, build: () -> { [BasePart]: CFrame } } } = {
	BlackHole = {
		trail = Color3.fromRGB(150, 40, 255),
		width = 1.6,
		spin = Vector3.zero,
		build = function()
			local core = glow(Vector3.one * 2.4, CFrame.identity, Color3.new(0, 0, 0), Enum.PartType.Ball)
			core.Material = Enum.Material.SmoothPlastic
			local halo = glow(Vector3.one * 4, CFrame.identity, Color3.fromRGB(190, 70, 255), Enum.PartType.Ball)
			halo.Material = Enum.Material.ForceField
			return { [core] = CFrame.identity, [halo] = CFrame.identity }
		end,
	},
	Rocket = {
		trail = FLAME,
		width = 1.3,
		spin = Vector3.new(0, 0, 9),
		build = function()
			local hull = glow(Vector3.new(0.9, 0.9, 2.6), CFrame.identity, Color3.fromRGB(230, 60, 40))
			hull.Material = Enum.Material.DiamondPlate
			local parts: { [BasePart]: CFrame } = { [hull] = CFrame.identity }
			parts[glow(Vector3.one * 1.1, CFrame.identity, Color3.fromRGB(255, 190, 40), Enum.PartType.Ball)] = CFrame.new(0, 0, -1.5)
			parts[glow(Vector3.new(0.6, 0.6, 2.4), CFrame.identity, FLAME)] = CFrame.new(0, 0, 2.2)
			for k = 0, 3 do
				parts[glow(Vector3.new(0.12, 1, 0.8), CFrame.identity, WHITE)] = CFrame.Angles(0, 0, math.pi / 2 * k) * CFrame.new(0, 0.8, 1)
			end
			return parts
		end,
	},
	Saw = {
		trail = LIME,
		width = 0.6,
		spin = Vector3.new(0, 32, 0),
		build = function()
			local disc = glow(Vector3.new(0.25, 3.6, 3.6), CFrame.identity, Color3.fromRGB(190, 195, 215), Enum.PartType.Cylinder)
			disc.Material = Enum.Material.Metal
			local parts: { [BasePart]: CFrame } = { [disc] = CFrame.Angles(0, 0, math.pi / 2) }
			for k = 0, 7 do
				parts[glow(Vector3.new(0.6, 0.2, 0.9), CFrame.identity, LIME)] = CFrame.Angles(0, math.pi / 4 * k, 0) * CFrame.new(0, 0, -1.95)
			end
			return parts
		end,
	},
}

-- Sends a shot on its way. Returns the function that removes it.
function FX.fly(kind: string, from: Vector3, velocity: Vector3): () -> ()
	local look = FLYING[kind]
	local parts = look.build()
	local facing = CFrame.lookAt(Vector3.zero, velocity)
	local born, lastTrail = os.clock(), 0
	local lasts = (Config :: any)[kind].life + 0.2
	local connection: RBXScriptConnection
	local function stop() -- called when it times out and again when it lands
		if not connection.Connected then
			return
		end
		connection:Disconnect()
		for part in parts do
			retire(part :: Part)
		end
	end
	local function step()
		local age = os.clock() - born
		if age > lasts then
			stop()
			return
		end
		local at = from + velocity * age
		local spin = look.spin * age
		local cf = CFrame.new(at) * facing * CFrame.Angles(spin.X, spin.Y, spin.Z)
		for part, offset in parts do
			part.CFrame = cf * offset
		end
		if os.clock() - lastTrail > 0.03 / amount() then
			lastTrail = os.clock()
			FX.ball(at, look.trail, look.width, 0.35)
		end
	end
	connection = RunService.RenderStepped:Connect(step)
	step()
	return stop
end

function FX.frost(from: Vector3, to: Vector3)
	rod(from, to, 0.16, ICE, 0.14)
	rod(from, to, 0.05, WHITE, 0.2)
	FX.ball(to, ICE, 0.8, 0.18)
	FX.chunks(to, ICE, 2, 10)
end

-- A block of ice around someone, until it shatters.
function FX.ice(at: Vector3, seconds: number)
	local block = glow(Vector3.new(4.6, 7, 4.6), CFrame.new(at) * CFrame.Angles(0, math.random() * 3, 0), ICE)
	block.Material = Enum.Material.Ice
	block.Transparency = 0.35
	FX.ring(at - Vector3.new(0, 2.5, 0), WHITE, 7, 0.4)
	task.delay(seconds, function()
		retire(block)
		FX.chunks(at, ICE, 26, 26)
		FX.ball(at, WHITE, 4, 0.25)
	end)
end

-- A warning that closes in on the spot, then a beam from the sky.
function FX.strike(at: Vector3, seconds: number)
	local color, radius = Config.Weapons.Orbital.color, Config.Orbital.radius
	local upright = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local closing = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for i, width in { radius * 2, radius } do
		local disc = glow(Vector3.new(0.15 * i, width, width), upright, if i == 1 then color else WHITE, Enum.PartType.Cylinder)
		disc.Transparency = 0.65
		TweenService:Create(disc, closing, { Size = Vector3.new(0.15 * i, 1, 1), Transparency = 0.1 }):Play()
		Debris:AddItem(disc, seconds)
	end
	local thread = glow(Vector3.new(0.3, 240, 0.3), CFrame.new(at + Vector3.new(0, 120, 0)), color)
	TweenService:Create(thread, closing, { Size = Vector3.new(1, 240, 1) }):Play()
	Debris:AddItem(thread, seconds)
	task.delay(seconds, function()
		for i, width in { radius * 1.3, radius * 0.7 } do
			local beam = glow(Vector3.new(240, width, width), upright * CFrame.new(120, 0, 0), if i == 1 then color else WHITE, Enum.PartType.Cylinder)
			beam.Transparency = if i == 1 then 0.35 else 0
			fade(beam, 0.75, { Size = Vector3.new(240, 0.2, 0.2) })
		end
		FX.explosion(at, color, radius)
	end)
end

-- The hole itself: matter spirals in until it bursts.
function FX.hole(at: Vector3, time: number)
	local core = glow(Vector3.one, CFrame.new(at), Color3.new(0, 0, 0), Enum.PartType.Ball)
	core.Material = Enum.Material.SmoothPlastic
	TweenService:Create(core, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = Vector3.one * 7 }):Play()
	local halo = glow(Vector3.one * 9.5, CFrame.new(at), Color3.fromRGB(200, 80, 255), Enum.PartType.Ball)
	halo.Material = Enum.Material.ForceField
	local bits = {}
	local total = math.ceil(46 * amount())
	for i = 1, total do
		bits[i] = glow(Vector3.new(0.35, 0.35, 2.2), CFrame.new(at), if i % 3 == 0 then WHITE else Color3.fromHSV(0.72 + math.random() * 0.18, 0.8, 1))
	end
	local born = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local age = os.clock() - born
		if age >= time then
			connection:Disconnect()
			for _, bit in bits do
				retire(bit)
			end
			retire(core)
			retire(halo)
			return
		end
		for i, bit in bits do
			local phase = (i / total + age * 1.5) % 1
			local radius = 3.5 + (1 - phase) * 17
			local angle = i * 2.4 + age * (5 + phase * 9)
			local height = math.sin(i * 1.7) * radius * 0.22
			local position = at + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
			bit.CFrame = CFrame.lookAt(position, position + Vector3.new(-math.sin(angle), 0, math.cos(angle)))
		end
		halo.Size = Vector3.one * (9.5 + math.sin(age * 30) * 0.8)
	end)
end

function FX.number(at: Vector3, damage: number, head: boolean, dead: boolean)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at + Vector3.new((math.random() - 0.5) * 3, 2 + math.random(), (math.random() - 0.5) * 3)
	spot.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(160, 60)
	board.AlwaysOnTop = true
	board.Parent = spot
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBlack
	text.Text = if head then damage .. "!" else tostring(damage)
	text.TextSize = if dead then 46 elseif head or damage >= 50 then 38 else 24
	text.TextColor3 = if dead then Color3.fromRGB(255, 60, 90) elseif head then Color3.fromRGB(255, 220, 40) else WHITE
	text.TextStrokeTransparency = 0.2
	text.Parent = board
	board.StudsOffset = Vector3.zero
	TweenService:Create(board, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(spot, 0.75)
end

-- Tints the screen while raging.
function FX.setRage(on: boolean)
	TweenService:Create(grade, TweenInfo.new(0.3), {
		Saturation = if on then 0.55 else 0,
		Contrast = if on then 0.18 else 0,
		TintColor = if on then Color3.fromRGB(255, 215, 235) else WHITE,
	}):Play()
end

function FX.start()
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = workspace
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "RageGrade"
	grade.Parent = Lighting
	if GuiService.ReducedMotionEnabled then -- the player's own Roblox setting
		FX.level = #LEVELS
	end
	Input.on("Effects", function()
		FX.level = FX.level % #LEVELS + 1
	end)

	-- Take last frame's shake off before the camera script reads the camera, then add this frame's.
	RunService:BindToRenderStep("ShakeOff", Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		camera.CFrame *= lastShake:Inverse()
		lastShake = CFrame.new()
	end)
	RunService:BindToRenderStep("ShakeOn", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		-- Recoil really moves the aim, then most of it settles back by itself.
		local up = recoil * math.min(dt * 22, 1)
		local down = settle * math.min(dt * 5, 1)
		recoil -= up
		settle += up * 0.8 - down
		camera.CFrame *= CFrame.Angles(math.rad(up - down), 0, 0)
		FX.aim = camera.CFrame
		shake = math.max(0, shake - dt * (1.5 + shake * 4))
		kick *= math.exp(-dt * 9)
		local t = os.clock() * 28
		local s = shake * shake * 0.045
		lastShake = CFrame.Angles(math.noise(t, 0) * s, math.noise(0, t) * s, math.noise(t, t) * s * 1.6)
		camera.CFrame *= lastShake
		camera.FieldOfView += (BASE_FOV + kick + FX.fovBonus - camera.FieldOfView) * math.min(dt * 18, 1)
	end)
	RunService.RenderStepped:Connect(stepChunks)

	local arena = workspace:WaitForChild("Arena")
	local crystal = arena:WaitForChild("Glow"):WaitForChild("Crystal", 10) :: BasePart?
	if crystal then
		local home = crystal.CFrame
		RunService.RenderStepped:Connect(function()
			local t = os.clock()
			crystal.CFrame = CFrame.new(0, math.sin(t) * 1.5, 0) * CFrame.new(home.Position) * CFrame.Angles(0, t, 0) * home.Rotation
			crystal.Color = Color3.fromHSV(t * 0.06 % 1, 0.8, 1)
		end)
	end
end

return FX
