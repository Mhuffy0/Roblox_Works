local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CoolDownHandler = require(ReplicatedStorage.Modules.InvSys.CoolDownHandler)

local player = Players.LocalPlayer
local ServerCastSpell = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ServerCastSpell")

local SpellCastHandler = {}
local activeChargeSlot = nil
local chargeStartTime = 0

local function getSpellNameFromSlot(slotIndex)
	local equipped = player:FindFirstChild("EquippedSpells")
	if not equipped then return nil end

	local slot = equipped:FindFirstChild("Slot" .. slotIndex)
	if not slot or slot.Value == "" then return nil end

	local success, data = pcall(function()
		return HttpService:JSONDecode(slot.Value)
	end)
	if success and typeof(data) == "table" then
		return data.ItemName, data.Cooldown
	end
	return nil
end

local function startCooldownVisual(slotIndex, overrideDuration)
	local equipped = player:FindFirstChild("EquippedSpells")
	if not equipped then return end

	local slot = equipped:FindFirstChild("Slot" .. slotIndex)
	if not slot or slot.Value == "" then return end

	local data
	local success, decoded = pcall(function()
		return HttpService:JSONDecode(slot.Value)
	end)
	if success and typeof(decoded) == "table" then
		data = decoded
	end
	if not data or not data.ItemName then return end

	local spellName = data.ItemName
	local duration = overrideDuration

	if not duration then
		local spellFolder = ReplicatedStorage.Modules.SpellSys.Spells:FindFirstChild(spellName)
		if spellFolder then
			local statsModule = spellFolder:FindFirstChild("Stats")
			if statsModule and statsModule:IsA("ModuleScript") then
				local ok, stats = pcall(require, statsModule)
				if ok and typeof(stats) == "table" then
					duration = tonumber(stats.Cooldown)
				end
			end
		end
	end

	if not duration or duration <= 0 then
		warn("Invalid cooldown duration for slot", slotIndex, "spell", spellName)
		return
	end

	local gui = player:FindFirstChild("PlayerGui")
	local slotUI = gui:FindFirstChild("EquipUI") and gui.EquipUI.SpellSlot:FindFirstChild("Slot" .. slotIndex)
	local fillFrame = slotUI and slotUI:FindFirstChild("Fill")
	if fillFrame then
		fillFrame.Size = UDim2.new(1, 0, 1, 0)
		fillFrame.BackgroundTransparency = 0.3
		local tween = TweenService:Create(fillFrame, TweenInfo.new(duration), {
			Size = UDim2.new(1, 0, 0, 0)
		})
		tween:Play()
	end
end


function SpellCastHandler.Cast(slotIndex)
	if activeChargeSlot then return end

	local spellName, cooldown = getSpellNameFromSlot(slotIndex)
	if not spellName then return end
	if CoolDownHandler.IsOnCooldown(slotIndex) then return end

	CoolDownHandler.StartCooldown(slotIndex, cooldown)
	startCooldownVisual(slotIndex, cooldown)

	local mouse = player:GetMouse()
	local targetPos = mouse and mouse.Hit.Position or nil

	ServerCastSpell:FireServer(spellName, targetPos, 0)
end

function SpellCastHandler.StartCast(slotIndex)
	if activeChargeSlot then return end
	local spellName = getSpellNameFromSlot(slotIndex)
	if not spellName then return end
	if CoolDownHandler.IsOnCooldown(slotIndex) then return end

	activeChargeSlot = slotIndex
	chargeStartTime = tick()
end

function SpellCastHandler.ReleaseCast(slotIndex)
	if activeChargeSlot ~= slotIndex then return end

	local spellName, cooldown = getSpellNameFromSlot(slotIndex)
	if not spellName then return end

	local chargeTime = tick() - chargeStartTime
	activeChargeSlot = nil
	chargeStartTime = 0

	CoolDownHandler.StartCooldown(slotIndex, cooldown)
	startCooldownVisual(slotIndex, cooldown)

	local mouse = player:GetMouse()
	local targetPos = mouse and mouse.Hit.Position or nil

	ServerCastSpell:FireServer(spellName, targetPos, chargeTime)
end

return SpellCastHandler
