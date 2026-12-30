--!strict
-- One action per thing the player can do, bound to keyboard, gamepad and (through the HUD) touch buttons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Key = Enum.KeyCode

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

local Input = {}
local actions: { [string]: InputAction } = {}

function Input.on(name: string, pressed: () -> (), released: (() -> ())?)
	actions[name].Pressed:Connect(pressed)
	if released then
		actions[name].Released:Connect(released)
	end
end

function Input.held(name: string): boolean
	return actions[name]:GetState() == true
end

function Input.addButton(name: string, button: GuiButton)
	local binding = Instance.new("InputBinding")
	binding.UIButton = button
	binding.Parent = actions[name]
end

-- The gamepad button for an action, by the name printed on it: Y on an Xbox pad, Triangle on a PlayStation one.
function Input.gamepadButton(name: string): string
	return (string.gsub(UserInputService:GetStringForKeyCode(BINDINGS[name][2]), "^Button", ""))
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
