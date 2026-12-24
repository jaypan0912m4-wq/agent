--!strict
-- Every fixed colour and font in the game. Change one here and it changes everywhere it is used.
-- Rainbow, random and health-bar colours are worked out on the spot with Color3.fromHSV, so they are not listed.
local rgb = Color3.fromRGB

local Theme = {}

Theme.Color = {
	white = rgb(255, 255, 255), -- normal HUD text, crosshair
	black = rgb(0, 0, 0),
	panel = rgb(14, 11, 28), -- the dark behind every HUD box
	cyan = rgb(0, 229, 255), -- movement, match start
	pink = rgb(255, 45, 170), -- rage energy, kill streaks
	gold = rgb(255, 210, 40), -- you: your row, your kills, your win

	healthStroke = rgb(90, 255, 120),

	-- Reds, by what they warn about
	dangerMessage = rgb(255, 70, 100), -- "you were killed by"
	dangerTimer = rgb(255, 80, 100), -- last 30 seconds
	dangerFeed = rgb(255, 90, 110), -- your death in the kill feed
	dangerNumber = rgb(255, 60, 90), -- damage number of the killing hit
	dangerOutline = rgb(255, 50, 80), -- outline around opponents
	dangerFlash = rgb(255, 0, 40), -- screen edges when hurt

	-- Each weapon's colour and accent, used by Config.Weapons
	weaponThunder = rgb(0, 229, 255),
	weaponThunderAccent = rgb(255, 240, 120),
	weaponDragon = rgb(255, 96, 20),
	weaponDragonAccent = rgb(255, 210, 40),
	weaponBlackHole = rgb(170, 60, 255),
	weaponBlackHoleAccent = rgb(255, 90, 230),
	weaponRainbow = rgb(255, 60, 160),
	weaponRainbowAccent = rgb(255, 255, 255),

	-- What the gun models are made of
	gunDark = rgb(84, 88, 112),
	gunPearl = rgb(170, 165, 200),
	gunGold = rgb(255, 196, 40),
	gunRed = rgb(190, 30, 24),
	gunFire = rgb(255, 120, 20),
	gunEye = rgb(255, 255, 90),

	-- Effects
	fxFireStart = rgb(255, 230, 120),
	fxFireEnd = rgb(255, 50, 0),
	fxFireLight = rgb(255, 130, 30),
	fxOrbHalo = rgb(190, 70, 255),
	fxOrbTrail = rgb(150, 40, 255),
	fxHoleHalo = rgb(200, 80, 255),
	fxHeadshot = rgb(255, 220, 40),
	fxRageTint = rgb(255, 215, 235),

	-- The arena, which also uses white, cyan and pink. It only changes after running studio/01-arena.luau again.
	arenaCover = rgb(158, 162, 190), -- blocks to stand on or hide behind
	arenaWall = rgb(96, 100, 126),
	arenaFloor = rgb(78, 82, 98),
	arenaTower = rgb(42, 35, 78), -- skyline outside the walls
	arenaGrid = rgb(70, 50, 190),
	arenaGold = rgb(255, 196, 0),
	arenaLime = rgb(120, 255, 60),
	arenaAmbient = rgb(104, 106, 124),
	arenaOutdoor = rgb(114, 118, 138),
	arenaAir = rgb(150, 90, 220),
	arenaAirDecay = rgb(40, 20, 80),
}

Theme.Font = {
	heavy = Enum.Font.GothamBlack, -- numbers and announcements
	bold = Enum.Font.GothamBold, -- small labels and lists
}

return Theme
