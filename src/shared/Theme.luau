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
	weaponFrost = rgb(120, 225, 255), -- also the "you are frozen" message
	weaponFrostAccent = rgb(255, 255, 255),
	weaponRocket = rgb(255, 80, 40),
	weaponRocketAccent = rgb(255, 200, 40),
	weaponSaw = rgb(190, 255, 40),
	weaponSawAccent = rgb(255, 235, 60),
	weaponOrbital = rgb(90, 140, 255),
	weaponOrbitalAccent = rgb(255, 255, 255),

	-- What the gun models are made of
	gunDark = rgb(84, 88, 112),
	gunSteel = rgb(138, 144, 172),
	gunStone = rgb(120, 108, 160), -- black hole cannon body
	gunPearl = rgb(170, 165, 200),
	gunBone = rgb(235, 225, 200), -- dragon horns and teeth
	gunGold = rgb(255, 196, 40),
	gunRed = rgb(235, 48, 36),
	gunRedPlate = rgb(150, 40, 34), -- dragon back plate
	gunRedScale = rgb(170, 28, 24), -- dragon shoulder scales
	gunEye = rgb(255, 255, 90),
	gunRainbowCore = rgb(255, 90, 190),
	gunIce = rgb(90, 200, 255), -- frost gun crystals
	gunFrost = rgb(150, 205, 240), -- frost gun body
	gunLime = rgb(130, 255, 20), -- saw teeth
	gunHazard = rgb(40, 40, 52), -- dark stripes on the saw
	gunSolar = rgb(40, 70, 210), -- satellite wings and planet
	-- Deeper than they look in play: neon and the bright exposure push these towards yellow and pink.
	gunFire = rgb(255, 60, 5),
	gunPurple = rgb(100, 25, 255),

	-- Effects
	fxFireStart = rgb(255, 230, 120),
	fxFireEnd = rgb(255, 50, 0),
	fxFireLight = rgb(255, 130, 30),
	fxOrbHalo = rgb(190, 70, 255),
	fxOrbTrail = rgb(150, 40, 255),
	fxHoleHalo = rgb(200, 80, 255),
	fxIce = rgb(90, 200, 255), -- ice shards and the block around someone frozen
	fxRocketHull = rgb(230, 60, 40),
	fxRocketNose = rgb(255, 190, 40),
	fxRocketFlame = rgb(255, 90, 10),
	fxSawBlade = rgb(190, 195, 215),
	fxSawGlow = rgb(150, 255, 30),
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
