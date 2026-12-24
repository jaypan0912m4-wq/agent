--!strict
-- Every number worth tuning lives here. The server reads its own copy, so editing it in a client changes nothing.
export type WeaponId = "Thunder" | "Dragon" | "BlackHole" | "Rainbow" | "Frost" | "Rocket" | "Saw" | "Orbital"
export type Weapon = {
	name: string,
	slot: number,
	color: Color3,
	accent: Color3,
	interval: number, -- seconds between shots
	mag: number,
	reload: number,
	damage: number,
	range: number,
	headMultiplier: number,
	recoil: number, -- degrees
	shake: number,
}

local Config = {}

Config.Order = { "Thunder", "Dragon", "BlackHole", "Rainbow", "Frost", "Rocket", "Saw", "Orbital" } :: { WeaponId }

Config.Weapons = {
	Thunder = {
		name = "雷神機槍",
		slot = 1,
		color = Color3.fromRGB(0, 229, 255),
		accent = Color3.fromRGB(255, 240, 120),
		interval = 0.075,
		mag = 60,
		reload = 1.3,
		damage = 9,
		range = 300,
		headMultiplier = 1.7,
		recoil = 0.35,
		shake = 0.12,
	},
	Dragon = {
		name = "火龍霰彈槍",
		slot = 2,
		color = Color3.fromRGB(255, 96, 20),
		accent = Color3.fromRGB(255, 210, 40),
		interval = 0.7,
		mag = 6,
		reload = 1.5,
		damage = 90,
		range = 50,
		headMultiplier = 1,
		recoil = 5,
		shake = 0.8,
	},
	BlackHole = {
		name = "黑洞砲",
		slot = 3,
		color = Color3.fromRGB(170, 60, 255),
		accent = Color3.fromRGB(255, 90, 230),
		interval = 1,
		mag = 2,
		reload = 2.4,
		damage = 95,
		range = 400,
		headMultiplier = 1,
		recoil = 6,
		shake = 0.7,
	},
	Rainbow = {
		name = "彩虹毀滅雷射",
		slot = 4,
		color = Color3.fromRGB(255, 60, 160),
		accent = Color3.fromRGB(255, 255, 255),
		interval = 1.2,
		mag = 3,
		reload = 2.2,
		damage = 88,
		range = 500,
		headMultiplier = 1,
		recoil = 7,
		shake = 1.3,
	},
	Frost = {
		name = "極凍霜槍",
		slot = 5,
		color = Color3.fromRGB(120, 225, 255),
		accent = Color3.fromRGB(255, 255, 255),
		interval = 0.11,
		mag = 40,
		reload = 1.5,
		damage = 9,
		range = 180,
		headMultiplier = 1.5,
		recoil = 0.45,
		shake = 0.1,
	},
	Rocket = {
		name = "流星火箭筒",
		slot = 6,
		color = Color3.fromRGB(255, 80, 40),
		accent = Color3.fromRGB(255, 200, 40),
		interval = 0.85,
		mag = 4,
		reload = 2,
		damage = 85,
		range = 500,
		headMultiplier = 1,
		recoil = 6,
		shake = 0.8,
	},
	Saw = {
		name = "彈跳電鋸",
		slot = 7,
		color = Color3.fromRGB(190, 255, 40),
		accent = Color3.fromRGB(255, 235, 60),
		interval = 0.5,
		mag = 8,
		reload = 1.6,
		damage = 48,
		range = 400,
		headMultiplier = 1,
		recoil = 3,
		shake = 0.4,
	},
	Orbital = {
		name = "天罰衛星砲",
		slot = 8,
		color = Color3.fromRGB(90, 140, 255),
		accent = Color3.fromRGB(255, 255, 255),
		interval = 1.4,
		mag = 2,
		reload = 3,
		damage = 130,
		range = 450,
		headMultiplier = 1,
		recoil = 2,
		shake = 0.3,
	},
} :: { [string]: Weapon }

Config.Thunder = { chainTargets = 2, chainRange = 20, chainDamage = 5 }
Config.Dragon = { halfAngle = 15, fullDamageRange = 14, farDamage = 24, push = 85, lift = 42 }
Config.BlackHole = { speed = 130, life = 3, reach = 4.5, pullTime = 1.3, radius = 24, pullSpeed = 46, edgeDamage = 35 }
Config.Rainbow = { charge = 0.85, radius = 4.5 }
-- This many shards without a long gap freeze the target; afterwards it cannot be frozen again for a while.
Config.Frost = { shards = 7, fadeAfter = 1.2, freeze = 1.3, immunity = 4 }
Config.Rocket = { speed = 170, life = 4, reach = 4, radius = 16, edgeDamage = 25, push = 70, lift = 45 }
Config.Saw = { speed = 125, life = 4.5, reach = 4, bounces = 6, rehit = 0.5 }
Config.Orbital = { delay = 0.9, radius = 14, edgeDamage = 45, push = 60, lift = 70 }

Config.Rage = { full = 100, perKill = 34, perDamage = 0.12, duration = 8, fireRate = 2 }
Config.Move = { dashSpeed = 100, dashTime = 0.17, dashCooldown = 1, doubleJump = 58, padSpeed = 108 }
Config.Match = {
	length = 300,
	killsToWin = 25,
	endScreen = 9,
	respawn = 2.4,
	spawnShield = 1.5,
	healOnKill = 30,
	multiKillWindow = 4,
	fighters = 8, -- bots fill the arena up to this many
}
Config.Bot = { hitChance = 0.3, damageScale = 0.6, sight = 140, reaction = 0.55 }
Config.ArenaHalf = 170 -- from the centre to each wall; studio/01-arena.luau builds the same size

return Config
