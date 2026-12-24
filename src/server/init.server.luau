--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Shared.Net).setup()

require(script.Systems.Combat).start()
require(script.Systems.Match).start()
