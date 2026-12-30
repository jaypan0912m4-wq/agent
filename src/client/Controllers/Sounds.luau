--!strict
-- Sounds come from Roblox itself or its licensed libraries (Pro Sound Effects, APM Music).
local SoundService = game:GetService("SoundService")
local Input = require(script.Parent.Input)

local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local TICK = "rbxasset://sounds/volume_slider.ogg"
local LIGHTNING = "rbxassetid://9116274975"
local ZAP = "rbxassetid://9117879477"
local WHOOSH = "rbxassetid://9120711836"
local SPIRITS = "rbxassetid://9119466680"
local WHINE = "rbxassetid://9114239952"
local CRASH = "rbxassetid://9120369181"
local MUSIC = "rbxassetid://1840441665"

local LONGEST = 3.1 -- a little over the longest play time below
-- id, volume, pitch, longest play time
local SOUNDS: { [string]: { { any } } } = {
	Thunder = { { BOOM, 0.16, 3.6, 0.25 }, { LIGHTNING, 0.35, 2.2, 0.2 } },
	Chain = { { ZAP, 0.4, 1.6, 0.4 } },
	Dragon = { { BOOM, 0.75, 1.5, 1.2 }, { WHOOSH, 0.7, 0.7, 1 } },
	BlackHole = { { BOOM, 0.5, 0.8, 1 }, { SPIRITS, 0.8, 0.7, 2 } },
	Hole = { { SPIRITS, 1, 0.5, 2.5 }, { WHINE, 0.6, 0.6, 1.5 } },
	Boom = { { BOOM, 1, 0.75, 3 }, { CRASH, 0.4, 0.8, 2 } },
	Charge = { { WHINE, 0.7, 1.6, 1 } },
	Rainbow = { { BOOM, 0.8, 1.1, 2 }, { LIGHTNING, 0.9, 0.8, 1.5 } },
	Frost = { { TICK, 0.7, 2.4, 0.12 }, { ZAP, 0.2, 2.6, 0.15 } },
	Freeze = { { CRASH, 0.6, 2, 0.8 }, { ZAP, 0.5, 0.8, 0.6 } },
	Rocket = { { BOOM, 0.6, 1.3, 1 }, { WHOOSH, 0.9, 0.6, 1.2 } },
	Saw = { { WHINE, 0.5, 2, 0.5 }, { TICK, 0.7, 1.2, 0.2 } },
	Bounce = { { TICK, 0.9, 1.8, 0.2 } },
	Orbital = { { WHINE, 0.7, 0.9, 1 }, { TICK, 0.8, 0.6, 0.3 } },
	Strike = { { BOOM, 1, 0.6, 3 }, { LIGHTNING, 1, 0.5, 2 } },
	Hit = { { TICK, 0.8, 2, 0.2 } },
	Head = { { TICK, 1, 2.9, 0.3 } },
	Kill = { { CRASH, 0.55, 1.5, 1.2 }, { BOOM, 0.4, 1.8, 0.8 } },
	Dash = { { WHOOSH, 0.6, 1.3, 0.8 } },
	Jump = { { WHOOSH, 0.4, 1.8, 0.6 } },
	Pad = { { WHOOSH, 0.8, 0.9, 1 }, { TICK, 0.5, 0.8, 0.3 } },
	Reload = { { TICK, 0.6, 0.7, 0.2 } },
	Ready = { { TICK, 0.7, 1.4, 0.2 } },
	Rage = { { BOOM, 0.8, 0.6, 3 }, { LIGHTNING, 1, 0.6, 2 }, { SPIRITS, 0.8, 1, 2 } },
	Win = { { SPIRITS, 0.8, 0.8, 3 }, { BOOM, 0.6, 0.7, 3 } },
}

local Sounds = {}
local music: Sound
local spare: { [any]: { Sound } } = {} -- finished sounds, by layer, to be played again
local spots: { Attachment } = {} -- and the places they played from

local function make(layer: { any }): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = layer[1]
	sound.Volume = layer[2]
	sound.RollOffMinDistance = 18
	sound.RollOffMaxDistance = 260
	return sound
end

-- Plays at a spot in the world, or in the player's ears when no position is given.
function Sounds.play(name: string, at: Vector3?, pitch: number?)
	local holder: Instance = SoundService
	if at then
		local spot = table.remove(spots) or Instance.new("Attachment")
		spot.Parent = workspace.Terrain
		spot.WorldPosition = at
		holder = spot
		task.delay(LONGEST, function()
			table.insert(spots, spot)
		end)
	end
	for _, layer in SOUNDS[name] do
		local list = spare[layer] or {}
		spare[layer] = list
		local sound = table.remove(list) or make(layer)
		sound.PlaybackSpeed = layer[3] * (pitch or 1) * (0.95 + math.random() * 0.1)
		sound.Parent = holder
		sound:Play()
		task.delay(layer[4], function()
			sound:Stop()
			table.insert(list, sound)
		end)
	end
end

-- A rising scale, one step per kill in a row.
function Sounds.streak(step: number)
	for i = 0, 2 do
		task.delay(i * 0.07, function()
			Sounds.play("Ready", nil, 2 ^ ((math.min(step, 10) * 2 + i * 4) / 12))
		end)
	end
end

function Sounds.musicOn(): boolean
	return music.Playing
end

function Sounds.start()
	music = Instance.new("Sound")
	music.Name = "Music"
	music.SoundId = MUSIC
	music.Volume = 0.22
	music.Looped = true
	music.Parent = SoundService
	music:Play()
	Input.on("Music", function()
		if music.Playing then
			music:Pause()
		else
			music:Resume()
		end
	end)
end

return Sounds
