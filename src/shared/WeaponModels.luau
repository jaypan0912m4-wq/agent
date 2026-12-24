--!strict
-- Builds the guns out of parts. The barrel points along -Z and the origin is the grip.
export type Piece = { part: BasePart, offset: CFrame, spin: number }
export type Gun = { model: Model, pieces: { Piece }, muzzle: CFrame }

local DARK = Color3.fromRGB(84, 88, 112)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PEARL = Color3.fromRGB(170, 165, 200)
local GOLD = Color3.fromRGB(255, 196, 40)
local CYAN = Color3.fromRGB(0, 229, 255)
local RED = Color3.fromRGB(190, 30, 24)
local FIRE = Color3.fromRGB(255, 120, 20)
local PURPLE = Color3.fromRGB(170, 60, 255)

type Add = (size: Vector3, offset: CFrame, color: Color3, look: ("Neon" | "Metal" | "Glass")?, spin: number?, ball: boolean?) -> ()

local at, turn = CFrame.new, CFrame.Angles
local v = Vector3.new

local BUILD: { [string]: (add: Add) -> CFrame } = {
	Thunder = function(add)
		add(v(0.5, 0.6, 2.2), at(0, 0.1, -0.6), DARK)
		add(v(0.3, 0.8, 0.4), at(0, -0.45, 0) * turn(0.3, 0, 0), DARK)
		add(v(0.35, 0.9, 0.5), at(0, -0.5, -0.9), GOLD)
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
	Dragon = function(add)
		add(v(0.7, 0.75, 1.9), at(0, 0.1, -0.5), RED)
		add(v(0.32, 0.8, 0.4), at(0, -0.5, 0.1) * turn(0.3, 0, 0), DARK)
		add(v(0.85, 0.35, 1.5), at(0, 0.45, -2) * turn(0.1, 0, 0), RED) -- upper jaw
		add(v(0.75, 0.22, 1.2), at(0, -0.22, -1.9) * turn(-0.22, 0, 0), RED) -- lower jaw
		add(v(0.45, 0.35, 1.1), at(0, 0.12, -1.7), FIRE, "Neon") -- throat
		for _, x in { -1, 1 } do
			add(v(0.16, 0.16, 0.2), at(x * 0.36, 0.7, -1.75), Color3.fromRGB(255, 255, 90), "Neon") -- eyes
			add(v(0.14, 0.14, 1), at(x * 0.36, 0.95, -0.7) * turn(-0.6, x * 0.3, 0), GOLD) -- horns
			for i = 0, 2 do -- teeth
				add(v(0.09, 0.24, 0.09), at(x * 0.34, 0.2, -2.6 + i * 0.35), WHITE)
			end
			add(v(0.06, 0.6, 1), at(x * 0.55, 0.35, -0.3) * turn(0, 0, -x * 0.9), FIRE, "Neon") -- wings
		end
		for i = 0, 3 do -- spine
			add(v(0.1, 0.3, 0.22), at(0, 0.62, 0.3 - i * 0.38) * turn(-0.5, 0, 0), GOLD)
		end
		return at(0, 0.12, -2.8)
	end,
	BlackHole = function(add)
		add(v(0.8, 0.8, 1.4), at(0, 0.1, -0.3), DARK)
		add(v(0.32, 0.8, 0.4), at(0, -0.6, 0.1) * turn(0.3, 0, 0), DARK)
		add(v(1, 1, 1), at(0, 0.2, -1.8), PURPLE, "Glass", 3, true)
		add(v(0.72, 0.72, 0.72), at(0, 0.2, -1.8), BLACK, nil, nil, true)
		for i = 0, 7 do -- accretion ring
			local a = turn(0, 0, math.pi / 4 * i)
			add(v(0.42, 0.08, 0.14), at(0, 0.2, -1.8) * a * at(0, 0.78, 0), if i % 2 == 0 then PURPLE else Color3.fromRGB(255, 90, 230), "Neon", 7)
		end
		for i = 0, 2 do -- prongs
			local a = turn(0, 0, math.pi * 2 / 3 * i)
			add(v(0.16, 0.16, 2), at(0, 0.2, -2.2) * a * at(0, 0.62, 0), DARK)
			add(v(0.18, 0.18, 0.4), at(0, 0.2, -3.3) * a * at(0, 0.56, 0), PURPLE, "Neon")
		end
		return at(0, 0.2, -3.5)
	end,
	Rainbow = function(add)
		add(v(0.55, 0.7, 1.8), at(0, 0.05, -0.3), PEARL)
		add(v(0.32, 0.8, 0.4), at(0, -0.55, 0.1) * turn(0.3, 0, 0), DARK)
		add(v(0.16, 0.2, 3.6), at(0, 0.55, -2.5), PEARL)
		add(v(0.16, 0.2, 3.6), at(0, -0.15, -2.5), PEARL)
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
}

local WeaponModels = {}

function WeaponModels.build(id: string): Gun
	local model = Instance.new("Model")
	model.Name = id
	local pieces: { Piece } = {}
	local muzzle = BUILD[id](function(size, offset, color, look, spin, ball)
		local part = Instance.new("Part")
		part.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
		part.Size = size
		part.Color = color
		part.Material = if look == "Neon"
			then Enum.Material.Neon
			elseif look == "Glass" then Enum.Material.ForceField
			else Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Reflectance = if look then 0 else 0.12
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
