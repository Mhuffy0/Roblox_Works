local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local RemoteCombatFolder = ReplicatedStorage.Remotes:WaitForChild("CombatType")
local HandlerFolder = ServerScriptService:WaitForChild("CombatHandlers")

local combatUpdate = RemoteCombatFolder:WaitForChild("CombatTypeUpdate")

local activeCombatConnections = {}

local function connectCombatFolder(player, combatType)
	-- 🧹 Clean previous
	if activeCombatConnections[player] then
		for _, conn in pairs(activeCombatConnections[player]) do
			if typeof(conn) == "RBXScriptConnection" then
				conn:Disconnect()
			end
		end
		activeCombatConnections[player] = nil

		-- Remove previous models (sword, etc.)
		local char = player.Character
		if char then
			for _, child in ipairs(char:GetChildren()) do
				if child:IsA("Model") and child:FindFirstChild("Handle") and not child:IsA("Tool") then
					child:Destroy()
				end
			end
		end
	end

	local folder = RemoteCombatFolder:FindFirstChild(combatType)
	local logicModule = HandlerFolder:FindFirstChild(combatType)

	if not folder then
		warn("❌ No Remote folder found for CombatType:", combatType)
		return
	end

	if not logicModule then
		warn("⚠️ Missing logic module for CombatType:", combatType)
		return
	end

	local success, logic = pcall(require, logicModule)
	if logic.Equip then
		logic.Equip(player)
		
		--  Apply animation overrides if defined
		if logic.AnimationOverrides then
			local char = player.Character
			if char and char:FindFirstChild("Animate") then
				local animate = char.Animate
				for state, animId in pairs(logic.AnimationOverrides) do
					local animTrack = animate:FindFirstChild(state)
					if animTrack and animTrack:IsA("StringValue") then
						animTrack.Value = animId
					end
				end
			end
		end

	end

	if not success then
		warn("❌ Failed to require logic module:", combatType, "-", logic)
		return
	end

	activeCombatConnections[player] = {}

	for _, remote in ipairs(folder:GetChildren()) do
		if remote:IsA("RemoteFunction") and remote.Name:match("^Hit(%d+)$") then
			local index = tonumber(remote.Name:match("^Hit(%d+)$"))
			if index then
				remote.OnServerInvoke = function(p)
					if p == player then
						return logic.HandleAttack(player, index)
					end
					return false
				end
			end
		end
	end

	print("✅ Connected CombatType:", combatType, "for", player.Name)
end

combatUpdate.OnServerEvent:Connect(function(player, itemName, itemType, rarity)
	local combatValue = player:FindFirstChild("CombatState") and player.CombatState:FindFirstChild("CombatType")
	print("📥 Server received CombatTypeUpdate:", itemName, itemType, rarity)

	if not combatValue then
		warn("❌ CombatType not found on", player.Name)
		return
	end

	if not itemName or itemName == "" or itemType ~= "CombatType" then
		combatValue.Value = "Fist"
		combatValue:SetAttribute("ItemType", "CombatType")
		combatValue:SetAttribute("Rarity", "Common")
		connectCombatFolder(player, "Fist")
		return
	end

	if RemoteCombatFolder:FindFirstChild(itemName) then
		combatValue.Value = itemName
		combatValue:SetAttribute("ItemType", "CombatType")
		combatValue:SetAttribute("Rarity", rarity or "Common")
		connectCombatFolder(player, itemName)
	else
		warn("⚠️ Invalid CombatType:", itemName, "for", player.Name)
		combatValue.Value = "Fist"
		combatValue:SetAttribute("ItemType", "CombatType")
		combatValue:SetAttribute("Rarity", "Common")
		connectCombatFolder(player, "Fist")
	end
end)

local typeChecker = RemoteCombatFolder:FindFirstChild("TypeChecker")
if typeChecker and typeChecker:IsA("RemoteFunction") then
	typeChecker.OnServerInvoke = function(player)
		local combatState = player:FindFirstChild("CombatState")
		local combatType = combatState and combatState:FindFirstChild("CombatType")
		local value = combatType and combatType.Value
		local itemType = combatType and combatType:GetAttribute("ItemType")

		if not value or value == "" or itemType ~= "CombatType" then
			warn("❌ Invalid or missing CombatType for", player.Name, "- Fallback to 'Fist'")
			return "Fist"
		end

		if not RemoteCombatFolder:FindFirstChild(value) then
			warn("⚠️", player.Name, "has illegal CombatType:", value)
			return "Fist"
		end

		return value
	end
else
	warn("⚠️ TypeChecker RemoteFunction not found.")
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		task.defer(function()
			local combatState = player:WaitForChild("CombatState")
			local combatTypeVal = combatState:WaitForChild("CombatType")

			local timeout = 5
			local start = tick()
			repeat
				task.wait(0.2)
			until
			(combatTypeVal.Value ~= "" and combatTypeVal:GetAttribute("ItemType") == "CombatType")
				or (tick() - start > timeout)


			local value = combatTypeVal.Value
			local itemType = combatTypeVal:GetAttribute("ItemType")

			if not value or value == "" or itemType ~= "CombatType" then
				warn("⚠️ No valid CombatType found for", player.Name, "- defaulting to Fist")
				connectCombatFolder(player, "Fist")
			elseif RemoteCombatFolder:FindFirstChild(value) then
				print("✅ Connected CombatType:", value, "for", player.Name)
				connectCombatFolder(player, value)
			else
				warn("❌ No folder for equipped CombatType:", value, "→ defaulting to Fist")
				connectCombatFolder(player, "Fist")
			end
			task.wait(0.1)
		end)
	end)
end)
