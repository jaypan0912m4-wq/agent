--!strict
local Controllers = script.Controllers
-- Started in this order: input first, the HUD last because it reads everything else.
for _, name in { "Input", "Sounds", "FX", "Movement", "Weapon", "Combat", "Rivals", "Hud" } do
	(require :: any)(Controllers:FindFirstChild(name)).start()
end
