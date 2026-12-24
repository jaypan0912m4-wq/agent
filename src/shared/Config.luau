--!strict
-- Every number worth tuning lives here. The server reads its own copy, so editing it in a client changes nothing.
local Color = require(script.Parent.Theme).Color

export type WeaponId = "Thunder" | "Dragon" | "BlackHole" | "Rainbow"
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

Config.Order = { "Thunder", "Dragon", "BlackHole", "Rainbow" } :: { WeaponId }

Config.Weapons = {
	Thunder = {
		name = "雷神機槍",
		slot = 1,
		color = Color.weaponThunder,
		accent = Color.weaponThunderAccent,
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
		color = Color.weaponDragon,
		accent = Color.weaponDragonAccent,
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
		color = Color.weaponBlackHole,
		accent = Color.weaponBlackHoleAccent,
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
		color = Color.weaponRainbow,
		accent = Color.weaponRainbowAccent,
		interval = 1.2,
		mag = 3,
		reload = 2.2,
		damage = 88,
		range = 500,
		headMultiplier = 1,
		recoil = 7,
		shake = 1.3,
	},
} :: { [string]: Weapon }

Config.Thunder = { chainTargets = 2, chainRange = 20, chainDamage = 5 }
Config.Dragon = { halfAngle = 15, fullDamageRange = 14, farDamage = 24, push = 85, lift = 42 }
Config.BlackHole = { speed = 130, life = 3, pullTime = 1.3, radius = 24, pullSpeed = 46, edgeDamage = 35 }
Config.Rainbow = { charge = 0.85, radius = 4.5 }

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
	fighters = 5, -- bots fill the arena up to this many
}
Config.Bot = { hitChance = 0.3, damageScale = 0.6, sight = 120, reaction = 0.55 }

return Config
