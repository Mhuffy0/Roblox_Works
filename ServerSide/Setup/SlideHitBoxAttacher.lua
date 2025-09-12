local RS = game:GetService("ReplicatedStorage")

local accessories = {}

RS.Remotes.SlideHitbox.AttachSlideHitbox.OnServerEvent:Connect(function(player)
	local char = player.Character
	local slideHitboxModel = player.Backpack.SlideHitboxes
	
	accessories[player.Character] = {}

	for k, accessory in pairs(slideHitboxModel:GetChildren()) do
		char.Humanoid:AddAccessory(accessory)
		table.insert(accessories[player.Character], accessory)
	end
end)

RS.Remotes.SlideHitbox.RemoveSlideHitbox.OnServerEvent:Connect(function(player)
	local char = player.Character
	local slideHitboxModel = player.Backpack.SlideHitboxes
	
	for k, accessory in ipairs(accessories[player.Character]) do
		accessory.Parent = slideHitboxModel
	end
	
	accessories[player.Character] = {}
end)
