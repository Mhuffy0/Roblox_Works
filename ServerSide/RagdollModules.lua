local module = {}
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ragParts = script.Parent.RagdollParts:GetChildren()

function module:Setup(char: Model)
	local humanoid = char:FindFirstChild("Humanoid")
	assert(humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 and humanoid.RootPart, "❌ Invalid rig setup")
	assert(char:FindFirstChild("HumanoidRootPart"), "❌ Missing HumanoidRootPart")

	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part:SetNetworkOwner(nil)
		end
	end

	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	char.Head.Size = Vector3.new(1, 1, 1)

	local clones = {}
	for _, part in ipairs(ragParts) do
		clones[part.Name] = part:Clone()
	end

	local constraintFolder = Instance.new("Folder")
	constraintFolder.Name = "RagdollConstraints"
	local attachmentCFrames = {
		["Neck"] = {CFrame.new(0, 1, 0, 0, -1, 0, 1, 0, -0, 0, 0, 1), CFrame.new(0, -0.5, 0, 0, -1, 0, 1, 0, -0, 0, 0, 1)},
		["Left Shoulder"] = {CFrame.new(-1.3, 0.75, 0, -1, 0, 0, 0, -1, 0, 0, 0, 1), CFrame.new(0.2, 0.75, 0, -1, 0, 0, 0, -1, 0, 0, 0, 1)},
		["Right Shoulder"] = {CFrame.new(1.3, 0.75, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1), CFrame.new(-0.2, 0.75, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
		["Left Hip"] = {CFrame.new(-0.5, -1, 0, 0, 1, -0, -1, 0, 0, 0, 0, 1), CFrame.new(0, 1, 0, 0, 1, -0, -1, 0, 0, 0, 0, 1)},
		["Right Hip"] = {CFrame.new(0.5, -1, 0, 0, 1, -0, -1, 0, 0, 0, 0, 1), CFrame.new(0, 1, 0, 0, 1, -0, -1, 0, 0, 0, 0, 1)},
	}

	for _, motor in ipairs(char:GetDescendants()) do
		if motor:IsA("Motor6D") and attachmentCFrames[motor.Name] then
			local a0 = Instance.new("Attachment")
			a0.CFrame = attachmentCFrames[motor.Name][1]
			a0.Name = "RagdollAttachment"
			a0.Parent = motor.Part0

			local a1 = Instance.new("Attachment")
			a1.CFrame = attachmentCFrames[motor.Name][2]
			a1.Name = "RagdollAttachment"
			a1.Parent = motor.Part1

			local bsc = Instance.new("BallSocketConstraint")
			bsc.Attachment0 = a0
			bsc.Attachment1 = a1
			bsc.Radius = 0.15
			bsc.LimitsEnabled = true
			bsc.TwistLimitsEnabled = false
			bsc.UpperAngle = 90
			bsc.TwistLowerAngle = -45
			bsc.TwistUpperAngle = 45
			bsc.Parent = constraintFolder
		end
	end

	constraintFolder.Parent = char

	local motorFolder = Instance.new("Folder")
	motorFolder.Name = "Motors"
	for _, motor in ipairs(char.Torso:GetChildren()) do
		if motor:IsA("Motor6D") then
			local ref = Instance.new("ObjectValue")
			ref.Value = motor
			ref.Parent = motorFolder
		end
	end
	motorFolder.Parent = constraintFolder

	local trigger = Instance.new("BoolValue")
	trigger.Name = "RagdollTrigger"
	trigger.Parent = char
	trigger.Changed:Connect(function(value)
		if value then module:Ragdoll(char) else module:Unragdoll(char) end
	end)
end

function module:Ragdoll(char: Model)
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	char:SetAttribute("Ragdolled", true)
	char:SetAttribute("RagdollStart", tick())
	humanoid.Jump = false
	
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false

	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		local forward = -root.CFrame.LookVector
		local fallVec = forward + Vector3.new(0, -2, 0)
		root.AssemblyLinearVelocity = fallVec.Unit * 70
		root.AssemblyAngularVelocity = Vector3.zero
	end

	local motors = char:FindFirstChild("RagdollConstraints") and char.RagdollConstraints:FindFirstChild("Motors")
	if motors then
		for _, obj in ipairs(motors:GetChildren()) do
			if obj:IsA("ObjectValue") and obj.Value then
				obj.Value.Enabled = false
			end
		end
	end

	for _, part in ipairs(char:GetChildren()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Ragdoll"
		end
	end

	for _, limb in ipairs(char:GetChildren()) do
		if limb:IsA("BasePart") and limb.Name ~= "Head" and limb.Name ~= "HumanoidRootPart" then
			if not limb:FindFirstChild("PhysicsCollider") then
				local collider = Instance.new("Part")
				collider.Size = limb.Size * 0.7
				collider.Name = "PhysicsCollider"
				collider.Transparency = 1
				collider.Anchored = false
				collider.CanCollide = true
				collider.Massless = false
				collider.CustomPhysicalProperties = PhysicalProperties.new(5, 0.6, 0.3)
				collider.CFrame = limb.CFrame
				collider.Parent = limb

				local weld = Instance.new("WeldConstraint")
				weld.Part0 = limb
				weld.Part1 = collider
				weld.Parent = collider
			end
		end
	end
end

function module:Unragdoll(char: Model)
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	char:SetAttribute("Ragdolled", false)

	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0

	local root = char:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end

	local motors = char:FindFirstChild("RagdollConstraints") and char.RagdollConstraints:FindFirstChild("Motors")
	if motors then
		for _, obj in ipairs(motors:GetChildren()) do
			if obj:IsA("ObjectValue") and obj.Value then
				obj.Value.Enabled = true
			end
		end
	end

	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Default"
			local collider = part:FindFirstChild("PhysicsCollider")
			if collider then collider:Destroy() end
		end
	end

	task.delay(0.6, function()
		local startTime = char:GetAttribute("RagdollStart") or 0
		local elapsed = tick() - startTime
		local minTime = 1.5

		-- Wait until minimum ragdoll time has passed
		if elapsed < minTime then
			task.delay(minTime - elapsed, function()
				module:Unragdoll(char)
			end)
			return
		end

		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end

		-- Check velocity: if they're still flopping or flying, wait longer
		local velocity = root.AssemblyLinearVelocity.Magnitude
		if velocity > 10 then
			task.delay(0.25, function()
				module:Unragdoll(char)
			end)
			return
		end

		if humanoid and humanoid.Health > 0 then
			-- ✅ Recovery allowed
			char:SetAttribute("Ragdolled", false)

			local uprightCFrame = CFrame.new(root.Position) * CFrame.Angles(0, root.Orientation.Y, 0)
			root.CFrame = uprightCFrame
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero

			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
			humanoid.WalkSpeed = 16
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)

end

return module
