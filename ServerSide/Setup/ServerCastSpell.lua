local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local SpellFolder = Modules.SpellSys.Spells
local ServerCastSpell = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ServerCastSpell")

local playerCooldowns = {} -- [player][spellName] = tick()

Players.PlayerRemoving:Connect(function(player)
	playerCooldowns[player] = nil
end)

ServerCastSpell.OnServerEvent:Connect(function(player, spellName, targetPos, chargeTime)
	if typeof(spellName) ~= "string" or typeof(targetPos) ~= "Vector3" then return end

	local character = player.Character
	if not character then return end

	local spellFolder = SpellFolder:FindFirstChild(spellName)
	if not spellFolder or not spellFolder:IsA("Folder") then
		warn("Invalid or missing spell folder:", spellName)
		return
	end

	local spellModule = spellFolder:FindFirstChild("Logic")
	if not spellModule or not spellModule:IsA("ModuleScript") then
		warn("Missing Logic module in spell:", spellName)
		return
	end

	local success, spellLogic = pcall(require, spellModule)
	if not success or typeof(spellLogic) ~= "table" or typeof(spellLogic.Cast) ~= "function" then
		warn("Failed to load spell logic for", spellName)
		return
	end

	local statsModule = spellFolder:FindFirstChild("Stats")
	local cooldown
	if statsModule and statsModule:IsA("ModuleScript") then
		local ok, data = pcall(require, statsModule)
		if not ok then
			warn("Failed to require Stats module for", spellName, data)
		elseif typeof(data) ~= "table" then
			warn("Stats module did not return a table for", spellName)
		elseif data.Cooldown == nil then
			warn("Stats module missing Cooldown for", spellName)
		else
			cooldown = tonumber(data.Cooldown)
		end
	else
		warn("Stats module missing or not ModuleScript for", spellName)
	end


	if not cooldown then
		warn("Missing or invalid cooldown in Stats for", spellName)
		return
	end

	playerCooldowns[player] = playerCooldowns[player] or {}

	local lastUsed = playerCooldowns[player][spellName]
	if lastUsed and tick() < lastUsed + cooldown then
		warn(spellName, "is still on cooldown for", player.Name)
		return
	end

	playerCooldowns[player][spellName] = tick()

	local context = {
		Caster = character,
		TargetPos = targetPos,
		ChargeTime = chargeTime or 0
	}

	spellLogic.Cast(context)
end)
