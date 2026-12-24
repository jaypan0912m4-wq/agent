--!strict
-- How the other fighters look on this screen: a coloured outline, and the gun in their hand.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Color = require(ReplicatedStorage.Shared.Theme).Color
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)

local player = Players.LocalPlayer
local Rivals = {}

-- The server only says which weapon it is; the model is built here so it never travels.
local function hold(character: Model, weapon: string, alive: boolean)
	local held = character:FindFirstChild("HeldGun")
	if held and (not alive or held:GetAttribute("Weapon") ~= weapon) then
		held:Destroy()
		held = nil
	end
	local hand = character:FindFirstChild("RightHand")
	if held or not alive or not hand or not hand:IsA("BasePart") then
		return
	end
	local gun = WeaponModels.build(weapon)
	gun.model.Name = "HeldGun"
	gun.model:SetAttribute("Weapon", weapon)
	local grip = hand.CFrame * CFrame.new(0, -0.2, -0.3) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, piece in gun.pieces do
		piece.part.CFrame = grip * piece.offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = piece.part
		weld.Parent = piece.part
	end
	gun.model.Parent = character
end

-- Stands out against the arena; raging fighters cycle through colours.
local function outline(character: Model, raging: boolean, alive: boolean)
	local mark = character:FindFirstChild("Outline") :: Highlight?
	if not mark then
		local new = Instance.new("Highlight")
		new.Name = "Outline"
		new.DepthMode = Enum.HighlightDepthMode.Occluded
		new.Parent = character
		mark = new
	end
	local shown = mark :: Highlight
	local color = if raging then Color3.fromHSV(os.clock() % 1, 1, 1) else Color.dangerOutline
	shown.Enabled = alive
	shown.OutlineColor, shown.FillColor = color, color
	shown.FillTransparency = if raging then 0.35 else 0.75
end

function Rivals.start()
	local fighters = ReplicatedStorage:WaitForChild("Fighters")
	task.spawn(function()
		while true do
			for _, character in workspace:GetChildren() do
				local id = character:GetAttribute("FighterId")
				local info = id and fighters:FindFirstChild(id :: string)
				if info and character:IsA("Model") and character ~= player.Character then
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local alive = humanoid ~= nil and humanoid.Health > 0
					local raging = workspace:GetServerTimeNow() < ((info:GetAttribute("RageUntil") or 0) :: number)
					outline(character, raging, alive)
					hold(character, (info:GetAttribute("Weapon") or "Thunder") :: string, alive)
				end
			end
			task.wait(0.1)
		end
	end)
end

return Rivals
