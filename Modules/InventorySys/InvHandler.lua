-- InvHandler (ModuleScript)

local module = {}
local playerInventories = {}

function module:InitializePlayer(player)
	playerInventories[player] = {}
end

function module:AddItem(player, itemData)
	if not playerInventories[player] then module:InitializePlayer(player) end

	-- Duplicate Check by UID
	for _, item in ipairs(playerInventories[player]) do
		if item.UID == itemData.UID then
			return
		end
	end

	table.insert(playerInventories[player], itemData)
end

function module:RemoveItem(player, uid)
	if playerInventories[player] then
		for index, item in ipairs(playerInventories[player]) do
			if item.UID == uid then
				table.remove(playerInventories[player], index)
				break
			end
		end
	end
end

function module:GetAllItems(player)
	return playerInventories[player] or {}
end

function module:LoadItems(player, data)
	playerInventories[player] = data or {}
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Templates = ReplicatedStorage:WaitForChild("Templates")
local Workspace = game:GetService("Workspace")

local RarityColors = {
	Common = Color3.fromRGB(200, 200, 200),
	Rare = Color3.fromRGB(85, 170, 255),
	Epic = Color3.fromRGB(170, 85, 255),
	Legendary = Color3.fromRGB(255, 200, 0),
	Cursed = Color3.fromRGB(100, 0, 0),
}

local function getTemplate(itemType)
	return Templates:FindFirstChild(itemType)
end

function module:DropItem(player, uid)
	local inv = playerInventories[player]
	if not inv then return end

	for index, item in ipairs(inv) do
		if item.UID == uid then
			local template = getTemplate(item.ItemType)
			if not template then warn("❌ Template missing for:", item.ItemType) return end

			local drop = template:Clone()
			drop.Name = item.ItemName
			drop:SetAttribute("ItemName", item.ItemName)
			drop:SetAttribute("ItemType", item.ItemType)
			drop:SetAttribute("UID", item.UID)

			if drop:IsA("BasePart") or drop:IsA("MeshPart") then
				drop.Color = RarityColors[item.Rarity or "Common"] or Color3.fromRGB(255, 255, 255)
				drop.Anchored = false
				drop.CanCollide = true
			end

			-- Spawn in front of player
			local char = player.Character
			if char and char:FindFirstChild("HumanoidRootPart") then
				local root = char.HumanoidRootPart
				drop.CFrame = root.CFrame * CFrame.new(0, 2, -5)
				drop.Parent = Workspace
			end

			table.remove(inv, index)
			break
		end
	end
end

return module
