-- InventoryService.lua
local InventoryService = {}
InventoryService.PlayerInventories = {}

local HttpService = game:GetService("HttpService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game.ReplicatedStorage

function InventoryService:LoadInventory(player, rawData)
	local invFolder = player:FindFirstChild("InventoryData") or Instance.new("Folder", player)
	invFolder.Name = "InventoryData"

	local equippedFolder = player:FindFirstChild("EquippedSpells") or Instance.new("Folder", player)
	equippedFolder.Name = "EquippedSpells"

	for _, child in ipairs(invFolder:GetChildren()) do child:Destroy() end
	for _, child in ipairs(equippedFolder:GetChildren()) do child:Destroy() end

	local inventoryList = {}
	local equippedList = {}

	if rawData then
		local success, decoded = pcall(function()
			return HttpService:JSONDecode(rawData)
		end)
		if success and decoded then
			inventoryList = decoded.Inventory or {}
			equippedList = decoded.Spells or {}
		end
	end

	for _, item in ipairs(inventoryList) do
		local newItem = Instance.new("StringValue")
		newItem.Name = item.UID
		newItem:SetAttribute("ItemName", item.ItemName or "Unknown")
		newItem:SetAttribute("ItemType", item.ItemType or "Unknown")
		newItem:SetAttribute("Rarity", item.Rarity or "Common")
		newItem.Parent = invFolder
	end

	for slotName, spellData in pairs(equippedList) do
		local slot = Instance.new("StringValue")
		slot.Name = slotName
		slot.Value = HttpService:JSONEncode(spellData)
		slot.Parent = equippedFolder
	end
	
	if equippedList["Combat"] then
		local combatState = player:FindFirstChild("CombatState")
		if combatState then
			local combatSlot = combatState:FindFirstChild("CombatType")
			if combatSlot then
				local combatItem = equippedList["Combat"]
				combatSlot.Value = combatItem.ItemName or "Fist"
				combatSlot:SetAttribute("UID", combatItem.UID or "")
				combatSlot:SetAttribute("Rarity", combatItem.Rarity or "Common")
			end
		end
	end
end

function InventoryService:SaveInventory(player)
	local invFolder = player:FindFirstChild("InventoryData")
	local equippedFolder = player:FindFirstChild("EquippedSpells")
	if not invFolder or not equippedFolder then return end

	local inventoryList = {}
	for _, item in ipairs(invFolder:GetChildren()) do
		table.insert(inventoryList, {
			UID = item.Name,
			ItemName = item:GetAttribute("ItemName"),
			ItemType = item:GetAttribute("ItemType"),
			Rarity = item:GetAttribute("Rarity"),
		})
	end

	local equippedList = {}
	for _, slot in ipairs(equippedFolder:GetChildren()) do
		if slot:IsA("StringValue") and slot.Value ~= "" then
			local success, data = pcall(function()
				return HttpService:JSONDecode(slot.Value)
			end)
			if success and data then
				equippedList[slot.Name] = data
			end
		end
	end
	
	-- Save CombatSlot manually from CombatState
	local combatState = player:FindFirstChild("CombatState")
	if combatState then
		local combatSlot = combatState:FindFirstChild("CombatType")
		if combatSlot and combatSlot.Value ~= "Fist" then
			equippedList["Combat"] = {
				UID = combatSlot:GetAttribute("UID") or HttpService:GenerateGUID(false),
				ItemName = combatSlot.Value,
				ItemType = "CombatType",
				Rarity = combatSlot:GetAttribute("Rarity") or "Common"
			}
		end
	end


	return HttpService:JSONEncode({
		Inventory = inventoryList,
		Spells = equippedList
	})
end

function InventoryService:AddItem(player, itemData)
	local invFolder = player:FindFirstChild("InventoryData")
	if not invFolder then return end

	if invFolder:FindFirstChild(itemData.UID) then
		return false -- prevent duplicate UID
	end

	local newItem = Instance.new("StringValue")
	newItem.Name = itemData.UID
	newItem:SetAttribute("ItemName", itemData.ItemName or "Unknown")
	newItem:SetAttribute("ItemType", itemData.ItemType or "Unknown")
	newItem:SetAttribute("Rarity", itemData.Rarity or "Common")
	newItem.Parent = invFolder

	return true
end

function InventoryService:EquipSpell(player, itemData)
	local invFolder = player:FindFirstChild("InventoryData")
	local equippedFolder = player:FindFirstChild("EquippedSpells")
	if not invFolder or not equippedFolder then return false end

	local invItem = invFolder:FindFirstChild(itemData.UID)
	if not invItem then
		warn("❌ Inventory item not found for UID:", itemData.UID)
		return false
	end

	-- Find the first empty slot (Slot1 ~ Slot5)
	for i = 1, 5 do
		local slotName = "Slot"..i
		local slot = equippedFolder:FindFirstChild(slotName)

		if not slot then
			slot = Instance.new("StringValue")
			slot.Name = slotName
			slot.Parent = equippedFolder
		end

		if slot.Value == "" then
			slot.Value = game:GetService("HttpService"):JSONEncode(itemData)
			invItem:Destroy()

			return true
		end
	end

	warn("❌ No empty equip slots available for player:", player.Name)
	return false
end


function InventoryService:UnEquipSpell(player, slotKey)
	local invFolder = player:FindFirstChild("InventoryData")
	if not invFolder then return end

	-- Handle normal slots
	if slotKey ~= "Combat" then
		local equippedFolder = player:FindFirstChild("EquippedSpells")
		if not equippedFolder then return end

		local slotName = "Slot" .. slotKey
		local slot = equippedFolder:FindFirstChild(slotName)
		if slot and slot.Value ~= "" then
			local success, data = pcall(function()
				return HttpService:JSONDecode(slot.Value)
			end)
			if success and data then
				self:AddItem(player, data)
				slot.Value = ""
			end
		end

	else -- Handle CombatSlot
		local combatState = player:FindFirstChild("CombatState")
		if not combatState then return end

		local combatSlot = combatState:FindFirstChild("CombatType")
		if combatSlot and combatSlot.Value ~= "Fist" then
			local itemData = {
				UID = combatSlot:GetAttribute("UID") or HttpService:GenerateGUID(false),
				ItemName = combatSlot.Value,
				ItemType = "CombatType",
				Rarity = combatSlot:GetAttribute("Rarity") or "Common"
			}
			self:AddItem(player, itemData)

			combatSlot.Value = "Fist"
			combatSlot:SetAttribute("UID", "")
			combatSlot:SetAttribute("Rarity", "Common")
		end

	end
end


return InventoryService
