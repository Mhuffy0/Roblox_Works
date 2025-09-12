local iFrameModule = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local AfterImageModule = require(ReplicatedStorage.Modules.SpellSys.Effects.AfterImageModule)

local VFXFolder = ReplicatedStorage:WaitForChild("VFX"):WaitForChild("Dodge")
local DODGE_SFX_ID = "rbxassetid://118534165523355"
local LIFETIME = 0.75

-- Per-character state
local dodgeState = {} -- [char] = {active = true, wasTargeted = false, lastHealth = number}


-- Normalize attacker to character Model
local function getAttackerModel(attacker)
	if not attacker then return nil end
	if attacker:IsA("BasePart") then
		return attacker:FindFirstAncestorOfClass("Model")
	elseif attacker:IsA("Player") then
		return attacker.Character
	elseif attacker:IsA("Model") then
		return attacker
	end
	return nil
end

-- iFrame
function iFrameModule.SetIFrame(char, duration, attacker, onDodge)
	if not char or not char:IsDescendantOf(workspace) then return {WasDodged = false} end
	char:SetAttribute("iFrame", true)
	
	attacker = getAttackerModel(attacker)

	local result = {WasDodged = false}
	dodgeState[char] = {
		active = true,
		wasTargeted = false,
		attacker = attacker,
		onDodge = onDodge
	}

	task.delay(duration or LIFETIME, function()
		if char then
			char:SetAttribute("iFrame", false)

			if dodgeState[char] and dodgeState[char].wasTargeted then
				result.WasDodged = true
				iFrameModule.TriggerDodgeEffect(char, true)

				if typeof(onDodge) == "function" then
					onDodge()
				end
			end
		end
		dodgeState[char] = nil
	end)

	return result
end


-- HitboxModule should call this to confirm hit attempt
function iFrameModule.RegisterHitAttempt(targetChar, attacker)
	if not targetChar then return end --Do not delete this shit i dont know how it work but DO NOT

	local state = dodgeState[targetChar]
	if state and state.active then
		state.wasTargeted = true
		state.attacker = getAttackerModel(attacker)
		iFrameModule.TriggerDodgeEffect(targetChar, true)

		if typeof(state.onDodge) == "function" then
			state.onDodge()
			state.onDodge = nil -- prevent double fire
		end
	end


	-- Optional logging
	if attacker then
		local attackerName = "[Unknown]"
		if attacker:IsA("Player") then
			attackerName = attacker.Name
		elseif attacker:IsA("Model") and attacker:FindFirstChildOfClass("Humanoid") then
			attackerName = attacker.Name
		end
		print("⚡ Dodged attack from", attackerName)
	end
end


-- Visual and Audio feedback
local function TriggerDodgeEffect(char, isPerfect)
	if not char or not char:IsA("Model") then return end

	local torso = char:FindFirstChild("Torso")
	if not torso then return end

	for _, vfx in pairs(VFXFolder:GetChildren()) do
		local attach = Instance.new("Attachment")
		attach.Parent = torso

		local clone = vfx:Clone()
		clone.Parent = attach

		if clone:IsA("ParticleEmitter") then
			clone:Emit(1)
		elseif clone:IsA("Folder") then
			for _, sub in ipairs(clone:GetChildren()) do
				if sub:IsA("ParticleEmitter") then
					sub:Emit(1)
				end
			end
		end

		Debris:AddItem(attach, LIFETIME)
	end

	local root = char:FindFirstChild("HumanoidRootPart")
	if isPerfect and root then
		local sound = Instance.new("Sound")
		sound.SoundId = DODGE_SFX_ID
		sound.Volume = 1
		sound.PlayOnRemove = true
		sound.Parent = root
		sound:Destroy()
		
		AfterImageModule.Spawn(char, {
			Duration = LIFETIME,
			TickRate = 0.05,
			Color = Color3.fromRGB(0, 0, 0),
			Transparency = 0.3
		})

	end
end

-- Shortcut for instant dodge + feedback
function iFrameModule.DoIFrame(char)
	iFrameModule.SetIFrame(char)
end

function iFrameModule.GetAttacker(char)
	local state = dodgeState[char]
	return state and state.attacker
end

iFrameModule.TriggerDodgeEffect = TriggerDodgeEffect
return iFrameModule

