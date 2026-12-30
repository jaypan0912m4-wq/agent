--!nocheck
-- Just enough of Roblox to run this game's real server and client code outside Studio, on a clock we control.
-- Not a physics engine: characters walk, fall and stop at walls; rays hit the boxes 01-arena.luau builds.
local START = { server = 100, client = 5000, shared = 1.7e9 } -- different on purpose, so mixed-up clocks show
local GRAVITY = 196.2
local types = {}

local function class(name, index, meta)
	meta = meta or {}
	meta.__type = name
	meta.__index = index
	types[meta] = name
	return meta
end
local function typeof2(value)
	local meta = type(value) == "table" and getmetatable(value)
	return meta and types[meta] or typeof(value)
end

-- Vector3 ------------------------------------------------------------------
local V3 = {}
local v3m
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, v3m)
end
v3m = class("Vector3", function(a, k)
	if k == "Magnitude" then
		return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
	elseif k == "Unit" then
		local m = a.Magnitude
		return v3(a.X / m, a.Y / m, a.Z / m)
	end
	return V3[k]
end, {
	__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b)
		if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
		if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
		return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end,
	__div = function(a, b)
		if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
		return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
	end,
	__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end,
	__tostring = function(a) return `{a.X}, {a.Y}, {a.Z}` end,
})
function V3.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3.Cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3.Lerp(a, b, t) return a + (b - a) * t end
local Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1), yAxis = v3(0, 1), zAxis = v3(0, 0, 1) }

local V2 = {}
local v2m
local function v2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, v2m) end
v2m = class("Vector2", V2, { __eq = function(a, b) return a.X == b.X and a.Y == b.Y end })
function V2.Lerp(a, b, t) return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
local Vector2 = { new = v2, zero = v2(), one = v2(1, 1) }

-- CFrame: position, then the rotation by rows ---------------------------------
local CF = {}
local cfm
local function cf(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ x, y, z, a, b, c, d, e, f, g, h, i }, cfm)
end
cfm = class("CFrame", function(m, k)
	if k == "Position" then return v3(m[1], m[2], m[3])
	elseif k == "X" then return m[1] elseif k == "Y" then return m[2] elseif k == "Z" then return m[3]
	elseif k == "LookVector" then return v3(-m[6], -m[9], -m[12])
	elseif k == "RightVector" then return v3(m[4], m[7], m[10])
	elseif k == "UpVector" then return v3(m[5], m[8], m[11])
	elseif k == "Rotation" then return cf(0, 0, 0, table.unpack(m, 4, 12)) end
	return CF[k]
end, {
	__mul = function(m, n)
		if getmetatable(n) == v3m then
			return v3(m[1] + m[4] * n.X + m[5] * n.Y + m[6] * n.Z, m[2] + m[7] * n.X + m[8] * n.Y + m[9] * n.Z, m[3] + m[10] * n.X + m[11] * n.Y + m[12] * n.Z)
		end
		return cf(
			m[1] + m[4] * n[1] + m[5] * n[2] + m[6] * n[3], m[2] + m[7] * n[1] + m[8] * n[2] + m[9] * n[3], m[3] + m[10] * n[1] + m[11] * n[2] + m[12] * n[3],
			m[4] * n[4] + m[5] * n[7] + m[6] * n[10], m[4] * n[5] + m[5] * n[8] + m[6] * n[11], m[4] * n[6] + m[5] * n[9] + m[6] * n[12],
			m[7] * n[4] + m[8] * n[7] + m[9] * n[10], m[7] * n[5] + m[8] * n[8] + m[9] * n[11], m[7] * n[6] + m[8] * n[9] + m[9] * n[12],
			m[10] * n[4] + m[11] * n[7] + m[12] * n[10], m[10] * n[5] + m[11] * n[8] + m[12] * n[11], m[10] * n[6] + m[11] * n[9] + m[12] * n[12])
	end,
	__add = function(m, p) return cf(m[1] + p.X, m[2] + p.Y, m[3] + p.Z, table.unpack(m, 4, 12)) end,
	__eq = function(a, b)
		for i = 1, 12 do if a[i] ~= b[i] then return false end end
		return true
	end,
})
function CF.Inverse(m)
	local r = cf(0, 0, 0, m[4], m[7], m[10], m[5], m[8], m[11], m[6], m[9], m[12])
	local p = r * v3(-m[1], -m[2], -m[3])
	r[1], r[2], r[3] = p.X, p.Y, p.Z
	return r
end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.GetComponents(m) return table.unpack(m, 1, 12) end
function CF.ToOrientation(m) return math.asin(math.clamp(-m[9], -1, 1)), math.atan2(m[6], m[12]), math.atan2(m[7], m[8]) end
function CF.Lerp(a, b, t)
	local r = table.create(12)
	for i = 1, 12 do r[i] = a[i] + (b[i] - a[i]) * t end
	return cf(table.unpack(r))
end
local function angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return cf(0, 0, 0, cy * cz, -cy * sz, sy, cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy, sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy)
end
local CFrame = { Angles = angles }
function CFrame.new(x, y, z)
	if type(x) == "table" then x, y, z = x.X, x.Y, x.Z end
	return cf(x or 0, y or 0, z or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
end
CFrame.identity = CFrame.new()
function CFrame.lookAt(at, to)
	local back = (at - to).Unit
	local up = if math.abs(back.Y) > 0.9999 then v3(0, 0, 1) else v3(0, 1, 0)
	local right = up:Cross(back).Unit
	local top = back:Cross(right)
	return cf(at.X, at.Y, at.Z, right.X, top.X, back.X, right.Y, top.Y, back.Y, right.Z, top.Z, back.Z)
end

-- Colours, UI sizes and the other small values ----------------------------------
local C3 = {}
local c3m
local function c3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, c3m) end
c3m = class("Color3", C3, { __eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end })
function C3.Lerp(a, b, t) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local Color3 = { new = c3 }
function Color3.fromRGB(r, g, b) return c3(r / 255, g / 255, b / 255) end
function Color3.fromHSV(h, s, v)
	local function f(n)
		local k = (n + h * 6) % 6
		return v - v * s * math.max(0, math.min(k, 4 - k, 1))
	end
	return c3(f(5), f(3), f(1))
end
local UDim, UDim2 = {}, {}
local U2 = {}
local udm = class("UDim", {}, { __eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end })
local u2m = class("UDim2", U2, { __eq = function(a, b) return a.X == b.X and a.Y == b.Y end })
function UDim.new(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, udm) end
function UDim2.new(xs, xo, ys, yo) return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, u2m) end
function UDim2.fromScale(x, y) return UDim2.new(x, 0, y, 0) end
function UDim2.fromOffset(x, y) return UDim2.new(0, x, 0, y) end
function U2.Lerp(a, b, t)
	local function m(p, q) return p + (q - p) * t end
	return UDim2.new(m(a.X.Scale, b.X.Scale), m(a.X.Offset, b.X.Offset), m(a.Y.Scale, b.Y.Scale), m(a.Y.Offset, b.Y.Offset))
end
local function record(name)
	local meta = class(name, {})
	return { new = function(...) return setmetatable({ name = name, ... }, meta) end }
end

local enumItem = class("EnumItem", {}, { __tostring = function(e) return `Enum.{e.Type}.{e.Name}` end })
local PRIORITY = { First = 0, Input = 100, Camera = 200, Character = 300, Last = 2000 }
local Enum = setmetatable({}, { __index = function(all, group)
	all[group] = setmetatable({}, { __index = function(items, name)
		items[name] = setmetatable({ Name = name, Type = group, Value = PRIORITY[name] or 0 }, enumItem)
		return items[name]
	end })
	return all[group]
end })

-- Instances ----------------------------------------------------------------------
local PARENT_CLASS = {
	Part = "BasePart", MeshPart = "BasePart", BasePart = "PVInstance", Model = "PVInstance", Frame = "GuiObject", TextLabel = "GuiObject",
	TextButton = "GuiObject", GuiObject = "GuiBase", ScreenGui = "GuiBase",
}
local DEFAULTS = {
	BasePart = { Size = v3(4, 1.2, 2), Material = Enum.Material.Plastic, Shape = Enum.PartType.Block, CFrame = CFrame.identity, Color = c3(0.64, 0.64, 0.65), Transparency = 0, Anchored = false, CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true, Massless = false, Reflectance = 0, AssemblyLinearVelocity = v3() },
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 26, JumpHeight = 9, MoveDirection = v3(), Jump = false },
	GuiObject = { Visible = true, Position = UDim2.new(), Size = UDim2.new(), AnchorPoint = v2(), Rotation = 0, BackgroundTransparency = 0, BackgroundColor3 = c3(0.64, 0.64, 0.65), LayoutOrder = 0, ZIndex = 1 },
	TextLabel = { Text = "Label", TextTransparency = 0, TextStrokeTransparency = 1, TextColor3 = c3(), TextSize = 14 },
	TextButton = { Text = "Button", TextTransparency = 0, TextStrokeTransparency = 1, TextColor3 = c3(), TextSize = 14 },
	UIStroke = { Enabled = true, Thickness = 1, Transparency = 0, Color = c3() },
	UIScale = { Scale = 1 },
	Sound = { Playing = false, Volume = 0.5, PlaybackSpeed = 1 },
	Highlight = { Enabled = true },
	InputAction = { Enabled = true },
	Attachment = { WorldPosition = v3(), CFrame = CFrame.identity },
	Camera = { CFrame = CFrame.identity, FieldOfView = 70 },
	ColorCorrectionEffect = { Enabled = true, Saturation = 0, Contrast = 0, TintColor = c3(1, 1, 1) },
}
local SIGNALS = {}
for name in string.gmatch("Died Heartbeat RenderStepped Stepped PlayerAdded PlayerRemoving CharacterAdded OnServerEvent OnClientEvent Pressed Released JumpRequest Completed MenuOpened MenuClosed Destroying", "%a+") do
	SIGNALS[name] = true
end

return function(sources, options)
	options = options or {}
	local world = { now = 0, ctx = "server", errors = {}, warnings = {}, created = {}, writes = 0, sent = {}, players = {}, characters = {}, latency = options.latency or 0, loadTime = options.loadTime or 0.2 }
	math.randomseed(options.seed or 1)

	-- Threads, waits and signals ----------------------------------------------------
	local context = setmetatable({}, { __mode = "k" })
	local sleeping, serial, deferred = {}, 0, {}
	local function report(thread, message)
		table.insert(world.errors, `[{world.ctx}] {message}\n{debug.traceback(thread)}`)
	end
	local function resume(thread, ctx, ...)
		local before = world.ctx
		world.ctx = ctx
		context[thread] = ctx
		local ok, message = coroutine.resume(thread, ...)
		if not ok then report(thread, message) end
		world.ctx = before
		return thread
	end
	local function before(a, b) return a.at < b.at or (a.at == b.at and a.id < b.id) end
	local function sleep(at, thread, ctx, ...)
		serial += 1
		local item = { at = at, id = serial, thread = thread, ctx = ctx, args = table.pack(...) }
		local i = #sleeping + 1
		sleeping[i] = item
		while i > 1 and before(sleeping[i], sleeping[i // 2]) do
			sleeping[i], sleeping[i // 2] = sleeping[i // 2], sleeping[i]
			i //= 2
		end
	end
	local function wake()
		local top = sleeping[1]
		local last = table.remove(sleeping)
		if #sleeping > 0 then
			sleeping[1] = last
			local i = 1
			while true do
				local child = i * 2
				if child < #sleeping and before(sleeping[child + 1], sleeping[child]) then child += 1 end
				if child > #sleeping or not before(sleeping[child], sleeping[i]) then break end
				sleeping[i], sleeping[child] = sleeping[child], sleeping[i]
				i = child
			end
		end
		return top
	end
	local function threadOf(f) return if type(f) == "thread" then f else coroutine.create(f) end
	local task = {}
	function task.spawn(f, ...) return resume(threadOf(f), world.ctx, ...) end
	function task.defer(f, ...) table.insert(deferred, { threadOf(f), world.ctx, ... }) end
	function task.delay(t, f, ...) sleep(world.now + math.max(t or 0, 1e-4), threadOf(f), world.ctx, ...) end
	function task.wait(t)
		local start = world.now
		sleep(start + math.max(t or 0, 1e-4), coroutine.running(), world.ctx)
		coroutine.yield()
		return world.now - start
	end
	local function flush()
		while #deferred > 0 do
			local batch = deferred
			deferred = {}
			for _, item in batch do resume(item[1], item[2], table.unpack(item, 3)) end
		end
	end

	local Signal = {}
	Signal.__index = Signal
	local function signal() return setmetatable({ list = {} }, Signal) end
	function Signal:Connect(f)
		local connection = { Connected = true, f = f, ctx = world.ctx }
		function connection.Disconnect(c)
			if c.Connected then
				c.Connected = false
				local i = table.find(self.list, c)
				if i then table.remove(self.list, i) end
			end
		end
		table.insert(self.list, connection)
		return connection
	end
	function Signal:Once(f)
		local c
		c = self:Connect(function(...) c:Disconnect() f(...) end)
		return c
	end
	function Signal:Wait()
		local thread = coroutine.running()
		self:Once(function(...) task.defer(thread, ...) end)
		return coroutine.yield()
	end
	function Signal:fire(only, ...)
		local list = table.clone(self.list)
		if options.newestFirst then -- Roblox promises no order, so half the tests run it backwards
			for i = 1, #list // 2 do list[i], list[#list + 1 - i] = list[#list + 1 - i], list[i] end
		end
		for _, c in list do
			if c.Connected and (only == nil or c.ctx == only) then resume(coroutine.create(c.f), c.ctx, ...) end
		end
	end

	-- Instances -------------------------------------------------------------------------
	local Instance, Methods = {}, {}
	local instance = class("Instance", nil, { __tostring = function(i) return rawget(i, "props").Name end })
	local arenaVersion = 0
	local service

	local function isA(name, wanted)
		while name do
			if name == wanted then return true end
			name = PARENT_CLASS[name]
		end
		return wanted == "Instance"
	end
	local function getSignal(self, name)
		self.signals[name] = self.signals[name] or signal()
		return self.signals[name]
	end
	function Instance.new(name, parent)
		world.created[name] = (world.created[name] or 0) + 1
		local props = { Name = name }
		local at = name
		while at do
			for k, v in DEFAULTS[at] or {} do if props[k] == nil then props[k] = v end end
			at = PARENT_CLASS[at]
		end
		local self = setmetatable({ class = name, props = props, attributes = {}, children = {}, signals = {}, tags = {}, gone = false, madeBy = world.ctx }, instance)
		if parent then self.Parent = parent end
		return self
	end
	instance.__index = function(self, key)
		local method = Methods[key]
		if method then return method end
		local props = rawget(self, "props")
		local value = props[key]
		if value ~= nil then return value end
		if key == "Parent" then return rawget(self, "parent") end
		if key == "ClassName" then return rawget(self, "class") end
		if key == "Position" and props.CFrame then return props.CFrame.Position end
		if SIGNALS[key] then return getSignal(self, key) end
		if key == "AbsoluteSize" then
			local whole, cut = world.viewport or v2(1280, 720), if props.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets then world.notch else nil
			return if cut then v2(whole.X - cut.left - cut.right, whole.Y - cut.bottom) else whole
		end
		if key == "Character" or key == "FloorMaterial" or key == "WorldPivot" then return nil end
		for _, child in rawget(self, "children") do
			if child.props.Name == key then return child end
		end
		error(`{key} is not a valid member of {rawget(self, "class")} "{props.Name}"`, 2)
	end
	local function under(self, root)
		while self do
			if self == root then return true end
			self = rawget(self, "parent")
		end
		return false
	end
	instance.__newindex = function(self, key, value)
		local props = self.props
		if key == "Parent" then
			assert(not self.gone or value == nil, "The Parent property is locked")
			local old = rawget(self, "parent")
			if old == value then return end
			if old then table.remove(old.children, table.find(old.children, self)) end
			rawset(self, "parent", value)
			if value then table.insert(value.children, self) end
			if value == world.workspace and self.class == "Model" and self:FindFirstChildOfClass("Humanoid") then table.insert(world.characters, self) end
			if world.arena and (under(old, world.arena) or under(value, world.arena)) then arenaVersion += 1 end
			return
		elseif key == "Position" and props.CFrame then
			key, value = "CFrame", CFrame.new(value) * props.CFrame.Rotation
		elseif key == "Health" then
			value = math.clamp(value, 0, props.MaxHealth)
			if value <= 0 and props.Health > 0 then
				task.defer(function() getSignal(self, "Died"):fire() end)
			end
		end
		world.writes += 1
		if world.onWrite then world.onWrite(self, key, value) end
		if props[key] == value then return end
		props[key] = value
		local changed = self.signals["changed " .. key]
		if changed then changed:fire() end
	end
	function Methods:IsA(name) return isA(self.class, name) end
	function Methods:GetChildren() return table.clone(self.children) end
	function Methods:GetDescendants()
		local list = {}
		local function add(i) for _, c in i.children do table.insert(list, c) add(c) end end
		add(self)
		return list
	end
	function Methods:FindFirstChild(name)
		for _, c in self.children do if c.props.Name == name then return c end end
		return nil
	end
	function Methods:FindFirstChildOfClass(name)
		for _, c in self.children do if c.class == name then return c end end
		return nil
	end
	function Methods:FindFirstAncestorOfClass(name)
		local at = rawget(self, "parent")
		while at and at.class ~= name do at = rawget(at, "parent") end
		return at
	end
	function Methods:WaitForChild(name, timeout)
		local deadline = world.now + (timeout or 30)
		while true do
			local found = self:FindFirstChild(name)
			if found then return found end
			if world.now >= deadline then
				if not timeout then error(`Infinite yield possible on {self.Name}:WaitForChild("{name}")`) end
				return nil
			end
			task.wait(0.05)
		end
	end
	function Methods:GetFullName() return (if rawget(self, "parent") then self.parent:GetFullName() .. "." else "") .. self.Name end
	function Methods:GetAttribute(name) return self.attributes[name] end
	function Methods:SetAttribute(name, value)
		if self.attributes[name] == value then return end
		self.attributes[name] = value
		if world.onAttribute then world.onAttribute(self, name, value) end
		local changed = self.signals["attribute " .. name]
		if changed then task.defer(function() changed:fire() end) end
	end
	function Methods:GetAttributeChangedSignal(name) return getSignal(self, "attribute " .. name) end
	function Methods:GetPropertyChangedSignal(name) return getSignal(self, "changed " .. name) end
	function Methods:AddTag(tag) self.tags[tag] = true end
	function Methods:Destroy()
		if self.gone then return end
		self.Parent = nil
		rawset(self, "gone", true)
		for _, c in table.clone(self.children) do c:Destroy() end
		for _, s in self.signals do
			for _, c in table.clone(s.list) do c:Disconnect() end
		end
	end
	function Methods:Clone()
		local copy = Instance.new(self.class)
		for k, v in self.props do copy.props[k] = v end
		for k, v in self.attributes do copy.attributes[k] = v end
		for t in self.tags do copy.tags[t] = true end
		for _, c in self.children do c:Clone().Parent = copy end
		return copy
	end
	function Methods:GetPivot()
		if self.class ~= "Model" then return self.CFrame end
		local root = self:FindFirstChild("HumanoidRootPart")
		return if root then root.CFrame else self.props.WorldPivot or CFrame.identity
	end
	function Methods:PivotTo(to)
		local back = self:GetPivot():Inverse()
		for _, part in self:GetDescendants() do
			if part:IsA("BasePart") then part.props.CFrame = if part.Name == "HumanoidRootPart" then to else to * (back * part.props.CFrame) end
		end
	end
	-- Humanoids, sounds, emitters, network owners
	function Methods:MoveTo(at) rawset(self, "goal", at) end
	function Methods:ChangeState() end
	function Methods:LoadAnimation() return { Play = function() end, AdjustSpeed = function() end } end
	function Methods:Play() self.props.Playing = true end
	function Methods:Pause() self.props.Playing = false end
	function Methods:Resume() self.props.Playing = true end
	function Methods:Emit() end
	function Methods:SetNetworkOwner() end
	function Methods:GetState() return rawget(self, "down") == true and self.Enabled end
	-- Remotes. Reliable ones arrive in order, whatever the latency does.
	local arrives = {}
	local function deliver(lane, f)
		local delay = world.latency
		if world.jitter then delay += math.random() * world.jitter end
		if delay <= 0 then return task.defer(f) end
		arrives[lane] = math.max(arrives[lane] or 0, world.now + delay)
		task.delay(arrives[lane] - world.now, f)
	end
	function Methods:FireServer(...)
		local player, args = world.playerOf[world.ctx], table.pack(...)
		assert(player, "FireServer from the server")
		world.sent[self.Name] = (world.sent[self.Name] or 0) + 1
		deliver("up" .. player.Name, function() getSignal(self, "OnServerEvent"):fire("server", player, table.unpack(args, 1, args.n)) end)
	end
	function Methods:FireClient(player, ...)
		assert(world.ctx == "server", "FireClient from a client")
		assert(typeof2(player) == "Instance", "FireClient needs a player")
		world.sent[self.Name] = (world.sent[self.Name] or 0) + 1
		local args = table.pack(...)
		deliver("down" .. player.Name, function()
			if world.onClient then world.onClient(player, self.Name, table.unpack(args, 1, args.n)) end
			getSignal(self, "OnClientEvent"):fire(player.Name, table.unpack(args, 1, args.n))
		end)
	end
	function Methods:FireAllClients(...) for _, p in world.players do self:FireClient(p, ...) end end

	-- Rays against boxes ------------------------------------------------------------------
	local boxes, boxVersion = {}, -1
	local CELL = 40
	local cells = {} -- boxes a short ray starting in that cell could meet
	local function box(part, grow)
		local m, s = part.props.CFrame, part.props.Size
		local hx, hy, hz = s.X / 2 + (grow or 0), s.Y / 2 + (grow or 0), s.Z / 2 + (grow or 0)
		return { part, m[1], m[2], m[3], hx, hy, hz, m,
			math.abs(m[4]) * hx + math.abs(m[5]) * hy + math.abs(m[6]) * hz, math.abs(m[7]) * hx + math.abs(m[8]) * hy + math.abs(m[9]) * hz, math.abs(m[10]) * hx + math.abs(m[11]) * hy + math.abs(m[12]) * hz }
	end
	local function hitBox(b, ox, oy, oz, dx, dy, dz)
		local rx, ry, rz = b[2] - ox, b[3] - oy, b[4] - oz
		-- the ray's own bounds first: most boxes end here
		if (if dx > 0 then rx - b[9] > dx or rx + b[9] < 0 else rx + b[9] < dx or rx - b[9] > 0) then return nil end
		if (if dz > 0 then rz - b[11] > dz or rz + b[11] < 0 else rz + b[11] < dz or rz - b[11] > 0) then return nil end
		if (if dy > 0 then ry - b[10] > dy or ry + b[10] < 0 else ry + b[10] < dy or ry - b[10] > 0) then return nil end
		local m = b[8]
		local near, far, axis, sign = 0, 1, 0, 1
		for k = 0, 2 do
			local ax, ay, az = m[4 + k], m[7 + k], m[10 + k]
			local e, f, h = ax * rx + ay * ry + az * rz, ax * dx + ay * dy + az * dz, b[5 + k]
			if math.abs(f) > 1e-9 then
				local t1, t2, s = (e + h) / f, (e - h) / f, 1
				if t1 > t2 then t1, t2, s = t2, t1, -1 end
				if t1 > near then near, axis, sign = t1, k + 1, s end
				if t2 < far then far = t2 end
				if near > far then return nil end
			elseif -e - h > 0 or -e + h < 0 then
				return nil
			end
		end
		if axis == 0 then return nil end -- starts inside: Roblox does not report those either
		return near, v3(m[3 + axis] * sign, m[6 + axis] * sign, m[9 + axis] * sign)
	end
	local function arenaBoxes(ox, oz, dx, dz)
		if boxVersion ~= arenaVersion then
			boxes, boxVersion = {}, arenaVersion
			for _, part in if world.arena then world.arena:GetDescendants() else {} do
				if part:IsA("BasePart") and part.CanQuery then table.insert(boxes, box(part)) end
			end
			cells = {}
			for _, b in boxes do
				for i = (b[2] - b[9]) // CELL - 1, (b[2] + b[9]) // CELL + 1 do
					for j = (b[4] - b[11]) // CELL - 1, (b[4] + b[11]) // CELL + 1 do
						local key = i * 1000 + j
						cells[key] = cells[key] or {}
						table.insert(cells[key], b)
					end
				end
			end
		end
		if math.abs(dx) < CELL and math.abs(dz) < CELL then return cells[ox // CELL * 1000 + oz // CELL] or {} end
		return boxes
	end
	local function cast(origin, along, params, radius)
		world.rays = (world.rays or 0) + 1
		local best, normal, part = math.huge, nil, nil
		local ox, oy, oz, dx, dy, dz = origin.X, origin.Y, origin.Z, along.X, along.Y, along.Z
		for _, b in arenaBoxes(ox, oz, dx, dz) do
			local t, n = hitBox(b, ox, oy, oz, dx, dy, dz)
			if t and t < best then best, normal, part = t, n, b[1] end
		end
		if params.FilterType == Enum.RaycastFilterType.Exclude then
			for _, model in world.characters do
				if not table.find(params.FilterDescendantsInstances, model) and rawget(model, "parent") then
					for _, p in model.children do
						if p:IsA("BasePart") and p.CanQuery then
							local t, n = hitBox(box(p, radius), ox, oy, oz, dx, dy, dz)
							if t and t < best then best, normal, part = t, n, p end
						end
					end
				end
			end
		end
		if not part then return nil end
		return { Position = origin + along * best, Normal = normal, Distance = along.Magnitude * best, Instance = part, Material = part.Material }
	end
	function Methods:Raycast(origin, along, params) return cast(origin, along, params) end
	function Methods:Spherecast(origin, radius, along, params) return cast(origin, along, params, radius) end

	-- Characters ----------------------------------------------------------------------------
	local function body(name)
		local model = Instance.new("Model")
		model.Name = name
		for _, p in { { "HumanoidRootPart", v3(2, 2, 1), 0 }, { "UpperTorso", v3(2, 1.6, 1), 0.2 }, { "Head", v3(1.2, 1.2, 1.2), 1.6 }, { "RightHand", v3(0.6, 0.6, 0.6), -0.6 }, { "LowerTorso", v3(2, 2.6, 1), -1.6 } } do
			local part = Instance.new("Part", model)
			part.Name, part.Size, part.CFrame = p[1], p[2], CFrame.new(0, p[3], 0)
		end
		Instance.new("Animator", Instance.new("Humanoid", model))
		return model
	end
	local down = { FilterType = Enum.RaycastFilterType.Include }
	local function physics(dt)
		for i = #world.characters, 1, -1 do
			local model = world.characters[i]
			local root = not model.gone and model:FindFirstChild("HumanoidRootPart")
			if not root then
				table.remove(world.characters, i)
				continue
			end
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if root.props.Anchored or humanoid.Health <= 0 or rawget(model, "parent") ~= world.workspace then continue end
			local v, at = root.props.AssemblyLinearVelocity, root.props.CFrame.Position
			local floor = cast(at, v3(0, -3.3 + math.min(v.Y * dt, 0), 0), down)
			local grounded = floor ~= nil and v.Y <= 0.01
			local way = humanoid.MoveDirection
			local goal = rawget(humanoid, "goal")
			if goal then
				local flat = v3(goal.X - at.X, 0, goal.Z - at.Z)
				way = if flat.Magnitude > 1 then flat.Unit else v3()
			end
			humanoid.props.FloorMaterial = if grounded then Enum.Material.Concrete else Enum.Material.Air
			if grounded then
				v = v3(way.X * humanoid.WalkSpeed, 0, way.Z * humanoid.WalkSpeed)
				at = v3(at.X, floor.Position.Y + 3, at.Z)
				if humanoid.Jump then v = v3(v.X, math.sqrt(2 * GRAVITY * humanoid.JumpHeight), v.Z) end
			else
				v = v3(v.X, v.Y - GRAVITY * dt, v.Z)
			end
			humanoid.props.Jump = false
			local flat = v3(v.X, 0, v.Z)
			if flat.Magnitude > 0.1 and cast(at, flat.Unit * (1.2 + flat.Magnitude * dt), down) then v = v3(0, v.Y, 0) end
			root.props.AssemblyLinearVelocity = v
			model:PivotTo(CFrame.new(at + v * dt))
			if at.Y < -200 then humanoid.Health = 0 end
		end
	end

	-- Services --------------------------------------------------------------------------------
	local services = {}
	service = function(name)
		services[name] = services[name] or (function()
			local s = Instance.new(name)
			s.props.Name = name
			return s
		end)()
		return services[name]
	end
	local game = { GetService = function(_, name) return service(name) end }
	local workspace = service("Workspace")
	world.workspace = workspace
	Instance.new("Terrain", workspace)
	workspace.props.CurrentCamera = Instance.new("Camera", workspace)
	service("UserInputService").props.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
	service("GuiService").props.MenuIsOpen, service("GuiService").props.ReducedMotionEnabled = false, false
	function Methods:GetServerTimeNow() return START.shared + world.now end

	-- RunService
	local binds = {}
	function Methods:BindToRenderStep(name, priority, f)
		table.insert(binds, { name = name, at = priority, f = f, ctx = world.ctx })
		table.sort(binds, function(a, b) return a.at < b.at end)
	end
	-- Tweens
	local tweens = {}
	local EASE = {
		Linear = function(t) return t end,
		Quad = function(t) return t * t end,
		Back = function(t) return t * t * (2.70158 * t - 1.70158) end,
	}
	function Methods:Create(item, info, goal)
		local tween = { item = item, info = info, goal = goal, Completed = signal() }
		function tween.Play(t)
			for _, other in tweens do
				if other.item == item then for k in goal do other.goal[k] = nil end end
			end
			t.born, t.from = world.now, {}
			for k in goal do t.from[k] = item[k] end
			table.insert(tweens, t)
		end
		return tween
	end
	local function stepTweens()
		for i = #tweens, 1, -1 do
			local t = tweens[i]
			local time, style, way, _, _, wait = table.unpack(t.info, 1, 6)
			local x = math.clamp((world.now - t.born - (wait or 0)) / (time or 1), 0, 1)
			local ease = EASE[if style then style.Name else "Quad"]
			local y = if way and way.Name == "In" then ease(x) else 1 - ease(1 - x)
			if not t.item.gone then
				for k, to in t.goal do
					local from = t.from[k]
					t.item[k] = if type(to) == "number" then from + (to - from) * y elseif typeof2(to) == "Vector3" then from + (to - from) * y else from:Lerp(to, y)
				end
			end
			if x >= 1 then
				table.remove(tweens, i)
				t.Completed:fire()
			end
		end
	end
	world.tweens = tweens
	function Methods:AddItem(item, time) task.delay(time, function() item:Destroy() end) end
	-- Studio services
	function Methods:SetWaypoint() end
	function Methods:GetTagged(tag)
		local list = {}
		for _, item in workspace:GetDescendants() do if item.tags[tag] then table.insert(list, item) end end
		return list
	end
	function Methods:HasTag(item, tag)
		if tag == nil then return self.tags[item] == true end
		return item.tags[tag] == true
	end
	-- Players
	function Methods:GetPlayers() return table.clone(world.players) end
	function Methods:CreateHumanoidModelFromDescriptionAsync()
		task.wait(0.05)
		return body("Bot")
	end
	function Methods:LoadCharacterAsync()
		task.wait(world.loadTime)
		if world.failLoad and world.failLoad(self) then error("LoadCharacterAsync failed") end
		if not rawget(self, "parent") then return end
		if self.Character then self.Character:Destroy() end
		local character = body(self.Name)
		self.Character = character
		character.Parent = workspace
		getSignal(self, "CharacterAdded"):fire(nil, character)
	end
	function Methods:SetCoreGuiEnabled() end
	function Methods:Stop() self.props.Playing = false end
	function Methods:BulkMoveTo(parts, places)
		assert(#parts == #places, "BulkMoveTo needs as many places as parts")
		world.writes += 1
		for i, part in parts do part.props.CFrame = places[i] end
	end

	-- Environment for the game's own scripts -------------------------------------------------------
	local scripts = Instance.new("Folder", service("StarterPlayer"))
	scripts.Name = "StarterPlayerScripts"
	local roots = { shared = { service("ReplicatedStorage"), "Shared" }, server = { service("ServerScriptService"), "Server" }, client = { scripts, "Client" } }
	for path, source in sources do
		local parts = string.split(path, "/")
		if parts[1] ~= "src" then continue end
		local at, top = roots[parts[2]][1], roots[parts[2]][2]
		local names = { top, table.unpack(parts, 3, #parts - 1) }
		local file = parts[#parts]
		if not string.find(file, "^init%.") then table.insert(names, (string.gsub(file, "%.luau$", ""))) end
		for _, name in names do
			at = at:FindFirstChild(name) or (function()
				local f = Instance.new("Folder", at)
				f.Name = name
				return f
			end)()
		end
		rawset(at, "source", source)
		rawset(at, "path", path)
	end
	local loaded = {}
	local mathLib = setmetatable({}, { __index = math })
	local envs = {}
	local function environment(ctx)
		if envs[ctx] then return envs[ctx] end
		local env = {
			game = game, workspace = workspace, Instance = Instance, Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame, Color3 = Color3, UDim = UDim, UDim2 = UDim2, Enum = Enum, task = task,
			typeof = typeof2, math = mathLib,
			ColorSequence = record("ColorSequence"), ColorSequenceKeypoint = record("ColorSequenceKeypoint"), NumberSequence = record("NumberSequence"), NumberRange = record("NumberRange"), TweenInfo = record("TweenInfo"),
			RaycastParams = { new = function() return {} end },
			Random = { new = function(seed)
				local state = seed
				local function roll()
					state = (state * 16807) % 2147483647
					return state / 2147483647
				end
				return { NextNumber = function(_, a, b) return a + (b - a) * roll() end, NextInteger = function(_, a, b) return a + math.floor(roll() * (b - a + 1)) end }
			end },
			os = { clock = function() return (if ctx == "server" then START.server else START.client) + world.now end },
			warn = function(...)
				local words = {}
				for _, w in { ... } do table.insert(words, tostring(w)) end
				table.insert(world.warnings, table.concat(words, " "))
			end,
		}
		envs[ctx] = setmetatable(env, { __index = getfenv(0) })
		return env
	end
	local function run(module, ctx)
		loaded[ctx] = loaded[ctx] or {}
		local found = loaded[ctx][module]
		if found then return found.value end
		local f, problem = loadstring(module.source, "=" .. module.path)
		assert(f, problem)
		local env = setmetatable({ script = module, require = function(m) return run(m, ctx) end }, { __index = environment(ctx) })
		found = { value = setfenv(f, env)() }
		loaded[ctx][module] = found
		return found.value
	end
	-- A module as one side sees it: world.module("Server.Systems.Fighters"), world.module("Shared.Config", "Ann")
	function world.module(path, ctx)
		local parts = string.split(path, ".")
		local at = roots[string.lower(parts[1])][1]
		for _, name in parts do at = at:FindFirstChild(name) or error("no module " .. path) end
		return run(at, ctx or "server")
	end
	function world.evaluate(source)
		local f, problem = loadstring(source, "=step")
		assert(f, problem)
		return setfenv(f, environment("server"))()
	end
	function world.script(source, name)
		local f, problem = loadstring(source, "=" .. name)
		assert(f, problem)
		return task.spawn(setfenv(f, environment("server")))
	end

	-- Driving it --------------------------------------------------------------------------------------
	world.playerOf = {}
	function world.step(dt)
		world.now += dt
		if not world.noPhysics then physics(dt) end
		local looked = world.camera == nil
		for _, b in binds do
			if not looked and b.at > PRIORITY.Camera then
				looked = true
				world.camera(dt)
			end
			resume(coroutine.create(b.f), b.ctx, dt)
		end
		getSignal(service("RunService"), "RenderStepped"):fire(nil, dt)
		stepTweens()
		while sleeping[1] and sleeping[1].at <= world.now + 1e-9 do
			local item = wake()
			resume(item.thread, item.ctx, table.unpack(item.args, 1, item.args.n))
			flush()
		end
		getSignal(service("RunService"), "Heartbeat"):fire(nil, dt)
		flush()
	end
	function world.run(seconds, each, dt)
		dt = dt or 1 / 60
		for _ = 1, math.round(seconds / dt) do
			if each then each(dt) end
			world.step(dt)
		end
	end
	function world.buildArena()
		local done = false
		task.spawn(function()
			world.script(sources["studio/01-arena.luau"], "studio/01-arena.luau")
		end)
		while #sleeping > 0 do world.step(0.5) end
		world.arena = workspace:FindFirstChild("Arena")
		down.FilterDescendantsInstances = { world.arena }
		arenaVersion += 1
		return done
	end
	function world.startServer()
		task.spawn(function() run(roots.server[1]:FindFirstChild("Server"), "server") end)
		flush()
	end
	function world.join(name, id)
		local player = Instance.new("Player", service("Players"))
		player.Name, player.DisplayName, player.UserId, player.Presence = name, name, id, Enum.PlayerPresence.Connected
		Instance.new("PlayerGui", player).Name = "PlayerGui"
		table.insert(world.players, player)
		world.playerOf[name] = player
		getSignal(service("Players"), "PlayerAdded"):fire(nil, player)
		flush()
		return player
	end
	function world.leave(player)
		getSignal(service("Players"), "PlayerRemoving"):fire(nil, player)
		table.remove(world.players, table.find(world.players, player))
		if player.Character then player.Character:Destroy() end
		player:Destroy()
		flush()
	end
	function world.startClient(player)
		environment(player.Name)
		service("Players").props.LocalPlayer = player
		world.as(player.Name, function() run(roots.client[1]:FindFirstChild("Client"), player.Name) end)
		flush()
	end
	-- Runs something as if that side had written it.
	function world.as(ctx, f, ...)
		return resume(coroutine.create(f), ctx, ...)
	end
	function world.send(player, remote, ...)
		local args = table.pack(...)
		world.as(player.Name, function() service("ReplicatedStorage").Remotes:FindFirstChild(remote):FireServer(table.unpack(args, 1, args.n)) end)
	end
	-- The one full client's keys.
	function world.hold(action, on) rawset(service("ReplicatedStorage").FpsInput:FindFirstChild(action), "down", on) end
	function world.press(action) getSignal(service("ReplicatedStorage").FpsInput:FindFirstChild(action), "Pressed"):fire() end
	function world.clock() return START.server + world.now end
	world.service, world.Instance, world.Enum, world.task, world.typeof = service, Instance, Enum, task, typeof2
	world.Vector3, world.Vector2, world.CFrame, world.Color3, world.UDim2 = Vector3, Vector2, CFrame, Color3, UDim2
	world.signalOf, world.methods = getSignal, Methods
	return world
end
