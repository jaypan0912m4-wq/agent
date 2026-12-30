--!strict
-- The state machines that more than one file cares about: what the states are, and what moves between them.
--
-- Events decide Phase and Life. Those are stored, and `allow` turns down any move that is not listed here.
-- Clocks decide the rest. Those are worked out from their deadlines whenever somebody asks, so there is no second
-- copy to fall out of step, and the client's guess and the server's ruling come from the same lines.
--
-- Nouns ask what state something is in (`gun`, `rage`); verbs move it on (`fire`, `startReload`).
-- Check changes without Studio: lune run tests/states
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local States = {}

-- Stored --------------------------------------------------------------------

-- The match: the attribute "Phase" on ReplicatedStorage. Only server Match changes it.
export type Phase = "Waiting" | "Playing" | "Ended"
States.Phase = {
	Waiting = { "Playing" }, -- nobody is here
	Playing = { "Ended", "Waiting" }, -- somebody won or time ran out; or everybody left
	Ended = { "Playing", "Waiting" }, -- the result is on screen
} :: { [string]: { string } }

-- One fighter: `life` on the server's Fighter, shown to clients and to Studio as the attribute "Life" on their entry
-- in ReplicatedStorage.Fighters. Only server Fighters.enter changes it.
export type Life = "Out" | "Spawning" | "Alive" | "Gone"
States.Life = {
	Out = { "Spawning", "Gone" }, -- no body in play: just joined, killed, or between rounds
	Spawning = { "Alive", "Out", "Gone" }, -- the body is loading; Out again if that goes wrong
	Alive = { "Out", "Gone" },
	Gone = {}, -- left the game
} :: { [string]: { string } }

-- Whether a stored state may move on. A refusal is always a bug somewhere, so it says so in the output.
function States.allow(who: string, list: { [string]: { string } }, from: string, to: string): boolean
	if table.find(list[from], to) then
		return true
	end
	warn(`{who} cannot go from {from} to {to}\n{debug.traceback()}`)
	return false
end

function States.phase(): Phase
	return (ReplicatedStorage:GetAttribute("Phase") or "Waiting") :: Phase
end

-- Worked out from deadlines ---------------------------------------------------

-- One gun of one fighter. The client keeps its own to answer at once; the server's decides. The server passes a `now`
-- slightly ahead, because shots may arrive bunched up.
export type Gun = {
	ammo: number,
	coolsAt: number, -- when the next shot may leave
	reloadsAt: number?, -- when the reload under way is over
}
export type GunState = "Loaded" | "Cooling" | "Empty" | "Reloading"

function States.newGun(id: string): Gun
	return { ammo = Config.Weapons[id].mag, coolsAt = 0, reloadsAt = nil }
end

-- Call finishReload first: a reload whose time is up still counts as Reloading until then.
function States.gun(gun: Gun, now: number, raging: boolean): GunState
	if gun.reloadsAt then
		return "Reloading"
	elseif now < gun.coolsAt then
		return "Cooling"
	elseif gun.ammo <= 0 and not raging then
		return "Empty"
	end
	return "Loaded"
end

function States.fire(gun: Gun, id: string, now: number, raging: boolean)
	if not raging then
		gun.ammo -= 1
	end
	gun.coolsAt = math.max(gun.coolsAt, now) + Config.Weapons[id].interval / (if raging then Config.Rage.fireRate else 1)
end

-- False if there is nothing to do: already reloading, or full.
function States.startReload(gun: Gun, id: string, now: number): boolean
	local weapon = Config.Weapons[id]
	if gun.reloadsAt or gun.ammo >= weapon.mag then
		return false
	end
	gun.reloadsAt = now + weapon.reload
	return true
end

-- True once, when a reload has just come to its end.
function States.finishReload(gun: Gun, id: string, now: number): boolean
	if not gun.reloadsAt or now < gun.reloadsAt then
		return false
	end
	States.refill(gun, id)
	return true
end

function States.refill(gun: Gun, id: string)
	gun.ammo, gun.reloadsAt = Config.Weapons[id].mag, nil
end

-- How far the rainbow laser has charged since `from`, 0 to 1. It fires at 1. Nil means it is not charging.
function States.charge(from: number?, now: number, raging: boolean): number
	if not from then
		return 0
	end
	return math.clamp((now - from) / (Config.Rainbow.charge / (if raging then Config.Rage.fireRate else 1)), 0, 1)
end

-- The rage bar of an entry in ReplicatedStorage.Fighters, on the server's clock. Also how full the bar is, 0 to 1:
-- energy on the way up, time left while raging.
export type Rage = "Building" | "Full" | "Raging"
function States.rage(info: Instance?, now: number): (Rage, number)
	if not info then
		return "Building", 0
	end
	local left = ((info:GetAttribute("RageUntil") or 0) :: number) - now
	if left > 0 then
		return "Raging", left / Config.Rage.duration
	end
	local power = ((info:GetAttribute("Energy") or 0) :: number) / Config.Rage.full
	return if power >= 1 then "Full" else "Building", power
end

-- Ice on a fighter: enough shards in a row freeze them, and once thawed nothing sticks for a while.
export type Chill = {
	shards: number,
	lastAt: number,
	thawsAt: number,
}
export type ChillState = "Warm" | "Chilled" | "Frozen" | "Immune"

function States.newChill(): Chill
	return { shards = 0, lastAt = 0, thawsAt = -math.huge }
end

function States.chill(chill: Chill, now: number): ChillState
	if now <= chill.thawsAt then
		return "Frozen"
	elseif now <= chill.thawsAt + Config.Frost.immunity then
		return "Immune"
	elseif chill.shards > 0 and now - chill.lastAt <= Config.Frost.fadeAfter then
		return "Chilled"
	end
	return "Warm"
end

-- True when this shard is the one that freezes them.
function States.addShard(chill: Chill, now: number): boolean
	local state = States.chill(chill, now)
	if state == "Frozen" or state == "Immune" then
		return false
	end
	chill.shards = if state == "Chilled" then chill.shards + 1 else 1
	chill.lastAt = now
	if chill.shards < Config.Frost.shards then
		return false
	end
	chill.shards, chill.thawsAt = 0, now + Config.Frost.freeze
	return true
end

return States
