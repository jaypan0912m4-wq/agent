--!strict
-- One action per thing the player can do, bound to keyboard, gamepad and (through the HUD) touch buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Key = Enum.KeyCode

-- Keyboard first, gamepad second.
local BINDINGS: { [string]: { Enum.KeyCode } } = {
	Fire = { Key.MouseLeftButton, Key.ButtonR2 },
	Reload = { Key.R, Key.ButtonX },
	Dash = { Key.LeftShift, Key.ButtonB },
	Rage = { Key.Q, Key.ButtonY },
	Next = { Key.E, Key.ButtonR1 },
	Slot1 = { Key.One },
	Slot2 = { Key.Two },
	Slot3 = { Key.Three },
	Slot4 = { Key.Four },
	Slot5 = { Key.Five },
	Slot6 = { Key.Six },
	Slot7 = { Key.Seven },
	Slot8 = { Key.Eight },
	Effects = { Key.P },
	Music = { Key.M },
}

local JUMP = { Key.Space, Key.ButtonA } -- Roblox does the jumping; only the name is needed here

local Input = {}
local actions: { [string]: InputAction } = {}

function Input.on(name: string, pressed: () -> ())
	actions[name].Pressed:Connect(pressed)
end

function Input.held(name: string): boolean
	return actions[name]:GetState() == true
end

-- An action that is not allowed is also let go of.
function Input.allow(name: string, allowed: boolean)
	if actions[name].Enabled ~= allowed then
		actions[name].Enabled = allowed
	end
end

-- What to call an action's key on the device in use. Nothing on a touch screen: the button itself says it.
function Input.key(name: string): string?
	local device = UserInputService.PreferredInput
	local keys = if name == "Jump" then JUMP else BINDINGS[name]
	local key = keys[if device == Enum.PreferredInput.Gamepad then 2 else 1]
	if device == Enum.PreferredInput.Touch or not key then
		return nil
	end
	return (string.gsub(string.gsub(key.Name, "^Button", ""), "^Left", ""))
end

function Input.addButton(name: string, button: GuiButton)
	local binding = Instance.new("InputBinding")
	binding.UIButton = button
	binding.Parent = actions[name]
end

function Input.start()
	local context = Instance.new("InputContext")
	context.Name = "FpsInput"
	for name, keys in BINDINGS do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		actions[name] = action
	end
	context.Parent = ReplicatedStorage
end

return Input
