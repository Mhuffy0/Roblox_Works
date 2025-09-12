local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Ragdoll = require(ServerStorage.Modules.Ragdoll.ModuleScript)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart") -- Ensure character fully loads

		if not character:FindFirstChild("RagdollTrigger") then
			Ragdoll:Setup(character)
		end
	end)
end)