--!strict
-- Whether a gun may fire. The server decides with this and the client predicts with it, so the two cannot drift apart.
--   ready -> cooling -> ready          every shot
--   empty -> reloading -> ready        a reload also finishes while the gun is put away
--   idle -> charging -> charged        the rainbow laser, before each shot
--   and changing guns takes Config.DrawTime, or a cheater could fire all eight at once
-- Plain numbers in and out: the caller passes the time, so tests can run it without Roblox.
local Config = require(script.Parent.Config)

export type Trigger = {
	ammo: { [string]: number },
	readyAt: { [string]: number }, -- when the next shot is due
	reloadDone: { [string]: number }, -- 0 when not reloading
	chargedSince: number, -- 0 when not charging
	last: string, -- the gun that fired last
	drawn: number, -- when any other gun may fire
}
export type Refusal = "cooling" | "charging" | "reloading" | "empty"
-- How early a shot may arrive and still count, because messages bunch up on the way to the server.
export type Slack = { fire: number, charge: number, reload: number }

local Trigger = {}
Trigger.EXACT = { fire = 0, charge = 0, reload = 0 } :: Slack

function Trigger.refill(t: Trigger)
	for id, weapon in Config.Weapons do
		t.ammo[id] = weapon.mag
		t.reloadDone[id] = 0
	end
end

function Trigger.new(): Trigger
	local t: Trigger = { ammo = {}, readyAt = {}, reloadDone = {}, chargedSince = 0, last = "", drawn = 0 }
	Trigger.refill(t)
	return t
end

local function rate(raging: boolean): number
	return if raging then Config.Rage.fireRate else 1
end

function Trigger.cooling(t: Trigger, id: string, now: number, slack: Slack): boolean
	local due = math.max(t.readyAt[id] or 0, if t.last ~= id then t.drawn else 0)
	return due - now > slack.fire
end

function Trigger.reload(t: Trigger, id: string, now: number): boolean
	if t.reloadDone[id] > 0 or t.ammo[id] >= Config.Weapons[id].mag then
		return false
	end
	t.reloadDone[id] = now + Config.Weapons[id].reload
	return true
end

-- Puts a finished reload in the gun. True when it just did.
function Trigger.settle(t: Trigger, id: string, now: number, slack: Slack): boolean
	local done = t.reloadDone[id]
	if done == 0 or now < done - slack.reload then
		return false
	end
	t.ammo[id] = Config.Weapons[id].mag
	t.reloadDone[id] = 0
	return true
end

-- How far the laser has charged, 0 to 1.
function Trigger.charge(t: Trigger, now: number, raging: boolean): number
	if t.chargedSince == 0 then
		return 0
	end
	return math.clamp((now - t.chargedSince) / (Config.Rainbow.charge / rate(raging)), 0, 1)
end

-- Takes one shot, or says why not. Rage costs no ammo and fires faster.
function Trigger.shoot(t: Trigger, id: string, now: number, raging: boolean, slack: Slack): Refusal?
	if Trigger.cooling(t, id, now, slack) then
		return "cooling"
	end
	if id == "Rainbow" then
		if t.chargedSince == 0 or now - t.chargedSince < Config.Rainbow.charge / rate(raging) - slack.charge then
			return "charging"
		end
		t.chargedSince = 0
	end
	Trigger.settle(t, id, now, slack)
	if t.reloadDone[id] > 0 then
		return "reloading"
	end
	if not raging then
		if t.ammo[id] <= 0 then
			return "empty"
		end
		t.ammo[id] -= 1
	end
	-- Counting from when the shot was due keeps the long-run rate exact, however shots bunch up.
	t.readyAt[id] = math.max(t.readyAt[id] or 0, now) + Config.Weapons[id].interval / rate(raging)
	t.drawn = if t.last ~= id then math.max(t.drawn, now) + Config.DrawTime else math.max(t.drawn, now + Config.DrawTime)
	t.last = id
	return nil
end

return Trigger
