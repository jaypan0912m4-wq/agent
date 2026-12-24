--!strict
-- All remotes, in one list. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RELIABLE = {
	-- client -> server
	"Shoot", "Charge", "Reload", "Equip", "Rage",
	-- server -> client
	"Hit", "Hurt", "Kill", "Push", "Projectile", "Land", "Boom", "Strike", "Freeze", "Ammo",
}
local UNRELIABLE = { "Shot" }

local Net = {}

function Net.setup()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in RELIABLE do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in UNRELIABLE do
		local remote = Instance.new("UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.get(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
end

return Net
