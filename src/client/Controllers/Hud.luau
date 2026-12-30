--!strict
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local Combat = require(script.Parent.Combat)
local FX = require(script.Parent.FX)
local Input = require(script.Parent.Input)
local Movement = require(script.Parent.Movement)
local Sounds = require(script.Parent.Sounds)
local Weapon = require(script.Parent.Weapon)

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local PANEL = Color3.fromRGB(14, 11, 28)
local CYAN = Color3.fromRGB(0, 229, 255)
local PINK = Color3.fromRGB(255, 45, 170)
local GOLD = Color3.fromRGB(255, 210, 40) -- the player's own: name, kills, rage
local RED = Color3.fromRGB(255, 80, 100) -- the last 30 seconds
-- Four sizes of text: announcements, the numbers checked mid-fight, messages, and lists.
local TITLE, NUMBER, MESSAGE, LIST = 64, 44, 28, 18
local MULTI: { [number]: string } = { [2] = "雙殺", [3] = "三殺", [4] = "四殺", [5] = "五殺" }
local STREAK: { [number]: string } = { [5] = "殺紅眼了", [8] = "無人能擋", [12] = "神擋殺神", [16] = "你就是傳說" }
local GAP = 6 -- between weapon slots
local FEED_LINES = 4
local LEADERS = 4 -- lines of standings during a match; the result screen shows everyone
local TIPS_TIME = 20

local player = Players.LocalPlayer
local Hud = {}

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local item = Instance.new(class) :: any
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function group(parent: Instance, props: { [string]: any }): any
	local frame = make("Frame", parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	for key, value in props do
		frame[key] = value
	end
	return frame
end

-- Text straight over the arena, outlined so it reads against anything.
local function label(parent: Instance, size: number, props: { [string]: any }): TextLabel
	local text = make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextColor3 = WHITE,
		TextSize = size,
		TextStrokeTransparency = 0.5,
		Text = "",
	})
	for key, value in props do
		text[key] = value
	end
	return text
end

-- Returns the part that fills up, and the track behind it.
local function bar(parent: Instance, y: number, height: number, color: Color3): (Frame, Frame)
	local track = make("Frame", parent, {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
	})
	return make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }), track
end

-- A dark box of lines, each with something on the left and something on the right.
type Line = { frame: Frame, left: TextLabel, right: TextLabel }
local function list(parent: Instance, order: number, count: number): (Frame, { Line })
	local box = make("Frame", parent, { Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, BackgroundColor3 = PANEL, BackgroundTransparency = 0.2 })
	make("UIListLayout", box, { SortOrder = Enum.SortOrder.LayoutOrder })
	make("UIPadding", box, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) })
	local lines = {}
	for i = 1, count do
		local frame = group(box, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = i, Visible = false })
		local function side(size: UDim2, align: Enum.TextXAlignment): TextLabel
			return label(frame, LIST, { Size = size, Font = Enum.Font.GothamBold, TextStrokeTransparency = 1, TextXAlignment = align, TextTruncate = Enum.TextTruncate.AtEnd })
		end
		lines[i] = { frame = frame, left = side(UDim2.new(1, -34, 1, 0), Enum.TextXAlignment.Left), right = side(UDim2.fromScale(1, 1), Enum.TextXAlignment.Right) }
	end
	return box, lines
end

function Hud.start()
	for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
	local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "Hud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
	})
	-- Damage reddens only the edges of the screen, so the middle stays readable.
	local edges = {}
	for i, size in { UDim2.fromScale(0.2, 1), UDim2.fromScale(1, 0.28), UDim2.fromScale(0.2, 1), UDim2.fromScale(1, 0.28) } do
		local corner = if i > 2 then Vector2.one else Vector2.zero
		local edge = make("Frame", gui, {
			AnchorPoint = corner,
			Position = UDim2.fromScale(corner.X, corner.Y),
			Size = size,
			BackgroundColor3 = Color3.fromRGB(255, 0, 40),
			BackgroundTransparency = 1,
		})
		make("UIGradient", edge, { Rotation = (i - 1) * 90, Transparency = NumberSequence.new(0, 1) })
		edges[i] = edge
	end
	-- A rainbow around the screen means rage, and nothing else uses one.
	local borderStroke = make("UIStroke", group(gui, {}), { Color = WHITE, Enabled = false, BorderStrokePosition = Enum.BorderStrokePosition.Inner })
	local rainbow = {}
	for i = 0, 6 do
		rainbow[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.9, 1))
	end
	local borderGradient = make("UIGradient", borderStroke, { Color = ColorSequence.new(rainbow) })

	-- Crosshair, in the middle of the whole screen because that is where the camera looks
	local centre = group(gui, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new() })
	local centreScale = make("UIScale", centre, {})
	local lines, marks = {}, {}
	for i = 0, 3 do
		lines[i] = make("Frame", centre, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = if i % 2 == 0 then UDim2.fromOffset(3, 12) else UDim2.fromOffset(12, 3),
			BackgroundColor3 = WHITE,
		})
		make("UIStroke", lines[i], { Color = BLACK, Thickness = 1, Transparency = 0.2 })
		marks[i] = make("Frame", centre, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(4, 18),
			Rotation = 45 + 90 * i,
			BackgroundTransparency = 1,
		})
	end
	make("Frame", centre, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE })
	local chargeBack = make("Frame", centre, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(0, 44), Size = UDim2.fromOffset(180, 10), BackgroundColor3 = PANEL, Visible = false })
	local chargeFill = make("Frame", chargeBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Config.Weapons.Rainbow.color })

	-- Everything else stays clear of notches, and scales with the screen but never so small that text stops being readable.
	local root = group(gui, {})
	local scale = make("UIScale", root, {})
	local play = group(root, {})

	-- Health, rage and dash, bottom left
	local vitals = group(play, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 30, 1, -24) })
	local healthText = label(vitals, NUMBER, { Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Left })
	local rageText = label(vitals, LIST, { Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Bottom })
	local health = bar(vitals, 50, 22, WHITE)
	local rage = bar(vitals, 78, 12, PINK)
	local dash, dashTrack = bar(vitals, 94, 6, CYAN)

	-- Weapons, bottom right, under the ammo of the one in hand
	local weapons = group(play, { AnchorPoint = Vector2.one })
	local ammo = label(weapons, NUMBER, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(0, -6), Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Right })
	local slots = {}
	for i in Config.Order do
		slots[i] = make("TextButton", weapons, { Font = Enum.Font.GothamBold, TextSize = LIST, AutoButtonColor = false })
		make("UIPadding", slots[i], {})
		Input.addButton("Slot" .. i, slots[i])
	end

	local timer = label(play, NUMBER, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(300, 48) })

	-- Standings, top left, with the controls under them while there is time to read those
	local corner = group(play, { Size = UDim2.fromOffset(270, 0) })
	make("UIListLayout", corner, { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder })
	local board, rows = list(corner, 1, 8)
	local goal = label(board, LIST, { Size = UDim2.new(1, 0, 0, 24), Font = Enum.Font.GothamBold, TextStrokeTransparency = 1, TextTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Left, Text = `先拿到 {Config.Match.killsToWin} 殺獲勝` })
	local tips, tipLines = list(corner, 2, 6)
	tips.AnchorPoint = Vector2.new(0, 1)

	-- Kill feed, top right
	local feed = group(play, { AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(460, 0) })
	make("UIListLayout", feed, { HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	local feedLines: { TextLabel } = {}

	-- Messages
	local shout = label(play, TITLE, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 0, 0, 80), TextTransparency = 1, TextStrokeTransparency = 1 })
	local shoutScale = make("UIScale", shout, {})
	local note = label(play, MESSAGE, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 0, 0, 36), TextTransparency = 1, TextStrokeTransparency = 1 })
	local death = label(play, MESSAGE, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.new(1, -60, 0, 72), TextStrokeTransparency = 0, TextWrapped = true, Visible = false })

	local function pop(text: TextLabel, message: string, color: Color3, hold: number)
		text.Text, text.TextColor3 = message, color
		text.TextTransparency, text.TextStrokeTransparency = 0, 0.2
		TweenService:Create(text, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	local function shoutOut(message: string, color: Color3)
		pop(shout, message, color, 1.1)
		shoutScale.Scale = 1.5
		TweenService:Create(shoutScale, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	Combat.onKill = function(info)
		local mine = player:GetAttribute("FighterId")
		local weapon = Config.Weapons[info.weapon]
		local killer = if weapon then info.killerName else nil -- nobody, after a fall or a reset
		if info.victim == mine then
			death.Text = if killer then `被 {killer} 的{weapon.name}轟飛` else "你陣亡了"
			death.Visible = true
			return
		end

		local line = label(feed, LIST, {
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.2,
			Font = Enum.Font.GothamBold,
			TextStrokeTransparency = 1,
			TextColor3 = if info.killer == mine then GOLD else WHITE,
			Text = if killer then `{killer} [{weapon.name}] {info.victimName}` else `{info.victimName} 陣亡`,
		})
		make("UIPadding", line, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
		table.insert(feedLines, line)
		if #feedLines > FEED_LINES then
			(table.remove(feedLines, 1) :: TextLabel):Destroy()
		end
		task.delay(5, function()
			local at = table.find(feedLines, line)
			if at then
				table.remove(feedLines, at)
				line:Destroy()
			end
		end)
		if info.killer == mine then
			pop(note, `擊殺 {info.victimName}`, GOLD, 0.9)
			if info.multi >= 2 then
				shoutOut(MULTI[info.multi] or `{info.multi} 連殺`, GOLD)
			elseif STREAK[info.streak] then
				shoutOut(STREAK[info.streak], GOLD)
			end
		end
	end

	Combat.onFrozen = function(seconds)
		pop(note, "被凍住了", Config.Weapons.Frost.color, seconds)
	end

	-- Touch buttons. When one does nothing it fades instead of hiding, because hiding it under a finger could leave it held down.
	local touch = group(root, {})
	local touchButtons: { [string]: any } = {}
	local touchNames: { [string]: string } = { Fire = "開火", Dash = "衝刺", Rage = "狂暴", Reload = "裝彈" }
	for name, text in touchNames do
		local button = make("TextButton", touch, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = if name == "Fire" then UDim2.fromOffset(120, 120) else UDim2.fromOffset(84, 84),
			Font = Enum.Font.GothamBold,
			Text = text,
			TextSize = MESSAGE,
		})
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { Color = WHITE, Thickness = 2, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		Input.addButton(name, button)
		touchButtons[name] = button
	end

	-- After a match: who won, everyone's kills, and when the next one starts. The standings move here from the corner.
	local shade = make("Frame", root, { BackgroundColor3 = PANEL, BackgroundTransparency = 0.2, Visible = false })
	local result = group(root, { Visible = false })
	make("UIListLayout", result, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 20), SortOrder = Enum.SortOrder.LayoutOrder })
	local resultTitle = label(result, TITLE, { Size = UDim2.new(1, -60, 0, 72), TextScaled = true, LayoutOrder = 0 })
	make("UITextSizeConstraint", resultTitle, { MaxTextSize = TITLE }) -- long names shrink to fit
	local countdown = label(result, MESSAGE, { Size = UDim2.new(1, -60, 0, 36), LayoutOrder = 2 })

	local function onTouch(): boolean
		return UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	local function layout()
		local size = gui.AbsoluteSize
		-- Roblox measures both from just under its own menu buttons, so safe.Min.Y is how tall those are, negated.
		local screen, safe = GuiService:GetInsetArea(Enum.ScreenInsets.None), GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
		local inset = safe.Min - screen.Min
		local fingers = onTouch()
		local barWidth = if fingers then 240 else 330
		local slot = if fingers then Vector2.new(116, 56) else Vector2.new(150, 34)
		-- Roblox's jump button takes the bottom right corner on touch screens: 70 px across on phones, 120 px on tablets.
		-- How far it reaches from the right and the bottom, and where its middle is:
		local reach, middle = Vector2.new(170, 210), 110
		if math.min(safe.Width, safe.Height) <= 500 then
			reach, middle = Vector2.new(95, 90), 60
		end

		-- Health and weapons share the bottom of the screen. If they cannot, an upright screen stacks them and a wide one shrinks everything.
		local s = math.clamp(math.min(size.Y / 720, size.X / 1280), 0.7, 2)
		local fit = (safe.Width - if fingers then reach.X else 0) / (30 + barWidth + 16 + 4 * (slot.X + GAP) - GAP + if fingers then 8 else 30)
		local narrow = fit < s and size.X < size.Y
		if not narrow then
			s = math.min(s, fit)
		end
		reach /= s
		middle /= s
		local width = safe.Width / s
		scale.Scale, centreScale.Scale = s, s
		borderStroke.Thickness = 14 * s
		root.Position, root.Size = UDim2.fromOffset(inset.X, inset.Y), UDim2.fromOffset(width, safe.Height / s)
		shade.Position, shade.Size = UDim2.fromOffset(-inset.X / s, -inset.Y / s), UDim2.fromOffset(size.X / s, size.Y / s)

		-- Bottom: health on the left; weapons on the right, or above when stacked
		local columns, right, bottom = 4, if fingers then reach.X + 8 else 30, 24
		if narrow then
			columns = math.min(4, (width - 60 + GAP) // (slot.X + GAP))
			right, bottom = 30, if fingers then reach.Y + 12 else 140
		end
		local height = math.ceil(#slots / columns) * (slot.Y + GAP) - GAP
		vitals.Size = UDim2.fromOffset(barWidth, 90)
		weapons.Position = UDim2.new(1, -right, 1, -bottom)
		weapons.Size = UDim2.fromOffset(columns * (slot.X + GAP) - GAP, height)
		for i, button in slots do
			local name = Config.Weapons[Config.Order[i]].name
			button.Position = UDim2.fromOffset((i - 1) % columns * (slot.X + GAP), (i - 1) // columns * (slot.Y + GAP))
			button.Size = UDim2.fromOffset(slot.X, slot.Y)
			button.Text = if fingers then name else `{i}  {name}`
			button.TextXAlignment = if fingers then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			button.UIPadding.PaddingLeft = UDim.new(0, if fingers then 0 else 10)
		end

		-- Top, under Roblox's menu, and the messages in between
		local top = 12 - safe.Min.Y / s
		corner.Position = UDim2.fromOffset(30, top)
		feed.Position = UDim2.new(1, -30, 0, if narrow then top + 150 else top)
		shout.Position = UDim2.fromScale(0.5, if narrow then 0.37 else 0.27)
		note.Position = UDim2.fromScale(0.5, if narrow then 0.55 else 0.66)

		-- Above the weapons and their ammo: the controls when stacked, and the touch buttons.
		-- Fire goes over the jump button, under the same thumb, and the rest in a row beside it.
		local above = bottom + height + 58
		tips.Parent = if narrow then play else corner
		tips.Position = UDim2.new(0, 30, 1, -above)
		touch.Visible = fingers
		local fire = if narrow then Vector2.new(90, above + 60) else Vector2.new(middle, reach.Y + 66)
		touchButtons.Fire.Position = UDim2.new(1, -fire.X, 1, -fire.Y)
		for i, name in { "Dash", "Rage", "Reload" } do
			touchButtons[name].Position = UDim2.new(1, -math.max(reach.X, fire.X + 60) - 50 - (i - 1) * 92, 1, -above - 42)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	layout()

	-- What to press, on whatever the player is holding
	local function controls(): { { string } }
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			return {
				{ "下一把武器", Input.gamepadButton("Next") },
				{ "裝彈", Input.gamepadButton("Reload") },
				{ "衝刺", Input.gamepadButton("Dash") },
				{ "二段跳", "空中再跳一次" },
			}
		end
		return {
			{ "換武器", "1–8" },
			{ "裝彈", "R" },
			{ "衝刺", "Shift" },
			{ "二段跳", "空中再按 Space" },
			{ `特效：{FX.levelName()}`, "P" },
			{ `音樂：{if Sounds.musicOn() then "開" else "關"}`, "M" },
		}
	end
	local function rageLabel(): string
		if onTouch() then
			return "狂暴"
		end
		return `按 {if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then Input.gamepadButton("Rage") else "Q"} 狂暴`
	end

	local function fillBoard(everyone: boolean)
		local folder = ReplicatedStorage:FindFirstChild("Fighters")
		local fighters: { Instance } = if folder then folder:GetChildren() else {}
		table.sort(fighters, function(a: Instance, b: Instance)
			local ka, kb = a:GetAttribute("Kills") :: number, b:GetAttribute("Kills") :: number
			return if ka == kb then a.Name < b.Name else ka > kb
		end)
		local mine = 0
		for place, fighter in fighters do
			if fighter.Name == player:GetAttribute("FighterId") then
				mine = place
			end
		end
		local shown = if everyone then #rows else LEADERS
		for i, row in rows do
			local place = if i == shown and mine > shown then mine else i -- the last line is the player's when they are further down
			local fighter = if i <= shown then fighters[place] else nil
			row.frame.Visible = fighter ~= nil
			if fighter then
				local color = if place == mine then GOLD else WHITE
				row.left.Text = `{place}. {fighter:GetAttribute("DisplayName")}{if fighter:GetAttribute("Bot") then "（機器人）" else ""}`
				row.right.Text = `{fighter:GetAttribute("Kills")}`
				row.left.TextColor3, row.right.TextColor3 = color, color
			end
		end
		board.Visible = #fighters > 0
	end

	local wasFull, wasPhase, listsAt = false, "", 0
	local firstAlive: number? = nil
	local effects, music = FX.level, Sounds.musicOn()
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local humanoid = Movement.body()
		local info = Weapon.info()
		local id = Weapon.current
		local weapon = Config.Weapons[id]
		local phase = (ReplicatedStorage:GetAttribute("Phase") or "Waiting") :: string
		local playing, ended = phase == "Playing", phase == "Ended"
		play.Visible = playing
		shade.Visible, result.Visible = ended, ended

		-- Crosshair
		centre.Visible = playing and humanoid ~= nil
		local gap = 9 + math.max(0, 1 - (now - Weapon.lastShot) * 7) * (8 + weapon.recoil * 2)
		if id == "Dragon" then
			gap += 18
		end
		lines[0].Position, lines[2].Position = UDim2.fromOffset(0, -gap), UDim2.fromOffset(0, gap)
		lines[1].Position, lines[3].Position = UDim2.fromOffset(gap, 0), UDim2.fromOffset(-gap, 0)
		local hit = math.clamp(1 - (now - Combat.lastHit) * 5, 0, 1)
		for i, mark in marks do
			local angle = math.rad(45 + 90 * i)
			local out = 14 + hit * 10
			mark.Position = UDim2.fromOffset(math.sin(angle) * out, -math.cos(angle) * out)
			mark.BackgroundTransparency = 1 - hit
			mark.BackgroundColor3 = if Combat.lastHitHead then GOLD else WHITE
		end
		chargeBack.Visible = Weapon.charge > 0
		chargeFill.Size = UDim2.fromScale(Weapon.charge, 1)

		-- Player
		local hp = if humanoid then humanoid.Health / humanoid.MaxHealth else 0
		vitals.Visible = humanoid ~= nil
		health.Size = UDim2.fromScale(hp, 1)
		health.BackgroundColor3 = Color3.fromHSV(hp * 0.36, 0.75, 1)
		healthText.Text = tostring(math.ceil(hp * 100))
		local red = math.max(math.clamp(0.7 - (now - Combat.lastHurt) * 1.5, 0, 0.7), if hp > 0 and hp < 0.3 then 0.45 else 0)
		for _, edge in edges do
			edge.BackgroundTransparency = if playing then 1 - red else 1
		end
		local dashLeft = math.clamp((Movement.dashReadyAt - now) / Config.Move.dashCooldown, 0, 1)
		dash.Size = UDim2.fromScale(1 - dashLeft, 1)
		dashTrack.Visible = dashLeft > 0
		if humanoid then
			death.Visible = false
			firstAlive = firstAlive or now
		end

		local raging = Weapon.raging()
		local power = if info then ((info:GetAttribute("Energy") or 0) :: number) / Config.Rage.full else 0
		local ready = power >= 1 and not raging
		if raging and info then
			local left = (info:GetAttribute("RageUntil") :: number) - workspace:GetServerTimeNow()
			power = left / Config.Rage.duration
			rageText.Text = string.format("狂暴 %.1f", left)
			borderGradient.Rotation = now * 160 % 360
		else
			rageText.Text = if ready then rageLabel() else "狂暴"
		end
		rage.Size = UDim2.fromScale(math.clamp(power, 0, 1), 1)
		local lit = raging or ready
		rage.BackgroundColor3 = if lit then GOLD else PINK
		rageText.TextColor3 = if lit then GOLD else WHITE
		rageText.TextSize = if lit then MESSAGE else LIST
		borderStroke.Enabled = raging and playing
		for name, button in touchButtons do
			local waiting, go = name == "Rage" and not ready, name == "Rage" and ready
			button.BackgroundColor3, button.TextColor3 = if go then GOLD else PANEL, if go then BLACK else WHITE
			button.BackgroundTransparency = if not playing then 1 elseif go then 0 else 0.4
			button.TextTransparency = if not playing then 1 elseif waiting then 0.5 else 0
			button.UIStroke.Enabled = playing
		end
		if ready and not wasFull then
			Sounds.streak(4)
		end
		wasFull = power >= 1

		-- Weapon
		ammo.Text = if raging then "∞" elseif Weapon.reloadEnds[id] then "裝彈中" else `{Weapon.ammo[id]} / {weapon.mag}`
		for i, button in slots do
			local inHand = Config.Order[i] == id
			button.BackgroundColor3, button.BackgroundTransparency = if inHand then weapon.color else PANEL, if inHand then 0 else 0.1
			button.TextColor3 = if inHand then BLACK else WHITE
		end
		if FX.level ~= effects then
			pop(note, `特效：{FX.levelName()}`, WHITE, 0.9)
		elseif Sounds.musicOn() ~= music then
			pop(note, `音樂：{if Sounds.musicOn() then "開" else "關"}`, WHITE, 0.9)
		end
		effects, music = FX.level, Sounds.musicOn()

		-- Match
		local left = math.max(0, ((ReplicatedStorage:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow())
		timer.Text = string.format("%d:%02d", left // 60, math.floor(left % 60))
		timer.TextColor3 = if left < 30 then RED else WHITE
		countdown.Text = `{math.ceil(left)} 秒後開始下一場`
		if phase ~= wasPhase then
			wasPhase, listsAt = phase, 0
			board.Parent = if ended then result else corner
			goal.Visible = not ended
			if playing then
				shoutOut("開打", WHITE)
			elseif ended then
				local won = ReplicatedStorage:GetAttribute("WinnerId") == player:GetAttribute("FighterId")
				local winner = (ReplicatedStorage:GetAttribute("Winner") or "") :: string
				resultTitle.Text = if won then "你贏了" elseif winner ~= "" then `{winner} 獲勝` else "比賽結束"
				resultTitle.TextColor3 = if won then GOLD else WHITE
				Sounds.play("Win")
				if won then
					Sounds.streak(8)
				end
			end
		end

		-- The controls show at first, and again whenever the player is out of the fight.
		tips.Visible = not onTouch() and (humanoid == nil or now - (firstAlive or now) < TIPS_TIME)
		if now > listsAt then
			listsAt = now + 0.25
			fillBoard(ended)
			local wanted = controls()
			for i, line in tipLines do
				local tip = wanted[i]
				line.frame.Visible = tip ~= nil
				if tip then
					line.left.Text, line.right.Text = tip[1], tip[2]
				end
			end
		end
	end)
end

return Hud
