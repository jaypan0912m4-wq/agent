--!strict
-- Everything drawn over the game. Words only where the layout cannot say it: no headings, no captions, nothing twice.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local State = require(ReplicatedStorage.Shared.State)
local Combat = require(script.Parent.Combat)
local FX = require(script.Parent.FX)
local Input = require(script.Parent.Input)
local Movement = require(script.Parent.Movement)
local Sounds = require(script.Parent.Sounds)
local Weapon = require(script.Parent.Weapon)

local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(14, 11, 28)
local CYAN = Color3.fromRGB(0, 229, 255)
local PINK = Color3.fromRGB(255, 45, 170)
local GOLD = Color3.fromRGB(255, 210, 40)
local MUTED = Color3.fromRGB(168, 173, 205)
local MULTI: { [number]: string } = { [2] = "雙殺！", [3] = "三殺！！", [4] = "四殺！！！", [5] = "五殺！！！！" }
local STREAK: { [number]: string } = { [5] = "殺紅眼了", [8] = "無人能擋", [12] = "神擋殺神", [16] = "你就是傳說" }

-- Shown until the player has done it once.
local LESSONS = { { "Next", "%s 換武器" }, { "Dash", "%s 衝刺" }, { "Reload", "%s 裝彈" }, { "Jump", "空中再按 %s 二段跳" } }

local player = Players.LocalPlayer
local Hud = {}

-- Most of the HUD is the same from one frame to the next; only what changed is passed on to Roblox.
local last: { [Instance]: { [string]: any } } = {}
local function set(item: any, key: string, value: any)
	local seen = last[item] or {}
	last[item] = seen
	if seen[key] ~= value then
		seen[key] = value
		item[key] = value
	end
end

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

local function bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local back = make("Frame", parent, {
		AnchorPoint = Vector2.new(0, 1),
		Position = position,
		Size = size,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.3,
	})
	make("UIStroke", back, { Color = color, Thickness = 2, Transparency = 0.3 })
	return make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color })
end

function Hud.start()
	for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
	local function screen(name: string, insets: Enum.ScreenInsets, order: number): any
		return make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = name, ResetOnSpawn = false, ScreenInsets = insets, DisplayOrder = order })
	end
	-- What belongs to the picture reaches every edge; what is read or pressed stays clear of notches.
	local gui, safe = screen("HudPicture", Enum.ScreenInsets.None, 0), screen("Hud", Enum.ScreenInsets.DeviceSafeInsets, 1)
	local shade = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PANEL, BackgroundTransparency = 0.25, Visible = false })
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
	local border = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local borderStroke = make("UIStroke", border, { Thickness = 14, Color = WHITE, Enabled = false, BorderStrokePosition = Enum.BorderStrokePosition.Inner })
	local rainbow = {}
	for i = 0, 6 do
		rainbow[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.9, 1))
	end
	local borderGradient = make("UIGradient", borderStroke, { Color = ColorSequence.new(rainbow) })

	-- Everything else scales with the screen, but never so small that the text stops being readable.
	local root = make("Frame", safe, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local scale = make("UIScale", root, {})
	local result = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })

	-- Crosshair, in the true middle of the screen
	local centre = make("Frame", gui, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(), BackgroundTransparency = 1 })
	local centreScale = make("UIScale", centre, {})
	local lines, marks = {}, {}
	for i = 0, 3 do
		lines[i] = make("Frame", centre, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = if i % 2 == 0 then UDim2.fromOffset(3, 12) else UDim2.fromOffset(12, 3),
			BackgroundColor3 = WHITE,
		})
		make("UIStroke", lines[i], { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.2 })
		marks[i] = make("Frame", centre, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(4, 18),
			Rotation = 45 + 90 * i,
			BackgroundTransparency = 1,
		})
	end
	make("Frame", centre, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE })
	local chargeBack = make("Frame", centre, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(0, 44), Size = UDim2.fromOffset(180, 10), BackgroundColor3 = PANEL, Visible = false })
	local chargeFill = make("Frame", chargeBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE })
	make("UIGradient", chargeFill, { Color = ColorSequence.new(rainbow) })

	-- Health, rage and dash, bottom left
	local vitals = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local health = bar(vitals, UDim2.new(0, 30, 1, -62), UDim2.fromOffset(330, 26), Color3.fromRGB(90, 255, 120))
	local healthText = label(vitals, 40, { Position = UDim2.new(0, 30, 1, -140), Size = UDim2.fromOffset(200, 44), TextXAlignment = Enum.TextXAlignment.Left })
	local energy = bar(vitals, UDim2.new(0, 30, 1, -34), UDim2.fromOffset(330, 16), PINK)
	local energyText = label(vitals, 22, { TextColor3 = GOLD, Position = UDim2.new(0, 374, 1, -58), Size = UDim2.fromOffset(300, 28), TextXAlignment = Enum.TextXAlignment.Left })
	local dash = bar(vitals, UDim2.new(0, 30, 1, -20), UDim2.fromOffset(330, 6), CYAN)

	-- Ammo and weapons, bottom right: two rows of four, the one in hand filled with its colour
	local guns = make("Frame", root, { AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(480, 182), BackgroundTransparency = 1 })
	local ammo = label(guns, 64, { Size = UDim2.new(1, -4, 0, 66), TextXAlignment = Enum.TextXAlignment.Right, RichText = true })
	local slots, numbers = {}, {}
	for i, id in Config.Order do
		local weapon = Config.Weapons[id]
		local slot = make("TextButton", guns, {
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 0.1,
			Font = Enum.Font.GothamBold,
			Text = weapon.name,
			AutoButtonColor = false,
		})
		make("UIStroke", slot, { Color = weapon.color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		numbers[id] = label(slot, 12, { Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(12, 12), TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 1, Text = tostring(i) })
		slots[id] = slot
		Input.addButton("Slot" .. i, slot)
	end

	-- Timer and standings, top
	local timer = label(root, 44, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(300, 48) })
	local board = make("Frame", root, { Position = UDim2.fromOffset(30, 70), Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PANEL, BackgroundTransparency = 0.2 })
	make("UIListLayout", board, {})
	-- Each row fills up behind the name; reaching the line on the right wins the match.
	local rows = {}
	for i = 1, Config.Match.fighters do
		local row = make("Frame", board, { Size = UDim2.new(1, 0, 0, 28), LayoutOrder = i, BackgroundTransparency = 1, Visible = false })
		make("Frame", row, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = CYAN })
		rows[i] = {
			row = row,
			fill = make("Frame", row, { Position = UDim2.fromOffset(0, 1), BackgroundTransparency = 0.78 }),
			name = label(row, 20, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -64, 1, 0), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }),
			score = label(row, 20, { RichText = true, Size = UDim2.new(1, -12, 1, 0), TextXAlignment = Enum.TextXAlignment.Right }),
		}
	end
	-- Above the health number: the gap between the health bar and the weapon slots is narrower than this line.
	local tips = label(vitals, 18, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 30, 1, -146), Size = UDim2.fromOffset(600, 24), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left })

	-- Kill feed, top right
	local feed = make("Frame", root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 70), Size = UDim2.fromOffset(460, 300), BackgroundTransparency = 1 })
	make("UIListLayout", feed, { HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4) })

	-- Big messages, out of the way once the results are up
	local moments = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local shout = label(moments, 84, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.fromOffset(1200, 110), TextTransparency = 1, TextStrokeTransparency = 1 })
	local shoutScale = make("UIScale", shout, {})
	local kill = label(moments, 26, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromOffset(800, 36), TextTransparency = 1, TextStrokeTransparency = 1 })
	local death = label(moments, 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1000, 110), TextColor3 = Color3.fromRGB(255, 70, 100), Visible = false })
	local resultTitle = label(result, 96, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(1300, 120) })
	local resultText = label(result, 34, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(1200, 44) })
	local settings = label(root, 22, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.76), Size = UDim2.fromOffset(1200, 30), Font = Enum.Font.GothamBold, TextColor3 = MUTED })

	local function pop(text: TextLabel, message: string, color: Color3, hold: number)
		text.Text, text.TextColor3 = message, color
		text.TextTransparency, text.TextStrokeTransparency = 0, 0.2
		TweenService:Create(text, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	local function shoutOut(message: string, color: Color3)
		pop(shout, message, color, 1.1)
		shoutScale.Scale = 2.2
		TweenService:Create(shoutScale, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	local touch: Frame
	local onTouch = false
	-- Names can be twenty characters long, and nothing up there has room for two of those.
	local function short(name: string): string
		local room = if onTouch then 8 else 10 -- in Chinese characters; a Latin one is a little over half as wide
		for at, code in utf8.codes(name) do
			room -= if code > 0x2E80 then 1 else 0.62
			if room < 0 then
				return string.sub(name, 1, at - 1) .. "…"
			end
		end
		return name
	end
	Combat.onKill = function(info: Combat.KillInfo)
		local victim, killer = short(info.victimName), short(info.killerName or "")
		local mine = player:GetAttribute("FighterId")
		local weapon = Config.Weapons[info.weapon]
		local line = label(feed, 18, {
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.35,
			Font = Enum.Font.GothamBold,
			TextColor3 = if info.killer == mine then GOLD elseif info.victim == mine then Color3.fromRGB(255, 90, 110) else WHITE,
			Text = if not info.killerName or not weapon then `{victim} 自爆了` elseif onTouch then `{killer} 擊殺 {victim}` else `{killer} [{weapon.name}] {victim}`,
		})
		make("UIPadding", line, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
		task.delay(5, function()
			line:Destroy()
		end)
		local lines = {}
		for _, item in feed:GetChildren() do
			if item:IsA("TextLabel") then
				table.insert(lines, item)
			end
		end
		if #lines > (if onTouch then 2 else 3) then
			lines[1]:Destroy()
		end
		if info.victim == mine then
			death.Text = if info.killerName and weapon then `被 {killer} 的{weapon.name}轟飛` else "你自爆了"
			death.Visible = true
		elseif info.killer == mine then
			pop(kill, `擊殺 {victim}`, GOLD, 0.9)
			if info.multi >= 2 then
				shoutOut(MULTI[info.multi] or `{info.multi} 連殺！！！！！`, Color3.fromHSV(info.multi * 0.13 % 1, 0.75, 1))
			elseif STREAK[info.streak] then
				shoutOut(STREAK[info.streak], PINK)
			end
		end
	end

	player.CharacterAdded:Connect(function()
		death.Visible = false
	end)
	Combat.onFrozen = function(seconds)
		pop(kill, "被凍住了！", Color3.fromRGB(120, 225, 255), seconds)
	end

	-- Touch buttons
	touch = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local touchButtons: { { any } } = {
		{ "Fire", "開火", UDim2.new(1, -330, 1, -292), 120, PINK },
		{ "Dash", "衝刺", UDim2.new(1, -190, 1, -352), 84, CYAN },
		{ "Rage", "狂暴", UDim2.new(1, -300, 1, -422), 84, GOLD },
		{ "Reload", "裝彈", UDim2.new(1, -430, 1, -384), 74, WHITE },
	}
	local pads: { [string]: TextButton } = {}
	for _, spec in touchButtons do
		local button = make("TextButton", touch, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = spec[3],
			Size = UDim2.fromOffset(spec[4], spec[4]),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.4,
			Font = Enum.Font.GothamBlack,
			Text = spec[2],
			TextColor3 = spec[5],
			TextSize = 22,
		})
		make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", button, { Color = spec[5], Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		Input.addButton(spec[1], button)
		pads[spec[1]] = button
	end
	local function arrange()
		onTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local size = safe.AbsoluteSize
		local s = math.clamp(math.min(size.Y / 720, size.X / 1280), 0.7, 2)
		scale.Scale, centreScale.Scale = s, s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		-- On a touch screen Roblox puts its jump button in the corner, so the guns move over and the feed moves up.
		local jump = if math.min(size.X, size.Y) <= 500 then 95 else 170
		local tall = if onTouch then 63 else 50 -- a thumb needs more than a glance does
		guns.Position = UDim2.new(1, if onTouch then -(jump + 12) / s else -26, 1, -24)
		guns.Size = UDim2.fromOffset(if onTouch then 432 else 488, tall * 2 + 82)
		for i, id in Config.Order do
			slots[id].Size = UDim2.new(0.25, -8, 0, tall)
			slots[id].Position = UDim2.new((i - 1) % 4 / 4, 4, 1, if i <= 4 then -tall - 6 else 0)
			slots[id].TextSize = if onTouch then 15 else 16
		end
		feed.Position = UDim2.new(1, -30, 0, if onTouch then 10 else 70)
		shout.TextSize = if onTouch then 34 else 84
		shout.Position = if onTouch then UDim2.new(0.5, 0, 0, 90) else UDim2.fromScale(0.5, 0.29)
		death.TextSize = if onTouch then 26 else 40
		death.Position = UDim2.fromScale(0.5, if onTouch then 0.62 else 0.42)
		kill.TextSize = if onTouch then 22 else 26
		kill.Position = UDim2.fromScale(0.5, if onTouch then 0.61 else 0.64)
		resultTitle.TextSize = if onTouch then 64 else 96
		resultTitle.Position = UDim2.fromScale(0.5, if onTouch then 0.66 else 0.52) -- a long name has to clear the scoreboard
		resultText.Position = UDim2.fromScale(0.5, if onTouch then 0.8 else 0.65)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(arrange)
	safe:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	arrange()

	local learned: { [string]: boolean } = {}
	for _, name in { "Dash", "Reload", "Next" } do
		Input.on(name, function()
			learned[name] = true
		end)
	end
	-- Deferred, because Roblox does not say whether FX and Sounds hear the key before this does.
	Input.on("Effects", function()
		task.defer(function()
			pop(kill, `特效：{FX.levelName()}`, WHITE, 0.9)
		end)
	end)
	Input.on("Music", function()
		task.defer(function()
			pop(kill, `音樂：{if Sounds.musicOn() then "開" else "關"}`, WHITE, 0.9)
		end)
	end)

	local wasRaging, wasFull, wasPhase, boardAt = false, false, "", 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local humanoid = Movement.body()
		local info = Weapon.info()
		local id = Weapon.current
		local weapon = Config.Weapons[id]

		local phase, seconds = State.phase(), State.left()
		local fighting = humanoid ~= nil and phase ~= "Ended"
		local thumbs = fighting and not GuiService.MenuIsOpen
		set(touch, "Visible", thumbs and onTouch)
		Input.allow("Fire", thumbs or not onTouch) -- a button hidden under a thumb would never be let go
		set(ammo, "Visible", fighting)
		set(tips, "Visible", fighting)
		set(kill, "Visible", fighting)

		-- Crosshair
		set(centre, "Visible", fighting)
		local gap = 9 + math.max(0, 1 - (now - Weapon.lastShot) * 7) * (8 + weapon.recoil * 2)
		if id == "Dragon" then
			gap += 18
		end
		set(lines[0], "Position", UDim2.fromOffset(0, -gap))
		set(lines[1], "Position", UDim2.fromOffset(gap, 0))
		set(lines[2], "Position", UDim2.fromOffset(0, gap))
		set(lines[3], "Position", UDim2.fromOffset(-gap, 0))
		local hit = math.clamp(1 - (now - Combat.lastHit) * 5, 0, 1)
		for i, mark in marks do
			local angle = math.rad(45 + 90 * i)
			local out = 14 + hit * 10
			set(mark, "Position", UDim2.fromOffset(math.sin(angle) * out, -math.cos(angle) * out))
			set(mark, "BackgroundTransparency", 1 - hit)
			set(mark, "BackgroundColor3", if Combat.lastHitHead then GOLD else WHITE)
		end
		set(chargeBack, "Visible", Weapon.charge > 0)
		set(chargeFill, "Size", UDim2.fromScale(Weapon.charge, 1))

		-- Player
		local hp = if humanoid then humanoid.Health / humanoid.MaxHealth else 0
		set(health, "Size", UDim2.fromScale(hp, 1))
		set(health, "BackgroundColor3", Color3.fromHSV(hp * 0.36, 0.75, 1))
		set(healthText, "Text", tostring(math.ceil(hp * 100)))
		local red = math.max(math.clamp(0.7 - (now - Combat.lastHurt) * 1.5, 0, 0.7), if hp > 0 and hp < 0.3 then 0.45 else 0)
		for _, edge in edges do
			set(edge, "BackgroundTransparency", 1 - red)
		end
		local wait = math.clamp((Movement.dashReadyAt - now) / Config.Move.dashCooldown, 0, 1)
		set(dash, "Size", UDim2.fromScale(1 - wait, 1))
		set(pads.Dash, "TextTransparency", if wait > 0 then 0.6 else 0)

		-- Rage: the bar fills, then drains while it lasts
		local left, ready = State.rage(info), State.canRage(info)
		local raging = left > 0
		local power = if raging then left / Config.Rage.duration elseif info then State.number(info, "Energy") / Config.Rage.full else 0
		local rageKey = Input.key("Rage")
		set(energy, "Size", UDim2.fromScale(math.clamp(power, 0, 1), 1))
		set(energy, "BackgroundColor3", if raging or ready then Color3.fromHSV(now * 0.8 % 1, 0.8, 1) else PINK)
		set(energyText, "Text", if ready and not raging and rageKey then `按 {rageKey} 狂暴` else "")
		local rage = pads.Rage
		set(rage, "TextTransparency", if ready then 0 else 0.6)
		set(rage, "TextColor3", if ready then Color3.new() else GOLD)
		set(rage, "BackgroundColor3", if ready then GOLD else PANEL)
		set(rage, "BackgroundTransparency", if ready then 0.1 else 0.4)
		set(borderStroke, "Enabled", raging)
		if raging then
			borderGradient.Rotation = now * 160 % 360
			if not wasRaging then
				shoutOut("狂暴模式！！", GOLD)
			end
		elseif ready and not wasFull then
			Sounds.streak(4)
		end
		wasRaging, wasFull = raging, ready

		-- Weapon
		local trigger = Weapon.trigger
		set(ammo, "Text", if raging then "∞" elseif trigger.reloadDone[id] > 0 then "裝彈中" else `{trigger.ammo[id]}<font size="30"> / {weapon.mag}</font>`)
		for slotId, slot in slots do
			local held = slotId == id
			set(slot, "BackgroundColor3", if held then Config.Weapons[slotId].color else PANEL)
			local ink = if held then Color3.new() else WHITE
			set(slot, "TextColor3", ink)
			set(numbers[slotId], "TextColor3", ink)
			set(numbers[slotId], "Visible", Input.key("Slot1") ~= nil)
		end
		local lessons = {}
		for _, lesson in LESSONS do
			local key = Input.key(lesson[1])
			local known = learned[lesson[1]] or (lesson[1] == "Jump" and Movement.foundDouble) or (lesson[1] == "Next" and Input.key("Slot1"))
			if key and not known then
				table.insert(lessons, string.format(lesson[2], key))
			end
		end
		set(tips, "Text", table.concat(lessons, "      "))

		-- Match
		set(timer, "Text", if phase == "Playing" then string.format("%d:%02d", seconds // 60, math.floor(seconds % 60)) else "")
		set(timer, "TextColor3", if seconds < 30 then Color3.fromRGB(255, 80, 100) else WHITE)
		if phase ~= wasPhase then
			wasPhase = phase
			local over = phase == "Ended"
			result.Visible, shade.Visible = over, over
			vitals.Visible, guns.Visible, moments.Visible = not over, not over, not over
			if phase == "Playing" then
				shoutOut(`先拿 {Config.Match.killsToWin} 殺！`, CYAN)
			elseif phase == "Ended" then
				local champion = ReplicatedStorage:GetAttribute("Winner")
				local won = ReplicatedStorage:GetAttribute("WinnerId") == player:GetAttribute("FighterId")
				resultTitle.Text = if won then "你贏了！！" elseif champion == "" then "沒有人得分" else `{short(champion :: string)} 獲勝`
				resultTitle.TextColor3 = if won then GOLD else CYAN
				Sounds.play("Win")
				if won then
					Sounds.streak(8)
				end
			end
		end
		if phase == "Ended" then
			set(resultText, "Text", `{math.ceil(seconds)} 秒後開始下一場`)
		end
		-- Offered whenever there is nothing to shoot: after the match and while dead.
		local effects, music = Input.key("Effects"), Input.key("Music")
		set(settings, "Visible", not fighting)
		set(settings, "Text", if effects and music then `{effects} 特效：{FX.levelName()}      {music} 音樂：{if Sounds.musicOn() then "開" else "關"}` else "")

		if now > boardAt then
			boardAt = now + 0.25
			local folder = ReplicatedStorage:FindFirstChild("Fighters")
			local list: { Instance } = if folder then folder:GetChildren() else {}
			table.sort(list, State.ahead)
			for i, row in rows do
				local entry = list[i]
				set(row.row, "Visible", entry ~= nil)
				if entry then
					local mine = entry.Name == player:GetAttribute("FighterId")
					local bot = entry:GetAttribute("Bot") == true
					local color = if mine then GOLD elseif bot then MUTED else WHITE
					local kills = State.number(entry, "Kills")
					set(row.name, "Text", entry:GetAttribute("DisplayName"))
					set(row.name, "Font", if bot then Enum.Font.GothamMedium else Enum.Font.GothamBold)
					set(row.score, "Text", if i == 1 then `{kills}<font size="14"> / {Config.Match.killsToWin}</font>` else tostring(kills))
					set(row.fill, "Size", UDim2.new(math.min(kills / Config.Match.killsToWin, 1), 0, 1, -2))
					for item, key in { [row.name] = "TextColor3", [row.score] = "TextColor3", [row.fill] = "BackgroundColor3" } :: { [any]: string } do
						set(item, key, color)
					end
				end
			end
		end
	end)
end

return Hud
