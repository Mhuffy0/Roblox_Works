-- VelocityFOVHandler
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- === CONFIG ===
local BASE_FOV = 60
local MAX_FOV = 100
local BOOST_DURATION = 0.35
local RETURN_DURATION = 0.3
local VELOCITY_TRIGGER = 90
local COOLDOWN = 1.2
-- =============

local hrp = nil
local lastBoost = 0
local currentTween = nil

-- Smoothly tween to target FOV
local function tweenFOV(targetFOV, duration)
	if currentTween then currentTween:Cancel() end
	currentTween = TweenService:Create(cam, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		FieldOfView = targetFOV
	})
	currentTween:Play()
end

-- Reset FOV
local function resetFOV()
	tweenFOV(BASE_FOV, RETURN_DURATION)
end

-- Reacquire character HumanoidRootPart
local function setupCharacter(char)
	hrp = char:WaitForChild("HumanoidRootPart", 3)
end

player.CharacterAdded:Connect(setupCharacter)
if player.Character then setupCharacter(player.Character) end

RunService.RenderStepped:Connect(function()
	if not hrp or not cam then return end

	local velocity = hrp.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

	if flatSpeed >= VELOCITY_TRIGGER and tick() - lastBoost > COOLDOWN then
		lastBoost = tick()

		-- Calculate boost strength (optional dynamic FOV)
		local boostFOV = math.clamp(BASE_FOV + (flatSpeed - VELOCITY_TRIGGER) * 0.2, BASE_FOV + 5, MAX_FOV)

		tweenFOV(boostFOV, BOOST_DURATION)

		task.delay(BOOST_DURATION + 0.1, function()
			if tick() - lastBoost >= COOLDOWN - 0.1 then
				resetFOV()
			end
		end)
	end
end)
