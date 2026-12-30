--!strict
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local States = require(ReplicatedStorage.Shared.States)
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
local MULTI: { [number]: string } = { [2] = "雙殺！", [3] = "三殺！！", [4] = "四殺！！！", [5] = "五殺！！！！" }
local STREAK: { [number]: string } = { [5] = "殺紅眼了", [8] = "無人能擋", [12] = "神擋殺神", [16] = "你就是傳說" }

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
	local border = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local borderStroke = make("UIStroke", border, { Thickness = 14, Color = WHITE, Enabled = false, BorderStrokePosition = Enum.BorderStrokePosition.Inner })
	local rainbow = {}
	for i = 0, 6 do
		rainbow[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.9, 1))
	end
	local borderGradient = make("UIGradient", borderStroke, { Color = ColorSequence.new(rainbow) })

	-- Everything else scales with the screen, but never so small that the text stops being readable.
	local root = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local scale = make("UIScale", root, {})
	local function fit()
		local s = math.clamp(math.min(gui.AbsoluteSize.Y / 720, gui.AbsoluteSize.X / 1280), 0.7, 2)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	-- Crosshair
	local centre = make("Frame", root, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(), BackgroundTransparency = 1 })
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

	-- Health and rage, bottom left
	local health = bar(root, UDim2.new(0, 30, 1, -62), UDim2.fromOffset(330, 26), Color3.fromRGB(90, 255, 120))
	local healthText = label(root, 40, { Position = UDim2.new(0, 30, 1, -140), Size = UDim2.fromOffset(200, 44), TextXAlignment = Enum.TextXAlignment.Left })
	local energy = bar(root, UDim2.new(0, 30, 1, -34), UDim2.fromOffset(330, 16), PINK)
	local energyText = label(root, 22, { Position = UDim2.new(0, 374, 1, -58), Size = UDim2.fromOffset(300, 28), TextXAlignment = Enum.TextXAlignment.Left })
	local dash = bar(root, UDim2.new(0, 30, 1, -20), UDim2.fromOffset(330, 6), CYAN)

	-- Ammo and weapons, bottom right
	local ammo = label(root, 64, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -140), Size = UDim2.fromOffset(400, 66), TextXAlignment = Enum.TextXAlignment.Right })
	local weaponName = label(root, 28, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -208), Size = UDim2.fromOffset(400, 32), TextXAlignment = Enum.TextXAlignment.Right })
	local slots = {} -- two rows of four
	for i, id in Config.Order do
		local weapon = Config.Weapons[id]
		local slot = make("TextButton", root, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -30 - (3 - (i - 1) % 4) * 122, 1, if i <= 4 then -80 else -24),
			Size = UDim2.fromOffset(114, 50),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.1,
			Font = Enum.Font.GothamBold,
			Text = i .. "  " .. weapon.name,
			TextColor3 = WHITE,
			TextSize = 17,
			TextWrapped = true,
			AutoButtonColor = false,
		})
		slots[id] = make("UIStroke", slot, { Color = weapon.color, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		Input.addButton("Slot" .. i, slot)
	end

	-- Timer and standings, top
	local timer = label(root, 44, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(300, 48) })
	local goal = label(root, 18, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 66), Size = UDim2.fromOffset(500, 24), Font = Enum.Font.GothamBold, Text = `先拿到 {Config.Match.killsToWin} 殺獲勝` })
	local board = make("Frame", root, { Position = UDim2.fromOffset(30, 70), Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PANEL, BackgroundTransparency = 0.2 })
	make("UIListLayout", board, {})
	make("UIPadding", board, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) })
	local rows = {}
	for i = 1, 8 do
		local row = label(board, 20, { Size = UDim2.new(1, 0, 0, 27), LayoutOrder = i, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Visible = false })
		rows[i] = { name = row, score = label(row, 20, { Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Right }) }
	end
	-- Above the health number: the gap between the health bar and the weapon slots is narrower than this line.
	local tips = label(root, 16, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 30, 1, -146), Size = UDim2.fromOffset(600, 22), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 0.25 })

	-- Kill feed, top right
	local feed = make("Frame", root, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 70), Size = UDim2.fromOffset(460, 300), BackgroundTransparency = 1 })
	make("UIListLayout", feed, { HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4) })

	-- Big messages
	local shout = label(root, 84, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.fromOffset(1200, 110), TextTransparency = 1, TextStrokeTransparency = 1 })
	local shoutScale = make("UIScale", shout, {})
	local kill = label(root, 26, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromOffset(800, 36), TextTransparency = 1, TextStrokeTransparency = 1 })
	local death = label(root, 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1000, 110), TextColor3 = Color3.fromRGB(255, 70, 100), Visible = false })
	local result = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = PANEL, BackgroundTransparency = 0.35, Visible = false })
	local resultTitle = label(result, 96, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(1300, 120) })
	local resultText = label(result, 34, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromOffset(1200, 90) })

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

	local diedOf, backAt = "", 0
	Combat.onKill = function(info)
		local mine = player:GetAttribute("FighterId")
		local weapon = Config.Weapons[info.weapon]
		local line = label(feed, 18, {
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.35,
			Font = Enum.Font.GothamBold,
			TextColor3 = if info.killer == mine then GOLD elseif info.victim == mine then Color3.fromRGB(255, 90, 110) else WHITE,
			Text = if info.killerName and weapon then `{info.killerName} [{weapon.name}] {info.victimName}` else `{info.victimName} 自爆了`,
		})
		make("UIPadding", line, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
		task.delay(5, function()
			line:Destroy()
		end)
		if info.victim == mine then
			diedOf = if info.killerName and weapon then `被 {info.killerName} 的{weapon.name}轟飛` else "你自爆了"
			backAt = os.clock() + Config.Match.respawn
			death.Visible = true
		elseif info.killer == mine then
			pop(kill, `擊殺 {info.victimName}`, GOLD, 0.9)
			if info.multi >= 2 then
				shoutOut(MULTI[info.multi] or `{info.multi} 連殺！！！！！`, Color3.fromHSV(info.multi * 0.13 % 1, 0.75, 1))
			elseif STREAK[info.streak] then
				shoutOut(STREAK[info.streak], PINK)
			end
		end
	end

	Combat.onFrozen = function(seconds)
		pop(kill, "被凍住了！", Color3.fromRGB(120, 225, 255), seconds)
	end

	-- Touch buttons
	local touch = make("Frame", root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local touchButtons: { { any } } = {
		{ "Fire", "開火", UDim2.new(1, -330, 1, -270), 120, PINK },
		{ "Dash", "衝刺", UDim2.new(1, -190, 1, -330), 84, CYAN },
		{ "Rage", "狂暴", UDim2.new(1, -300, 1, -400), 84, GOLD },
		{ "Reload", "裝彈", UDim2.new(1, -420, 1, -350), 74, WHITE },
	}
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
	end
	local function device()
		local onTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		touch.Visible = onTouch and not GuiService.MenuIsOpen
		tips.Visible = not onTouch
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(device)
	device()

	local wasRage, wasPhase, boardAt = "Building", "", 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local humanoid = Movement.body()
		local info = Weapon.info()
		local id = Weapon.current
		local weapon = Config.Weapons[id]

		-- Crosshair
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
		health.Size = UDim2.fromScale(hp, 1)
		health.BackgroundColor3 = Color3.fromHSV(hp * 0.36, 0.75, 1)
		healthText.Text = tostring(math.ceil(hp * 100))
		local red = math.max(math.clamp(0.7 - (now - Combat.lastHurt) * 1.5, 0, 0.7), if hp > 0 and hp < 0.3 then 0.45 else 0)
		for _, edge in edges do
			edge.BackgroundTransparency = 1 - red
		end
		dash.Size = UDim2.fromScale(1 - math.clamp((Movement.dashReadyAt - now) / Config.Move.dashCooldown, 0, 1), 1)
		if humanoid then
			death.Visible = false
		elseif death.Visible then
			local wait = math.ceil(backAt - now)
			death.Text = diedOf .. "\n" .. if wait > 0 then `{wait} 秒後復活` else "復活中…"
		end

		local rage, power = States.rage(info, workspace:GetServerTimeNow())
		local raging = rage == "Raging"
		if raging then
			energyText.Text = string.format("狂暴 %.1f", power * Config.Rage.duration)
			borderGradient.Rotation = now * 160 % 360
		else
			energyText.Text = if rage == "Full" then "按 Q 狂暴！" else ""
		end
		energy.Size = UDim2.fromScale(math.clamp(power, 0, 1), 1)
		energy.BackgroundColor3 = if rage ~= "Building" then Color3.fromHSV(now * 0.8 % 1, 0.8, 1) else PINK
		energyText.TextColor3 = GOLD
		borderStroke.Enabled = raging
		if rage ~= wasRage then
			wasRage = rage
			if raging then
				shoutOut("狂暴模式！！", GOLD)
			elseif rage == "Full" then
				Sounds.streak(4)
			end
		end

		-- Weapon
		weaponName.Text, weaponName.TextColor3 = weapon.name, weapon.color
		local gun = Weapon.guns[id]
		ammo.Text = if raging then "∞" elseif States.gun(gun, now, raging) == "Reloading" then "裝彈中" else `{gun.ammo} / {weapon.mag}`
		for slotId, stroke in slots do
			stroke.Thickness = if slotId == id then 5 else 1.5
		end

		-- Match
		local phase = States.phase()
		local left = math.max(0, ((ReplicatedStorage:GetAttribute("EndsAt") or 0) :: number) - workspace:GetServerTimeNow())
		timer.Text = if phase == "Playing" then string.format("%d:%02d", left // 60, math.floor(left % 60)) else ""
		timer.TextColor3 = if left < 30 then Color3.fromRGB(255, 80, 100) else WHITE
		goal.Visible = phase == "Playing"
		result.Visible = phase == "Ended"
		if phase ~= wasPhase then
			wasPhase = phase
			if phase == "Playing" then
				shoutOut("開打！", CYAN)
			elseif phase == "Ended" then
				local won = ReplicatedStorage:GetAttribute("WinnerId") == player:GetAttribute("FighterId")
				resultTitle.Text = if won then "你贏了！！" else "比賽結束"
				resultTitle.TextColor3 = if won then GOLD else CYAN
				Sounds.play("Win")
				if won then
					Sounds.streak(8)
				end
			end
		end
		if phase == "Ended" then
			resultText.Text = `冠軍：{ReplicatedStorage:GetAttribute("Winner") or ""}\n{math.ceil(left)} 秒後開始下一場`
		end
		tips.Text = `1-8 換武器   R 裝彈   Shift 衝刺   空中再按 Space 二段跳   P 特效：{FX.levelName()}   M 音樂：{if Sounds.musicOn() then "開" else "關"}`

		if now > boardAt then
			boardAt = now + 0.25
			local folder = ReplicatedStorage:FindFirstChild("Fighters")
			local list: { Instance } = if folder then folder:GetChildren() else {}
			table.sort(list, function(a: Instance, b: Instance)
				local ka, kb = a:GetAttribute("Kills") :: number, b:GetAttribute("Kills") :: number
				return if ka == kb then a.Name < b.Name else ka > kb
			end)
			for i, row in rows do
				local entry = list[i]
				row.name.Visible = entry ~= nil
				if entry then
					local color = if entry.Name == player:GetAttribute("FighterId") then GOLD else WHITE
					row.name.Text = `{i}. {entry:GetAttribute("DisplayName")}{if entry:GetAttribute("Bot") then "（機器人）" else ""}`
					row.score.Text = `{entry:GetAttribute("Kills")}`
					row.name.TextColor3, row.score.TextColor3 = color, color
				end
			end
		end
	end)
end

return Hud
