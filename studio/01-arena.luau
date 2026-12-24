-- Builds the neon arena in the open place. Run in Studio's Edit mode; safe to run again.
-- The short waits only let whoever is watching see it go up piece by piece.
local Lighting = game:GetService("Lighting")

-- Colours come from the game's theme, so this stops before touching anything if the scripts are not in the place yet.
-- It loads a copy because Studio remembers the first version of a module it loads and would miss later edits.
local scripts = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local theme = scripts and scripts:FindFirstChild("Theme")
assert(theme, "Shared.Theme is missing: put the scripts from src/ into this place first, then run this again")
local Color = require(theme:Clone()).Color

local old = workspace:FindFirstChild("Arena")
if old then
	old:Destroy()
end
for _, name in { "Baseplate", "SpawnLocation" } do
	local template = workspace:FindFirstChild(name)
	if template then
		template:Destroy()
	end
end

local CYAN = Color.cyan
local PINK = Color.pink
local GOLD = Color.arenaGold
local LIME = Color.arenaLime
local QUADRANT = { CYAN, PINK, GOLD, LIME }
-- Cover, walls and floor are clearly different greys, so shapes read at a glance and the neon is only decoration.
local COVER_GREY = Color.arenaCover
local WALL_GREY = Color.arenaWall
local FLOOR_GREY = Color.arenaFloor
local TOWER_BLOCK = Color.arenaTower
local HALF = 110

local arena = Instance.new("Folder")
arena.Name = "Arena"
arena.Parent = workspace
local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = arena
	return f
end
local solid, glow, pads, spawns, skyline =
	folder("Solid"), folder("Glow"), folder("JumpPads"), folder("Spawns"), folder("Skyline")

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end
-- Each kind of thing has its own material, so walls, crates and ramps look different up close.
local function solidBlock(size: Vector3, cf: CFrame, color: Color3?, material: Enum.Material?): Part
	return block(solid, size, cf, color or COVER_GREY, material or Enum.Material.Slate)
end
local function neon(size: Vector3, cf: CFrame, color: Color3, parent: Instance?): Part
	local p = block(parent or glow, size, cf, color, Enum.Material.Neon)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end
-- Four glowing strips around the top edge of a box.
local function trim(size: Vector3, cf: CFrame, color: Color3)
	local y = size.Y / 2
	for _, s in { -1, 1 } do
		neon(Vector3.new(size.X + 0.3, 0.3, 0.3), cf * CFrame.new(0, y, s * size.Z / 2), color)
		neon(Vector3.new(0.3, 0.3, size.Z + 0.3), cf * CFrame.new(s * size.X / 2, y, 0), color)
	end
end

-- A bright, neutral moon from one side: every face of a box gets its own shade, and the sky stays black.
Lighting.ClockTime = 1.6
Lighting.GeographicLatitude = 25
Lighting.Brightness = 10
Lighting.ExposureCompensation = 0.9
Lighting.Ambient = Color.arenaAmbient
Lighting.OutdoorAmbient = Color.arenaOutdoor
Lighting.EnvironmentDiffuseScale = 0
Lighting.EnvironmentSpecularScale = 0.3
local function effect(class: string): any
	local e = Lighting:FindFirstChildOfClass(class)
	if not e then
		e = Instance.new(class)
		e.Parent = Lighting
	end
	return e
end
local bloom = effect("BloomEffect")
bloom.Intensity, bloom.Size, bloom.Threshold = 0.3, 12, 2
effect("DepthOfFieldEffect").Enabled = false
effect("SunRaysEffect").Enabled = false
local grade = effect("ColorCorrectionEffect")
grade.Contrast, grade.Saturation = 0.05, 0
local air = effect("Atmosphere")
air.Density, air.Offset, air.Haze, air.Glare = 0.15, 0, 0, 0
air.Color, air.Decay = Color.arenaAir, Color.arenaAirDecay
task.wait(0.6)

-- Floor and glowing grid
solidBlock(Vector3.new(HALF * 2, 2, HALF * 2), CFrame.new(0, -1, 0), FLOOR_GREY, Enum.Material.CeramicTiles)
for i = -5, 5 do
	local color = if i == 0 then PINK else Color.arenaGrid
	neon(Vector3.new(HALF * 2, 0.06, 0.35), CFrame.new(0, 0.02, i * 20), color)
	neon(Vector3.new(0.35, 0.06, HALF * 2), CFrame.new(i * 20, 0.03, 0), color)
	task.wait(0.05)
end

-- Walls, with an invisible barrier above so nobody can jump out
for i = 0, 3 do
	local side = CFrame.Angles(0, math.rad(90 * i), 0)
	solidBlock(Vector3.new(HALF * 2 + 8, 36, 4), side * CFrame.new(0, 18, -HALF - 2), WALL_GREY, Enum.Material.Brick)
	local barrier = solidBlock(Vector3.new(HALF * 2 + 8, 110, 4), side * CFrame.new(0, 91, -HALF - 2))
	barrier.Transparency = 1
	barrier.Name = "Barrier"
	for _, y in { 6, 20, 35.5 } do
		neon(Vector3.new(HALF * 2, 0.5, 0.4), side * CFrame.new(0, y, -HALF), QUADRANT[i + 1])
	end
	task.wait(0.15)
end

-- Centre tower: platform, legs, two ramps, floating crystal
local deck = Vector3.new(44, 2, 44)
solidBlock(deck, CFrame.new(0, 15, 0), nil, Enum.Material.Concrete)
trim(deck, CFrame.new(0, 15, 0), PINK)
for _, x in { -18, 18 } do
	for _, z in { -18, 18 } do
		solidBlock(Vector3.new(5, 14, 5), CFrame.new(x, 7, z), nil, Enum.Material.Limestone)
		neon(Vector3.new(5.3, 0.5, 5.3), CFrame.new(x, 7, z), CYAN)
	end
end
task.wait(0.3)
for i = 0, 1 do
	local side = CFrame.Angles(0, math.pi * i, 0)
	local rise, run = 16, 34
	local length = math.sqrt(rise * rise + run * run)
	local pitch = math.atan2(rise, run)
	-- The surface runs from the deck edge (y = 16, z = 22) down to the floor (z = 56).
	local cf = side * CFrame.new(0, rise / 2, 22 + run / 2) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, -0.5, 0)
	solidBlock(Vector3.new(14, 1, length + 0.6), cf, nil, Enum.Material.WoodPlanks)
	for _, x in { -7, 7 } do
		neon(Vector3.new(0.4, 0.5, length), cf * CFrame.new(x, 0.5, 0), GOLD)
	end
	task.wait(0.25)
end
for _, x in { -12, 12 } do
	local size = Vector3.new(3, 5, 14)
	solidBlock(size, CFrame.new(x, 18.5, 0))
	trim(size, CFrame.new(x, 18.5, 0), CYAN)
end
local crystal = neon(Vector3.new(7, 7, 7), CFrame.new(0, 38, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35)), PINK)
crystal.Name = "Crystal"
crystal.Transparency = 0.15
local crystalLight = Instance.new("PointLight")
crystalLight.Color, crystalLight.Range, crystalLight.Brightness = PINK, 34, 0.8
crystalLight.Parent = crystal
task.wait(0.3)

local function jumpPad(position: Vector3, color: Color3)
	local pad = neon(Vector3.new(8, 0.6, 8), CFrame.new(position + Vector3.new(0, 0.3, 0)), color, pads)
	pad.Name = "JumpPad"
	pad.Transparency = 0.25
	neon(Vector3.new(4, 0.7, 4), CFrame.new(position + Vector3.new(0, 0.35, 0)), Color.white)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, 18, 2
	light.Parent = pad
end
jumpPad(Vector3.new(32, 0, 0), CYAN)
jumpPad(Vector3.new(-32, 0, 0), CYAN)

-- One corner's layout, turned four times. Each corner has its own colour.
local COVER = {
	{ Vector3.new(14, 7, 4), Vector3.new(40, 0, 28), 0 },
	{ Vector3.new(4, 7, 14), Vector3.new(58, 0, 44), 20 },
	{ Vector3.new(8, 10, 8), Vector3.new(36, 0, 62), 45 },
	{ Vector3.new(16, 5, 4), Vector3.new(86, 0, 26), 90 },
	{ Vector3.new(6, 5, 6), Vector3.new(22, 0, 86), 15 },
	{ Vector3.new(12, 8, 4), Vector3.new(98, 0, 48), 0 },
}
for i = 0, 3 do
	local turn = CFrame.Angles(0, math.rad(90 * i), 0)
	local color = QUADRANT[i + 1]
	for _, c in COVER do
		local size, at, yaw = c[1] :: Vector3, c[2] :: Vector3, c[3] :: number
		local cf = turn * CFrame.new(at + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw), 0)
		solidBlock(size, cf, nil, if size.X == size.Z then Enum.Material.CorrodedMetal else nil) -- square ones are rusty crates
		trim(size, cf, color)
		task.wait(0.05)
	end
	local top = Vector3.new(30, 2, 30)
	local topCf = turn * CFrame.new(80, 11, 80)
	solidBlock(top, topCf, nil, Enum.Material.Concrete)
	trim(top, topCf, color)
	for _, x in { -12, 12 } do
		for _, z in { -12, 12 } do
			solidBlock(Vector3.new(3, 10, 3), turn * CFrame.new(80 + x, 5, 80 + z), nil, Enum.Material.Limestone)
		end
	end
	local rail = Vector3.new(14, 4, 2)
	solidBlock(rail, turn * CFrame.new(70, 14, 70) * CFrame.Angles(0, math.rad(45), 0))
	jumpPad((turn * CFrame.new(58, 0, 82)).Position, color)
	task.wait(0.15)
end

-- Spawn points face the centre
for i = 0, 3 do
	local turn = CFrame.Angles(0, math.rad(90 * i), 0)
	for _, at in { Vector3.new(98, 3, 98), Vector3.new(0, 3, 98), Vector3.new(66, 3, 14) } do
		local here = (turn * CFrame.new(at)).Position
		local marker = neon(
			Vector3.new(4, 1, 4),
			CFrame.lookAt(here, Vector3.new(0, here.Y, 0)),
			QUADRANT[i + 1],
			spawns
		)
		marker.Name = "Spawn"
		marker.Transparency = 1
	end
end

-- City skyline outside the walls
local rng = Random.new(7)
for i = 1, 36 do
	local angle = i / 36 * math.pi * 2
	local distance = rng:NextNumber(190, 270)
	local height = rng:NextNumber(50, 170)
	local width = rng:NextNumber(18, 34)
	local cf = CFrame.new(math.cos(angle) * distance, height / 2 - 6, math.sin(angle) * distance)
		* CFrame.Angles(0, -angle, 0)
	block(skyline, Vector3.new(width, height, width), cf, TOWER_BLOCK, Enum.Material.SmoothPlastic)
	local color = QUADRANT[rng:NextInteger(1, 4)]
	neon(Vector3.new(width + 0.4, 0.8, width + 0.4), cf * CFrame.new(0, height / 2 - 3, 0), color, skyline)
	neon(Vector3.new(0.6, height * 0.8, 0.6), cf * CFrame.new(-width / 2, 0, width / 4), color, skyline)
	if i % 3 == 0 then
		task.wait(0.05)
	end
end

local StarterPlayer = game:GetService("StarterPlayer")
StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
StarterPlayer.CharacterWalkSpeed = 26
StarterPlayer.CharacterUseJumpPower = false
StarterPlayer.CharacterJumpHeight = 9
game:GetService("Players").CharacterAutoLoads = false

return `{#arena:GetDescendants()} arena objects built`
