local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local CoolDownHandler = {}
local activeCooldowns = {}

local function getSlotGuiElements(slotIndex, overrideDuration)
	local slotFrame = player.PlayerGui.EquipUI.SpellSlot["Slot" .. slotIndex]
	return slotFrame.Fill, slotFrame.Spell
end

local function getStats(spellName)
	local spellFolder = ReplicatedStorage.Modules.SpellSys.Spells:FindFirstChild(spellName)
	if spellFolder then
		local statsModule = spellFolder:FindFirstChild("Stats")
		if statsModule and statsModule:IsA("ModuleScript") then
			local success, stats = pcall(require, statsModule)
			if success and typeof(stats) == "table" then
				return stats
			end
		end
	end
	return nil
end


function CoolDownHandler.StartCooldown(slotIndex)
	local equipped = player.EquippedSpells
	local slot = equipped and equipped:FindFirstChild("Slot" .. slotIndex)
	if not slot or slot.Value == "" then return end

	local data = HttpService:JSONDecode(slot.Value)
	local spellName = data.ItemName
	if not spellName then return end

	local duration = overrideDuration
	if not duration then
		local stats = getStats(spellName)
		if not stats or not stats.Cooldown then return end
		duration = stats.Cooldown
	end

	local startTime = tick()
	local endTime = startTime + duration
	activeCooldowns[slotIndex] = endTime

	local fill, spellButton = getSlotGuiElements(slotIndex)
	if fill and spellButton then
		fill.Visible = true
		fill.Size = UDim2.new(1, 0, 1, 0)

		local connection
		connection = RunService.Heartbeat:Connect(function()
			local now = tick()
			if now >= endTime then
				fill.Size = UDim2.new(1, 0, 0, 0)
				fill.Visible = false
				spellButton.Text = spellName
				connection:Disconnect()
				return
			end
			local ratio = math.clamp(1 - ((now - startTime) / duration), 0, 1)
			fill.Size = UDim2.new(1, 0, ratio, 0)
			local remaining = math.ceil(endTime - now)
			spellButton.Text = tostring(remaining)
		end)
	end
end

function CoolDownHandler.IsOnCooldown(slotIndex)
	return activeCooldowns[slotIndex] and tick() < activeCooldowns[slotIndex]
end

return CoolDownHandler
