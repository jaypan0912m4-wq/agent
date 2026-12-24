--!strict
-- Decides every hit. Clients say where they aimed; ammo, fire rate, damage and kills are worked out here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Fighters = require(script.Parent.Fighters)
type Fighter = Fighters.Fighter

local Combat = {}
-- Match listens to these.
Combat.onKill = nil :: ((victim: Fighter, killer: Fighter?) -> ())?

local arenaOnly = RaycastParams.new()
arenaOnly.FilterType = Enum.RaycastFilterType.Include

local function playing(): boolean
	return ReplicatedStorage:GetAttribute("Phase") == "Playing"
end

local function clear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, arenaOnly) == nil
end
Combat.clear = clear

local function canSee(from: Vector3, f: Fighter): boolean
	local root = f.root
	return root ~= nil and (clear(from, root.Position) or clear(from, root.Position + Vector3.new(0, 1.8, 0)))
end

-- How far a point sits from a ray, and how far along it.
local function offRay(origin: Vector3, direction: Vector3, point: Vector3): (number, number)
	local toPoint = point - origin
	local along = toPoint:Dot(direction)
	return (toPoint - direction * along).Magnitude, along
end

local function broadcastShot(shooter: Fighter, includeShooter: boolean, ...: any)
	local remote = Net.get("Shot")
	for _, player in Players:GetPlayers() do
		if includeShooter or player ~= shooter.player then
			remote:FireClient(player, shooter.id, ...)
		end
	end
end

local function kill(victim: Fighter, killer: Fighter?, weapon: string)
	victim.alive = false
	Fighters.stat(victim, "Deaths", 1)
	victim.info:SetAttribute("Streak", 0)
	victim.info:SetAttribute("RageUntil", 0)
	local streak = 0
	if killer and killer ~= victim then
		Fighters.stat(killer, "Kills", 1)
		streak = Fighters.stat(killer, "Streak", 1)
		if not Fighters.raging(killer) then
			Fighters.stat(killer, "Energy", Config.Rage.perKill, Config.Rage.full)
		end
		local now = os.clock()
		killer.multi = if now - killer.lastKill <= Config.Match.multiKillWindow then killer.multi + 1 else 1
		killer.lastKill = now
		if killer.humanoid and killer.alive then
			killer.humanoid.Health = math.min(killer.humanoid.MaxHealth, killer.humanoid.Health + Config.Match.healOnKill)
		end
	end
	Net.get("Kill"):FireAllClients({
		victim = victim.id,
		victimName = victim.name,
		killer = if killer then killer.id else nil,
		killerName = if killer then killer.name else nil,
		weapon = weapon,
		position = if victim.root then victim.root.Position else Vector3.zero,
		multi = if killer then killer.multi else 0,
		streak = streak,
	})
	if victim.humanoid then
		victim.humanoid.Health = 0
	end
	Fighters.hide(victim)
	if Combat.onKill then
		Combat.onKill(victim, killer)
	end
end

local function damage(attacker: Fighter, victim: Fighter, amount: number, weapon: string, head: boolean?)
	local humanoid, root = victim.humanoid, victim.root
	if not playing() or not victim.alive or victim == attacker or not humanoid or not root then
		return
	end
	if os.clock() < victim.shieldUntil then
		return
	end
	amount = math.min(math.round(amount), math.ceil(humanoid.Health))
	humanoid.Health -= amount
	if not Fighters.raging(attacker) then
		Fighters.stat(attacker, "Energy", amount * Config.Rage.perDamage, Config.Rage.full)
	end
	local dead = humanoid.Health <= 0
	if attacker.player then
		Net.get("Hit"):FireClient(attacker.player, root.Position, amount, head == true, dead)
	end
	if victim.player then
		Net.get("Hurt"):FireClient(victim.player, if attacker.root then attacker.root.Position else root.Position, amount)
	end
	if dead then
		kill(victim, attacker, weapon)
	end
end

local function push(f: Fighter, velocity: Vector3)
	if f.player then
		Net.get("Push"):FireClient(f.player, velocity) -- players simulate their own bodies
	elseif f.root then
		f.root.AssemblyLinearVelocity += velocity
	end
end

local FIRE: { [string]: (f: Fighter, origin: Vector3, direction: Vector3, target: Fighter?, head: boolean, scale: number) -> () } = {}

-- Where a straight shot ends: on the target, on the arena, or out of range.
local function reach(range: number, origin: Vector3, direction: Vector3, target: Fighter?): Vector3
	if target and target.root then
		return target.root.Position
	end
	local hit = workspace:Raycast(origin, direction * range, arenaOnly)
	return if hit then hit.Position else origin + direction * range
end

function FIRE.Thunder(f, origin, direction, target, head, scale)
	local weapon = Config.Weapons.Thunder
	broadcastShot(f, false, "Thunder", origin, reach(weapon.range, origin, direction, target))
	if not target or not target.root then
		return
	end
	local from = target.root.Position
	damage(f, target, weapon.damage * scale * (if head then weapon.headMultiplier else 1), "Thunder", head)
	local jumps = 0
	for _, other in Fighters.all() do
		if jumps >= Config.Thunder.chainTargets then
			break
		end
		if other ~= f and other ~= target and other.alive and other.root then
			local gap = (other.root.Position - from).Magnitude
			if gap <= Config.Thunder.chainRange and canSee(from, other) then
				jumps += 1
				broadcastShot(f, true, "Chain", from, other.root.Position)
				damage(f, other, Config.Thunder.chainDamage * scale, "Thunder")
			end
		end
	end
end

function FIRE.Dragon(f, origin, direction, _, _, scale)
	local weapon, cone = Config.Weapons.Dragon, Config.Dragon
	broadcastShot(f, false, "Dragon", origin, origin + direction * weapon.range)
	for _, other in Fighters.all() do
		if other ~= f and other.alive and other.root then
			local offset, along = offRay(origin, direction, other.root.Position)
			-- A body has width, so allow a few studs on top of the cone itself.
			if along > -2 and along <= weapon.range and offset <= math.max(along, 0) * math.tan(math.rad(cone.halfAngle)) + 3 then
				if canSee(origin, other) then
					local fade = math.clamp((along - cone.fullDamageRange) / (weapon.range - cone.fullDamageRange), 0, 1)
					push(other, direction * cone.push * (1 - fade * 0.5) + Vector3.new(0, cone.lift, 0))
					damage(f, other, (weapon.damage + (cone.farDamage - weapon.damage) * fade) * scale, "Dragon")
				end
			end
		end
	end
end

function FIRE.Rainbow(f, origin, direction, _, _, scale)
	local weapon = Config.Weapons.Rainbow
	local wall = workspace:Raycast(origin, direction * weapon.range, arenaOnly)
	local length = if wall then wall.Distance else weapon.range
	broadcastShot(f, false, "Rainbow", origin, origin + direction * length)
	for _, other in Fighters.all() do -- goes through everyone in its path
		if other ~= f and other.alive and other.root then
			local offset, along = offRay(origin, direction, other.root.Position)
			if along > 0 and along <= length + 3 and offset <= Config.Rainbow.radius then
				push(other, direction * 60 + Vector3.new(0, 30, 0))
				damage(f, other, weapon.damage * scale, "Rainbow")
			end
		end
	end
end

function FIRE.Frost(f, origin, direction, target, head, scale)
	local weapon, ice = Config.Weapons.Frost, Config.Frost
	broadcastShot(f, false, "Frost", origin, reach(weapon.range, origin, direction, target))
	if not target or not target.root then
		return
	end
	local now = os.clock()
	if playing() and now > target.shieldUntil and now > target.thawsAt + ice.immunity then
		target.chill = if now - target.chilledAt > ice.fadeAfter then 1 else target.chill + 1
		target.chilledAt = now
		if target.chill >= ice.shards then
			target.chill = 0
			target.thawsAt = now + ice.freeze
			Fighters.freeze(target, ice.freeze)
			Net.get("Freeze"):FireAllClients(target.id, target.root.Position, ice.freeze)
		end
	end
	damage(f, target, weapon.damage * scale * (if head then weapon.headMultiplier else 1), "Frost", head)
end

-- Hurts and throws everyone the blast can see, less towards its edge. Whoever fired it is thrown but not hurt.
type Blast = { radius: number, edgeDamage: number, push: number, lift: number }
local function blast(owner: Fighter, at: Vector3, spec: Blast, weapon: string, scale: number)
	local centre = Config.Weapons[weapon].damage
	for _, other in Fighters.all() do
		local root = other.root
		if other.alive and root then
			local offset = root.Position - at
			local far = offset.Magnitude / spec.radius
			if far <= 1 and canSee(at, other) then
				local away = if far > 0.01 then offset.Unit else Vector3.yAxis
				push(other, away * spec.push * (1 - far * 0.5) + Vector3.new(0, spec.lift, 0))
				damage(owner, other, (centre + (spec.edgeDamage - centre) * far) * scale, weapon)
			end
		end
	end
end

type Strike = { owner: Fighter, at: Vector3, lands: number, scale: number }
local strikes: { Strike } = {}

-- Marks a spot; the beam comes straight down on whatever is highest there, so a roof is good cover.
function FIRE.Orbital(f, origin, direction, _, _, scale)
	local hit = workspace:Raycast(origin, direction * Config.Weapons.Orbital.range, arenaOnly)
	if not hit then
		return
	end
	local spot = hit.Position + hit.Normal
	local down = workspace:Raycast(Vector3.new(spot.X, 120, spot.Z), Vector3.new(0, -130, 0), arenaOnly)
	local at = (if down then down.Position else spot) + Vector3.new(0, 1, 0)
	table.insert(strikes, { owner = f, at = at, lands = os.clock() + Config.Orbital.delay, scale = scale })
	Net.get("Strike"):FireAllClients(at, Config.Orbital.delay)
end

local function stepStrikes()
	for i = #strikes, 1, -1 do
		local strike = strikes[i]
		if os.clock() >= strike.lands then
			table.remove(strikes, i)
			blast(strike.owner, strike.at, Config.Orbital, "Orbital", strike.scale)
		end
	end
end

-- Everything that flies: black hole shots, rockets and saws.
type Shot = {
	id: number,
	kind: string,
	owner: Fighter,
	position: Vector3,
	velocity: Vector3,
	dies: number,
	scale: number,
	bounces: number,
	struck: { [Fighter]: number }, -- when a saw may cut the same fighter again
}
type Hole = { owner: Fighter, position: Vector3, bursts: number, scale: number }
local shots: { Shot } = {}
local lastShot = 0
local holes: { Hole } = {}

local function announce(shot: Shot)
	Net.get("Projectile"):FireAllClients(shot.id, shot.kind, shot.owner.id, shot.position, shot.velocity)
end

for _, kind in { "BlackHole", "Rocket", "Saw" } do
	FIRE[kind] = function(f, origin, direction, _, _, scale)
		local spec = (Config :: any)[kind]
		lastShot += 1
		local shot: Shot = {
			id = lastShot,
			kind = kind,
			owner = f,
			position = origin,
			velocity = direction * spec.speed,
			dies = os.clock() + spec.life,
			scale = scale,
			bounces = spec.bounces or 0,
			struck = {},
		}
		table.insert(shots, shot)
		announce(shot)
	end
end

local function land(shot: Shot, at: Vector3)
	Net.get("Land"):FireAllClients(shot.id, shot.kind, shot.owner.id, at)
	if shot.kind == "BlackHole" then
		table.insert(holes, {
			owner = shot.owner,
			position = at,
			bursts = os.clock() + Config.BlackHole.pullTime,
			scale = shot.scale,
		})
	elseif shot.kind == "Rocket" then
		blast(shot.owner, at, Config.Rocket, "Rocket", shot.scale)
	end
end

local function stepShots(dt: number)
	local now = os.clock()
	for i = #shots, 1, -1 do
		local shot = shots[i]
		local step = shot.velocity * dt
		local hit = workspace:Raycast(shot.position, step, arenaOnly)
		local stop: Vector3? = nil
		if hit and shot.bounces > 0 then
			shot.bounces -= 1
			shot.position = hit.Position + hit.Normal * 0.5
			shot.velocity -= hit.Normal * 2 * shot.velocity:Dot(hit.Normal)
			step = Vector3.zero
			announce(shot)
		elseif hit then
			stop = hit.Position + hit.Normal * 1.5
		end
		if not stop then
			for _, other in Fighters.all() do
				if other ~= shot.owner and other.alive and other.root and now > (shot.struck[other] or 0) then
					local offset, along = offRay(shot.position, shot.velocity.Unit, other.root.Position)
					if offset < (Config :: any)[shot.kind].reach and along > -2 and along < step.Magnitude + 2 then
						if shot.kind ~= "Saw" then
							stop = other.root.Position
							break
						end
						shot.struck[other] = now + Config.Saw.rehit -- cuts and keeps going
						damage(shot.owner, other, Config.Weapons.Saw.damage * shot.scale, "Saw")
					end
				end
			end
		end
		shot.position += step
		if stop or now > shot.dies then
			table.remove(shots, i)
			land(shot, stop or shot.position)
		end
	end
end

local function stepHoles()
	local hole = Config.BlackHole
	for i = #holes, 1, -1 do
		local h = holes[i]
		local bursting = os.clock() >= h.bursts
		if bursting then
			table.remove(holes, i)
			Net.get("Boom"):FireAllClients(h.position)
		end
		for _, other in Fighters.all() do
			local root = other.root
			if other ~= h.owner and other.alive and root then
				local toHole = h.position - root.Position
				local distance = toHole.Magnitude
				if distance <= hole.radius then
					if bursting then
						local amount = Config.Weapons.BlackHole.damage
						amount += (hole.edgeDamage - amount) * (distance / hole.radius)
						local away = if distance > 0.1 then -toHole.Unit else Vector3.yAxis
						push(other, away * 60 + Vector3.new(0, 55, 0))
						damage(h.owner, other, amount * h.scale, "BlackHole")
					elseif not other.player and distance > 2 then
						root.AssemblyLinearVelocity = toHole.Unit * hole.pullSpeed
					end
				end
			end
		end
	end
end

function Combat.fire(f: Fighter, weapon: string, origin: Vector3, direction: Vector3, target: Fighter?, head: boolean, scale: number)
	FIRE[weapon](f, origin, direction, target, head, scale)
end

function Combat.clearProjectiles()
	table.clear(shots)
	table.clear(holes)
	table.clear(strikes)
end

-- Remote handlers -----------------------------------------------------------

local function finite(value: any): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude < 1e5
end

local function ready(player: Player, weaponId: any): (Fighter?, Config.Weapon?)
	local f = Fighters.of(player)
	if not f or not f.alive or not playing() then
		return nil, nil
	end
	if typeof(weaponId) ~= "string" then
		return nil, nil
	end
	local weapon = Config.Weapons[weaponId]
	return if weapon then f else nil, weapon
end

local function onShoot(player: Player, weaponId: any, origin: any, direction: any, targetId: any, head: any)
	local f, weapon = ready(player, weaponId)
	if not f or not weapon or not f.root or f.weapon ~= weaponId then
		return
	end
	if not finite(origin) or not finite(direction) or direction.Magnitude < 0.5 then
		return
	end
	if (origin - f.root.Position).Magnitude > 18 or not clear(f.root.Position, origin) then
		return
	end
	direction = direction.Unit

	local now = os.clock()
	local rage = Fighters.raging(f)
	-- Shots may bunch up on the way here, so a little early is fine; the long-run rate still holds.
	local due = f.nextFire[weaponId] or 0
	if due - now > 0.15 then
		return
	end
	if weaponId == "Rainbow" then
		local needed = Config.Rainbow.charge / (if rage then Config.Rage.fireRate else 1)
		if f.chargedAt == 0 or now - f.chargedAt < needed - 0.15 then
			return
		end
		f.chargedAt = 0
	end
	local reloading = f.reloadDone[weaponId]
	if reloading > 0 then
		if now < reloading - 0.2 then
			return
		end
		f.ammo[weaponId] = weapon.mag
		f.reloadDone[weaponId] = 0
	end
	if not rage then
		if f.ammo[weaponId] <= 0 then
			Net.get("Ammo"):FireClient(player, weaponId, 0)
			return
		end
		f.ammo[weaponId] -= 1
	end
	f.nextFire[weaponId] = math.max(due, now) + weapon.interval / (if rage then Config.Rage.fireRate else 1)
	f.shieldUntil = 0

	-- Only the two rapid-fire guns trust a claimed target, and only one the shot could really have reached.
	local target: Fighter? = nil
	if (weaponId == "Thunder" or weaponId == "Frost") and typeof(targetId) == "string" then
		local claimed = Fighters.get(targetId)
		if claimed and claimed ~= f and claimed.alive and claimed.root then
			local offset, along = offRay(origin, direction, claimed.root.Position)
			if along > 0 and along <= weapon.range and offset <= 7 and canSee(origin, claimed) then
				target = claimed
			end
		end
	end
	local headshot = false
	if target and head == true and target.character then
		local part = target.character:FindFirstChild("Head")
		headshot = part ~= nil and part:IsA("BasePart") and (offRay(origin, direction, part.Position)) <= 3.5
	end
	Combat.fire(f, weaponId, origin, direction, target, headshot, 1)
end

function Combat.start()
	arenaOnly.FilterDescendantsInstances = { (workspace :: any).Arena }
	Fighters.onDied = function(f)
		kill(f, nil, "")
	end
	Net.get("Shoot").OnServerEvent:Connect(onShoot)
	Net.get("Charge").OnServerEvent:Connect(function(player)
		local f = ready(player, "Rainbow")
		if f and f.weapon == "Rainbow" then
			f.chargedAt = os.clock()
		end
	end)
	Net.get("Reload").OnServerEvent:Connect(function(player, weaponId)
		local f, weapon = ready(player, weaponId)
		if f and weapon and f.reloadDone[weaponId] == 0 and f.ammo[weaponId] < weapon.mag then
			f.reloadDone[weaponId] = os.clock() + weapon.reload
		end
	end)
	Net.get("Equip").OnServerEvent:Connect(function(player, weaponId)
		local f = ready(player, weaponId)
		if f and f.weapon ~= weaponId then
			f.chargedAt = 0
			Fighters.equip(f, weaponId)
		end
	end)
	Net.get("Rage").OnServerEvent:Connect(function(player)
		local f = ready(player, "Thunder")
		if f and (f.info:GetAttribute("Energy") :: number) >= Config.Rage.full then
			f.info:SetAttribute("Energy", 0)
			f.info:SetAttribute("RageUntil", workspace:GetServerTimeNow() + Config.Rage.duration)
			Fighters.refill(f)
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		stepShots(dt)
		stepHoles()
		stepStrikes()
	end)
end

return Combat
