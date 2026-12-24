--!strict
-- Builds the guns out of parts. The barrel points along -Z and the origin is the grip.
export type Piece = { part: BasePart, offset: CFrame, spin: number }
export type Gun = { model: Model, pieces: { Piece }, muzzle: CFrame }

local DARK = Color3.fromRGB(84, 88, 112)
local STEEL = Color3.fromRGB(138, 144, 172)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PEARL = Color3.fromRGB(170, 165, 200)
local BONE = Color3.fromRGB(235, 225, 200)
local GOLD = Color3.fromRGB(255, 196, 40)
local CYAN = Color3.fromRGB(0, 229, 255)
local RED = Color3.fromRGB(235, 48, 36)
local STONE = Color3.fromRGB(120, 108, 160)
-- Deeper than they look in play: neon and the bright exposure push these towards yellow and pink.
local FIRE = Color3.fromRGB(255, 60, 5)
local PURPLE = Color3.fromRGB(100, 25, 255)
local ICE = Color3.fromRGB(90, 200, 255)
local FROST = Color3.fromRGB(150, 205, 240)
local LIME = Color3.fromRGB(130, 255, 20)
local SOLAR = Color3.fromRGB(40, 70, 210)

-- The material is a name from Enum.Material. These show a pattern even on a part this small.
type Add = (size: Vector3, offset: CFrame, color: Color3, material: string?, spin: number?, ball: boolean?) -> ()

local at, turn = CFrame.new, CFrame.Angles
local v = Vector3.new

local function grip(add: Add, y: number, z: number)
	add(v(0.32, 0.8, 0.4), at(0, y, z) * turn(0.3, 0, 0), DARK, "Carpet")
end
-- A thin line set into the surface, through each point in turn.
local function inlay(add: Add, points: { Vector3 }, width: number, color: Color3, material: string)
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		add(v(width, width, (b - a).Magnitude + width * 0.6), CFrame.lookAt((a + b) / 2, b), color, material)
	end
end
-- The end facing the player: a bolted plate around a glowing core.
local function backPlate(add: Add, y: number, z: number, width: number, height: number, plate: Color3, core: Color3)
	add(v(width + 0.06, height + 0.06, 0.08), at(0, y, z), plate, "DiamondPlate")
	add(v(width * 0.56, height * 0.56, 0.04), at(0, y, z + 0.04), core, "Neon")
	add(v(width * 0.4, height * 0.4, 0.05), at(0, y, z + 0.05), plate)
	for _, x in { -1, 1 } do
		for _, up in { -1, 1 } do
			add(v(0.07, 0.07, 0.05), at(x * width * 0.4, y + up * height * 0.4, z + 0.05), GOLD)
		end
	end
end

local BUILD: { [string]: (add: Add) -> CFrame } = {
	-- Tread plate and vents
	Thunder = function(add)
		add(v(0.5, 0.6, 2.2), at(0, 0.1, -0.6), STEEL, "DiamondPlate")
		backPlate(add, 0.1, 0.5, 0.5, 0.6, DARK, CYAN)
		grip(add, -0.45, 0)
		add(v(0.35, 0.9, 0.5), at(0, -0.5, -0.9), GOLD, "DiamondPlate")
		for _, y in { -0.35, -0.7 } do
			add(v(0.39, 0.07, 0.54), at(0, y, -0.9), DARK)
		end
		for _, z in { 0.25, -1.55 } do -- bands around the body
			add(v(0.57, 0.67, 0.12), at(0, 0.1, z), DARK)
		end
		for i = 0, 5 do -- rail along the top
			add(v(0.2, 0.08, 0.12), at(0, 0.43, 0.05 - i * 0.24), DARK)
		end
		for _, x in { -0.26, 0.26 } do -- a lightning bolt down each side
			inlay(add, { v(x, 0.3, 0.1), v(x, 0, -0.25), v(x, 0.18, -0.35), v(x, -0.08, -0.8), v(x, 0.22, -0.9), v(x, 0, -1.4) }, 0.05, CYAN, "Neon")
		end
		for _, x in { -0.14, 0.14 } do
			add(v(0.12, 0.12, 2.2), at(x, 0.2, -2.6), CYAN, "Neon")
		end
		add(v(0.18, 0.18, 2), at(0, 0.34, -2.5), DARK)
		for i = 0, 2 do -- coils that spin around the barrels
			local z = -1.9 - i * 0.6
			for k = 0, 3 do
				local a = turn(0, 0, math.pi / 2 * k + i * 0.4)
				add(v(0.5, 0.1, 0.16), at(0, 0.2, z) * a * at(0, 0.42, 0), if k % 2 == 0 then CYAN else GOLD, "Neon", 9)
			end
		end
		for _, x in { -1, 1 } do -- lightning fins
			add(v(0.06, 0.42, 0.7), at(x * 0.36, 0.4, -0.5) * turn(-0.5, 0, -x * 0.5), GOLD, "Neon")
			add(v(0.06, 0.32, 0.5), at(x * 0.36, 0.36, -1.2) * turn(-0.5, 0, -x * 0.5), CYAN, "Neon")
		end
		return at(0, 0.2, -3.8)
	end,
	-- Scales over molten rock
	Dragon = function(add)
		add(v(0.7, 0.75, 1.9), at(0, 0.1, -0.5), RED, "RoofShingles")
		backPlate(add, 0.1, 0.45, 0.7, 0.75, Color3.fromRGB(150, 40, 34), FIRE)
		grip(add, -0.5, 0.1)
		add(v(0.85, 0.35, 1.5), at(0, 0.45, -2) * turn(0.1, 0, 0), RED, "RoofShingles") -- upper jaw
		add(v(0.75, 0.22, 1.2), at(0, -0.22, -1.9) * turn(-0.22, 0, 0), RED, "RoofShingles") -- lower jaw
		add(v(0.45, 0.35, 1.1), at(0, 0.12, -1.7), FIRE, "Neon") -- throat
		for _, x in { -1, 1 } do
			add(v(0.04, 0.34, 1.6), at(x * 0.36, -0.06, -0.5), DARK, "Basalt") -- dark flank, cracked by fire
			local side = x * 0.38
			inlay(add, { v(side, 0.07, 0.25), v(side, -0.17, 0), v(side, 0.05, -0.3), v(side, -0.18, -0.6), v(side, 0.06, -0.9), v(side, -0.14, -1.25) }, 0.05, FIRE, "Neon")
			for _, y in { 0.13, -0.25 } do
				add(v(0.06, 0.05, 1.66), at(x * 0.36, y, -0.5), GOLD)
			end
			for i = 0, 4 do -- raised scales along the shoulders
				add(v(0.2, 0.08, 0.36), at(x * 0.24, 0.51, 0.25 - i * 0.34) * turn(0.28, 0, -x * 0.25), Color3.fromRGB(170, 28, 24), "Slate")
			end
			add(v(0.16, 0.16, 0.2), at(x * 0.36, 0.7, -1.75), Color3.fromRGB(255, 255, 90), "Neon") -- eyes
			add(v(0.14, 0.14, 1), at(x * 0.36, 0.95, -0.7) * turn(-0.6, x * 0.3, 0), BONE, "Slate") -- horns
			for i = 0, 2 do -- teeth
				add(v(0.09, 0.24, 0.09), at(x * 0.34, 0.2, -2.6 + i * 0.35), BONE)
			end
			add(v(0.06, 0.6, 1), at(x * 0.55, 0.35, -0.3) * turn(0, 0, -x * 0.9), FIRE, "Neon") -- wings
		end
		for i = 0, 3 do -- spine
			add(v(0.1, 0.3, 0.22), at(0, 0.62, 0.3 - i * 0.38) * turn(-0.5, 0, 0), GOLD)
		end
		return at(0, 0.12, -2.8)
	end,
	-- Volcanic rock split by glowing cracks
	BlackHole = function(add)
		add(v(0.8, 0.8, 1.4), at(0, 0.1, -0.3), STONE, "Basalt")
		backPlate(add, 0.1, 0.4, 0.8, 0.8, DARK, PURPLE)
		grip(add, -0.6, 0.1)
		for _, z in { 0.2, -0.95 } do
			add(v(0.88, 0.88, 0.1), at(0, 0.1, z), STEEL, "DiamondPlate")
		end
		for _, x in { -0.405, 0.405 } do
			inlay(add, { v(x, 0.35, 0.1), v(x, 0.1, -0.1), v(x, 0.25, -0.35), v(x, -0.1, -0.55), v(x, 0.1, -0.9) }, 0.05, PURPLE, "Neon")
			inlay(add, { v(x, 0.1, -0.1), v(x, -0.2, -0.2) }, 0.04, PURPLE, "Neon")
		end
		inlay(add, { v(-0.3, 0.505, 0.1), v(0, 0.505, -0.15), v(-0.12, 0.505, -0.45), v(0.25, 0.505, -0.9) }, 0.05, PURPLE, "Neon")
		inlay(add, { v(0, 0.505, -0.15), v(0.3, 0.505, 0) }, 0.04, PURPLE, "Neon")
		add(v(1, 1, 1), at(0, 0.2, -1.8), PURPLE, "ForceField", 3, true)
		add(v(0.72, 0.72, 0.72), at(0, 0.2, -1.8), BLACK, "SmoothPlastic", nil, true)
		for i = 0, 7 do -- accretion ring
			local a = turn(0, 0, math.pi / 4 * i)
			add(v(0.42, 0.08, 0.14), at(0, 0.2, -1.8) * a * at(0, 0.78, 0), if i % 2 == 0 then PURPLE else Color3.fromRGB(255, 90, 230), "Neon", 7)
		end
		for i = 0, 2 do -- prongs
			local a = turn(0, 0, math.pi * 2 / 3 * i)
			add(v(0.16, 0.16, 2), at(0, 0.2, -2.2) * a * at(0, 0.62, 0), STONE, "Basalt")
			add(v(0.18, 0.18, 0.4), at(0, 0.2, -3.3) * a * at(0, 0.56, 0), PURPLE, "Neon")
		end
		return at(0, 0.2, -3.5)
	end,
	-- Pearl, gold trim and rainbow bands
	Rainbow = function(add)
		add(v(0.55, 0.7, 1.8), at(0, 0.05, -0.3), PEARL, "Foil")
		backPlate(add, 0.05, 0.6, 0.55, 0.7, PEARL, Color3.fromRGB(255, 90, 190))
		grip(add, -0.55, 0.1)
		for i = 0, 6 do -- one band per colour, wrapped around the body
			add(v(0.58, 0.73, 0.06), at(0, 0.05, 0.42 - i * 0.24), Color3.fromHSV(i / 7, 0.85, 1), "Neon")
		end
		for _, x in { -0.28, 0.28 } do
			for _, y in { 0.4, -0.3 } do -- gold edges
				add(v(0.06, 0.06, 1.84), at(x, y, -0.3), GOLD)
			end
		end
		for _, y in { 0.55, -0.15 } do
			add(v(0.16, 0.2, 3.6), at(0, y, -2.5), PEARL, "DiamondPlate")
			for i = 0, 3 do
				add(v(0.22, 0.26, 0.08), at(0, y, -1.1 - i * 0.95), GOLD)
			end
		end
		for i = 0, 6 do
			add(v(0.34, 0.5, 0.36), at(0, 0.2, -1.4 - i * 0.44), Color3.fromHSV(i / 7, 0.85, 1), "Neon")
		end
		for i = 0, 3 do -- crystals orbiting the tip
			local a = turn(0, 0, math.pi / 2 * i)
			add(v(0.16, 0.16, 0.7), at(0, 0.2, -4.2) * a * at(0, 0.5, 0) * turn(0.3, 0, 0.7), Color3.fromHSV(i / 4, 0.6, 1), "Neon", 5)
		end
		for _, x in { -1, 1 } do
			add(v(0.06, 0.5, 1.3), at(x * 0.45, 0.5, -0.2) * turn(-0.3, 0, -x * 0.7), Color3.fromRGB(255, 60, 160), "Neon")
		end
		return at(0, 0.2, -4.6)
	end,
	-- Crystals growing out of frosted metal
	Frost = function(add)
		add(v(0.5, 0.55, 2), at(0, 0.1, -0.5), FROST, "Slate")
		backPlate(add, 0.1, 0.5, 0.5, 0.55, FROST, ICE)
		grip(add, -0.45, 0)
		add(v(0.36, 0.7, 0.5), at(0, -0.42, -1), ICE, "Glacier") -- a tank of cold
		for _, z in { 0.2, -1.4 } do
			add(v(0.57, 0.62, 0.12), at(0, 0.1, z), DARK)
		end
		for _, x in { -0.26, 0.26 } do -- a snowflake on each side
			for k = 0, 2 do
				add(v(0.04, 0.44, 0.05), at(x, 0.1, -0.55) * turn(math.pi / 3 * k, 0, 0), WHITE, "Neon")
			end
		end
		add(v(0.26, 0.26, 1.9), at(0, 0.2, -2.3), FROST, "Glacier")
		for i = 0, 9 do -- crystals twisting along the barrel
			add(v(0.13, 0.4 + i % 3 * 0.16, 0.13), at(0, 0.2, -1.5 - i * 0.17) * turn(0, 0, i * 2.2) * at(0, 0.28, 0) * turn(-0.5, 0, 0), ICE, if i % 2 == 0 then "Neon" else "Ice")
		end
		for k = 0, 5 do -- spinning star at the tip
			add(v(0.07, 0.55, 0.07), at(0, 0.2, -3.2) * turn(0, 0, math.pi / 3 * k) * at(0, 0.3, 0), if k % 2 == 0 then WHITE else ICE, "Neon", 8)
		end
		return at(0, 0.2, -3.5)
	end,
	-- A star-shaped launch tube with warning stripes and a meteor waiting inside
	Rocket = function(add)
		for i = 0, 1 do
			add(v(0.76, 0.76, 2.5), at(0, 0.2, -0.85) * turn(0, 0, math.pi / 4 * i), STEEL, "DiamondPlate")
		end
		backPlate(add, 0.2, 0.44, 0.8, 0.8, DARK, FIRE)
		grip(add, -0.55, 0)
		for i = 0, 4 do
			add(v(0.8, 0.8, 0.14), at(0, 0.2, 0.15 - i * 0.48), if i % 2 == 0 then GOLD else RED, "Slate")
		end
		add(v(0.62, 0.62, 0.62), at(0, 0.2, -2.15), FIRE, "Neon", nil, true)
		for k = 0, 7 do -- crown around the mouth
			add(v(0.3, 0.14, 0.34), at(0, 0.2, -2.2) * turn(0, 0, math.pi / 4 * k) * at(0, 0.58, 0) * turn(0.4, 0, 0), if k % 2 == 0 then GOLD else FIRE, "Neon", 4)
		end
		for _, x in { -1, 1 } do
			add(v(0.07, 0.5, 0.8), at(x * 0.56, 0.5, 0) * turn(-0.4, 0, -x * 0.7), FIRE, "Neon") -- tail fins
			add(v(0.14, 0.14, 1.1), at(x * 0.52, -0.05, -1), DARK) -- side rails
			for i = 0, 2 do -- spare shells
				add(v(0.16, 0.16, 0.3), at(x * 0.6, 0.12, -0.65 - i * 0.36), GOLD, "Neon")
			end
		end
		add(v(0.12, 0.2, 0.5), at(0, 0.84, -0.6), DARK) -- sight
		add(v(0.05, 0.05, 0.52), at(0, 0.95, -0.6), RED, "Neon")
		return at(0, 0.2, -2.6)
	end,
	-- Hazard paint and a blade that never stops
	Saw = function(add)
		add(v(0.6, 0.6, 1.8), at(0, 0.1, -0.4), GOLD, "DiamondPlate")
		backPlate(add, 0.1, 0.54, 0.6, 0.6, DARK, LIME)
		grip(add, -0.45, 0.1)
		for _, x in { -1, 1 } do
			for i = 0, 3 do -- hazard stripes
				add(v(0.04, 0.58, 0.16), at(x * 0.305, 0.1, 0.3 - i * 0.42) * turn(0.5, 0, 0), Color3.fromRGB(40, 40, 52), "Slate")
			end
			add(v(0.14, 0.16, 1.5), at(x * 0.36, 0.2, -1.7), STEEL, "DiamondPlate") -- fork
			add(v(0.05, 0.05, 1.5), at(x * 0.45, 0.2, -1.7), LIME, "Neon")
		end
		add(v(0.4, 0.3, 0.8), at(0, 0.52, -0.4), DARK, "DiamondPlate") -- engine
		for i = 0, 2 do -- exhausts
			add(v(0.12, 0.34, 0.12), at(0, 0.76, -0.15 - i * 0.25) * turn(-0.4, 0, 0), STEEL, "CorrodedMetal")
		end
		for k = 0, 2 do -- blade
			add(v(1.05, 1.05, 0.07), at(0, 0.2, -2.2) * turn(0, 0, math.pi / 6 * k), STEEL, "DiamondPlate", 16)
		end
		for k = 0, 9 do
			add(v(0.14, 0.32, 0.09), at(0, 0.2, -2.2) * turn(0, 0, math.pi / 5 * k) * at(0, 0.8, 0) * turn(0, 0, 0.6), LIME, "Neon", 16)
		end
		add(v(0.34, 0.34, 0.34), at(0, 0.2, -2.25), LIME, "Neon", nil, true)
		return at(0, 0.2, -2.6)
	end,
	-- A satellite: solar wings, gold foil and a tiny planet to aim at
	Orbital = function(add)
		add(v(0.5, 0.6, 1.7), at(0, 0.1, -0.35), PEARL, "DiamondPlate")
		backPlate(add, 0.1, 0.54, 0.5, 0.6, DARK, SOLAR)
		grip(add, -0.5, 0.1)
		for _, z in { 0.25, -0.95 } do
			add(v(0.56, 0.66, 0.14), at(0, 0.1, z), GOLD, "Foil")
		end
		for _, x in { -1, 1 } do
			local wing = at(x * 0.6, 0.3, -0.4) * turn(0, 0, x * 0.35)
			add(v(0.72, 0.04, 0.95), wing, SOLAR, "CeramicTiles")
			for i = -1, 1 do -- cells
				add(v(0.72, 0.05, 0.03), wing * at(0, 0.01, i * 0.31), CYAN, "Neon")
			end
			add(v(0.04, 0.07, 0.99), wing * at(x * 0.36, 0, 0), GOLD)
			add(v(0.04, 0.34, 0.04), at(x * 0.12, 0.55, 0.1) * turn(0, 0, -x * 0.3), STEEL) -- aerials
			add(v(0.09, 0.09, 0.09), at(x * 0.17, 0.73, 0.1), RED, "Neon", nil, true)
		end
		add(v(0.22, 0.22, 1.2), at(0, 0.2, -1.6), STEEL, "DiamondPlate")
		add(v(0.8, 0.8, 0.8), at(0, 0.2, -2.6), SOLAR, "ForceField", nil, true)
		add(v(0.46, 0.46, 0.46), at(0, 0.2, -2.6), CYAN, "Neon", nil, true)
		for k = 0, 7 do -- orbit
			add(v(0.34, 0.06, 0.06), at(0, 0.2, -2.6) * turn(0, 0, math.pi / 4 * k) * at(0, 0.62, 0), if k % 2 == 0 then WHITE else SOLAR, "Neon", 5)
		end
		for k = 0, 2 do -- claws holding the planet
			add(v(0.12, 0.12, 1.3), at(0, 0.2, -2.3) * turn(0, 0, math.pi * 2 / 3 * k) * at(0, 0.5, 0) * turn(-0.12, 0, 0), GOLD, "Foil")
		end
		return at(0, 0.2, -3.2)
	end,
}

local WeaponModels = {}

function WeaponModels.build(id: string): Gun
	local model = Instance.new("Model")
	model.Name = id
	local pieces: { Piece } = {}
	local muzzle = BUILD[id](function(size, offset, color, material, spin, ball)
		local part = Instance.new("Part")
		part.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
		part.Size = size
		part.Color = color
		part.Material = (Enum.Material :: any)[material or "Metal"]
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Reflectance = if material then 0 else 0.12
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.Parent = model
		table.insert(pieces, { part = part :: BasePart, offset = offset, spin = spin or 0 })
	end)
	return { model = model, pieces = pieces, muzzle = muzzle }
end

return WeaponModels
