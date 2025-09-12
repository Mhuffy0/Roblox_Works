--- Services ---
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local players = game:GetService("Players")
local UIS  = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")

local player = players.LocalPlayer

--- Modules ---
local ModulesFolder = RS.Assets.Modules
local ThirdParty = RS.Assets.Modules.ThirdParty
local Promise = require(RS.Assets.Modules.ThirdParty.Promise)
local RaycastModule = require(RS.Assets.Modules.ThirdParty.RaycastHitboxV4)
local VectorVisualizer = require(RS.Assets.Modules.ThirdParty.VectorVisualizer)

--- Configuration ---
local Config = {
    SlideCooldown = 1, -- seconds
    SlideAcceleration = 55,
    AirTimeBeforeSlideStop = 0.3,
    CameraTurnSensitivity = 0.5,
    NormalWalkSpeed = 16,
    SlideAnimation = RS.Assets.Animations.Sliding,
    SlideSoundID = "rbxassetid://6429226498",
    SlideSoundVolume = 1,
    GroundDetectionRayLength = 5,
}

--- Variables ---
local character = player.character or player.CharacterAdded:Wait()
local hrp = character:WaitForChild("HumanoidRootPart")
local playerConfig = require(player.PlayerScripts:WaitForChild("PlayerModule"))
local ctrls = playerConfig:GetControls()
local humanoid = character:WaitForChild("Humanoid")
local currentSlideSound = nil

local lastSlideTime = 0
local isCHeld = false -- Tracks if 'C' key is held
local canAutoSlideOnLand = false -- Tracks if conditions are met for auto-slide on landing
local slidePromise = Promise.resolve()

--- RayCast Logic ---
local detectGroundRayDirection = -Vector3.yAxis * Config.GroundDetectionRayLength -- Increased ray length for better ground detection from heights

--Params
local ignoreFolder = Instance.new("Folder")
ignoreFolder.Name = "Ignore"
ignoreFolder.Parent = workspace

local params = RaycastParams.new()
params.FilterDescendantsInstances = { character, workspace.Ignore }
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

--- Instances --- 
local slidingAttachment = Instance.new("Attachment")
slidingAttachment.Name = "SlidingAttachment"
slidingAttachment.Parent = hrp

local alignOrientation = Instance.new("AlignOrientation")
alignOrientation.Enabled = false
alignOrientation.RigidityEnabled = true
alignOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
alignOrientation.Attachment0 = slidingAttachment
alignOrientation.Parent = hrp

local alignPosition = Instance.new("AlignPosition")
alignPosition.RigidityEnabled = true
alignPosition.Attachment0 = slidingAttachment
alignPosition.Parent = hrp

--- Initial Setup ---
humanoid.WalkSpeed = Config.NormalWalkSpeed

--- Functions ---
function isSliding()
	return (slidePromise and slidePromise:getStatus() == Promise.Status.Started)
end

local function isBusy()
	return humanoid:GetAttribute("IsDowned")
		or humanoid:GetAttribute("IsAttacking")
		or humanoid:GetAttribute("IsSkillActive")
		or humanoid:GetAttribute("GettingHit")
		or humanoid:GetAttribute("Stunned")
		-- or humanoid:GetAttribute("IsDashing") -- Removed
		or humanoid:GetAttribute("IsInCutscene")
end

function onSlideKeyPressed(actionName, inputState, inputObject)
	if inputState == Enum.UserInputState.Begin then
		isCHeld = true -- Set C as held

		local currentState = humanoid:GetState()
		if currentState == Enum.HumanoidStateType.Jumping or currentState == Enum.HumanoidStateType.Freefall then
			canAutoSlideOnLand = true 
			return Enum.ContextActionResult.Sink
		end
		
		if isBusy() then
			warn("⛔ Slide blocked: player is busy.")
			return Enum.ContextActionResult.Sink
		end
		if tick() - lastSlideTime < Config.SlideCooldown then
            warn("⛔ Slide blocked: cooldown.")
			return Enum.ContextActionResult.Sink
		end

		local jumpRequestEv
		slidePromise = doSlide():finally(function()
			if jumpRequestEv then jumpRequestEv:Disconnect() end
			game:GetService("RunService").Heartbeat:Wait()
		end)
		jumpRequestEv = UIS.JumpRequest:Connect(function()
			if slidePromise and slidePromise:getStatus() == Promise.Status.Started then
				slidePromise:cancel()
			end
		end)

	elseif inputState == Enum.UserInputState.End then
		isCHeld = false
		if not isSliding() then return end
		slidePromise:cancel()
	end
end

CAS:BindAction("SLIDE_ACTION", onSlideKeyPressed, true, Enum.KeyCode.C)

humanoid.StateChanged:Connect(function(oldState, newState)
	if newState == Enum.HumanoidStateType.Landed then
		if canAutoSlideOnLand then
			if isBusy() then
				warn("⛔ Auto-slide blocked on land: player is busy.")
			elseif tick() - lastSlideTime < Config.SlideCooldown then
				warn("⛔ Auto-slide blocked on land: cooldown.")
			else
				local jumpRequestEv
				slidePromise = doSlide():finally(function()
					if jumpRequestEv then jumpRequestEv:Disconnect() end
					game:GetService("RunService").Heartbeat:Wait()
				end)
				jumpRequestEv = UIS.JumpRequest:Connect(function()
					 if slidePromise and slidePromise:getStatus() == Promise.Status.Started then
						slidePromise:cancel()
					end
				end)
			end
		end
		canAutoSlideOnLand = false
	
	elseif newState == Enum.HumanoidStateType.Jumping or newState == Enum.HumanoidStateType.Freefall then
		if isCHeld then 
			canAutoSlideOnLand = true
		end
	else 
		local incompatibleStates = {
			[Enum.HumanoidStateType.Climbing] = true,
			[Enum.HumanoidStateType.Swimming] = true,
			[Enum.HumanoidStateType.Seated] = true,
			[Enum.HumanoidStateType.Dead] = true,
			[Enum.HumanoidStateType.Ragdoll] = true,
		}
		if incompatibleStates[newState] then
			canAutoSlideOnLand = false
		end
	end
end)

function projectOnPlane(vector, planeNormal)
	local sqrMag = planeNormal:Dot(planeNormal)
	if sqrMag < 1e-5 then
		return vector
	else
		local dot = vector:Dot(planeNormal)
		return vector - planeNormal * dot / sqrMag
	end
end

function doSlide()	
	if isBusy() then
		warn("⛔ Slide prevented: player is busy.")
		return Promise.resolve()
	end
	
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local slidingAnimTrack = animator:LoadAnimation(Config.SlideAnimation)
	slidingAnimTrack.Looped = true

	local hitNothingPromise = Promise.resolve()
	local postMovementEv
	local slideHitbox
	local isGrounded = true
	local oldCameraCFrame = game.Workspace.Camera.CFrame
	local initialPos = hrp.Position

	local function reset()	
        lastSlideTime = tick()
		warn("Slide complete")
		if postMovementEv then postMovementEv:Disconnect() end
		postMovementEv = nil

		local activeController = ctrls:GetActiveController()
		CAS:UnbindAction("SinkKeys")

		local rightHeld = UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0
		local leftHeld = UIS:IsKeyDown(Enum.KeyCode.A) and -1 or 0
		local upHeld = UIS:IsKeyDown(Enum.KeyCode.W) and -1 or 0
		local downHeld = UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0

		activeController.leftValue = leftHeld
		activeController.rightValue = rightHeld
		activeController.forwardValue = upHeld
		activeController.backwardValue = downHeld
		activeController:UpdateMovement()

		slidingAnimTrack:Stop()
		hitNothingPromise:cancel()

		if slideHitbox then slideHitbox:Destroy() end
		local val = RS.Remotes.SlideHitbox.RemoveSlideHitbox:FireServer()

		alignOrientation.Enabled = false
		humanoid:ChangeState(Enum.HumanoidStateType.Running)
		humanoid.WalkSpeed = Config.NormalWalkSpeed
		humanoid.AutoRotate = true
		humanoid:SetAttribute("IsDashing", false)

		print((initialPos - hrp.Position).magnitude)
		if character:FindFirstChild("Animate") then
			character:FindFirstChild("Animate").Enabled = true
		end
		if currentSlideSound then
			currentSlideSound:Stop()
			currentSlideSound:Destroy()
			currentSlideSound = nil
		end
	end

	return Promise.new(function(resolve, reject, onCancel)
		local function resetAndResolve()
			reset()
			resolve()
		end

		local timeSinceSlideStart = 0
		local slopeVec
		local floorNormal
		local slideDir = 0
		local raycastResult = workspace:Raycast(character["Right Leg"].Position, detectGroundRayDirection, params)

		if not raycastResult then
			raycastResult = workspace:Raycast(character["Left Leg"].Position, detectGroundRayDirection, params)
		end

		if not raycastResult then
			warn("not on valid ground to slide")
			resolve()
			return
		end

		floorNormal = raycastResult.Normal
		slopeVec = projectOnPlane(hrp.CFrame.LookVector, floorNormal)

		if slopeVec.y > 0.05 then
			warn("slope too steep")
			resolve()
			return
		end

		warn("Initiating slide.")
		RS.Remotes.SlideHitbox.AttachSlideHitbox:FireServer()

		onCancel(function()
			RS.Remotes.SlideHitbox.RemoveSlideHitbox:FireServer()
			if currentSlideSound then
				currentSlideSound:Stop()
				currentSlideSound:Destroy()
				currentSlideSound = nil
			end
			if alignOrientation.Enabled or (slidingAnimTrack and slidingAnimTrack.IsPlaying) then
				reset()
			end
		end)

		character:WaitForChild("RightFootBox")
		local onHitNothingEv

		local function onHitNothing()
			warn("on hit nothing initiated")
			isGrounded = false
			hitNothingPromise = Promise.new(function(resolveHitNothing) 
				task.wait(Config.AirTimeBeforeSlideStop)
				warn("Hit nothing, reset")
				slidingAnimTrack:Stop()
				task.spawn(function()
					task.wait()
					resetAndResolve()
				end)
			end)
		end

		alignOrientation.Enabled = true
		if character:FindFirstChild("Animate") then
			character:FindFirstChild("Animate").Enabled = false
		end
		humanoid.AutoRotate = false
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		humanoid:SetAttribute("IsDashing", true)

		warn("velocity before " .. hrp.AssemblyLinearVelocity.Magnitude)
		hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity * 0.6

		for i,v in character.Humanoid:FindFirstChild("Animator"):GetPlayingAnimationTracks() do
			v:Stop()
			v:Destroy()
		end

		CAS:BindAction(
			"SinkKeys",
			function() return Enum.ContextActionResult.Sink end,
			false,
			Enum.PlayerActions.CharacterForward,
			Enum.PlayerActions.CharacterBackward,
			Enum.PlayerActions.CharacterLeft,
			Enum.PlayerActions.CharacterRight
		)

		slidingAnimTrack:Play(0.1)
		
		local slideSound = Instance.new("Sound")
		slideSound.Name = "SlideSound"
		slideSound.SoundId = Config.SlideSoundID
		slideSound.Volume = Config.SlideSoundVolume
		slideSound.Looped = true
		slideSound.RollOffMaxDistance = 100
		slideSound.RollOffMode = Enum.RollOffMode.Linear
		slideSound.EmitterSize = 20
		slideSound.Parent = hrp
		slideSound:Play()
		currentSlideSound = slideSound

		local forwardForce = slopeVec.Unit * hrp.AssemblyMass * Config.SlideAcceleration
		hrp:ApplyImpulse(forwardForce)

		task.spawn(function()
			game:GetService("RunService").Heartbeat:Wait()
			warn("velocity after " .. hrp.AssemblyLinearVelocity.Magnitude)
		end)

		postMovementEv = RunService.Heartbeat:Connect(function(dt)
			timeSinceSlideStart += dt
			local currentCameraCFrame = workspace.Camera.CFrame
			local oldRightVector = oldCameraCFrame.RightVector
			local currentRightVector = currentCameraCFrame.RightVector
			local cameraSpeed = oldRightVector:Angle(currentRightVector, Vector3.yAxis) / dt

			if isGrounded then
				local linearVelo = hrp.AssemblyLinearVelocity
				linearVelo = projectOnPlane(linearVelo, floorNormal)
				local rotSpeed = cameraSpeed * Config.CameraTurnSensitivity
				hrp.AssemblyLinearVelocity =  CFrame.fromAxisAngle(floorNormal, rotSpeed * dt) * linearVelo
			end

			alignOrientation.CFrame = CFrame.lookAt(Vector3.zero, hrp.AssemblyLinearVelocity)
			oldCameraCFrame = currentCameraCFrame

			if timeSinceSlideStart >= 0.1 then
				local raycastResultTorso = workspace:Raycast(character["Torso"].Position + character["Torso"].CFrame.UpVector * -1, -character["Torso"].CFrame.LookVector * 2, params)
				if raycastResultTorso then
					isGrounded = true
					hitNothingPromise:cancel()
					floorNormal = raycastResultTorso.Normal
				else
					if isGrounded then
						onHitNothing()
					end
				end
			end

			if timeSinceSlideStart >= 0.5 then
				if hrp.AssemblyLinearVelocity.Magnitude < Config.NormalWalkSpeed then
					warn("Close to 0 velo exiting slide ...")
					resetAndResolve()
					return
				end
			end
		end)		

		slideHitbox = RaycastModule.new(character)
		slideHitbox.DetectionMode = RaycastModule.DetectionMode.PartMode
		slideHitbox.Visualizer = false
		slideHitbox.RaycastParams = params
		slideHitbox.RayLengthMultiplier = 2

		slideHitbox.OnHit:Connect(function(part, _, raycastResultHitbox) 
			if not part.CanCollide then return end
			slideHitbox:HitStart()
			local slopeVecHit = projectOnPlane(hrp.AssemblyLinearVelocity, raycastResultHitbox.Normal) 
			if slopeVecHit.y > 0.2 then	
				warn("hit something too steep")
				resetAndResolve()
				return
			end
			if not isGrounded or (floorNormal:Dot(raycastResultHitbox.Normal) < 0.97) then
				--alignPosition.Position = alignPosition.Position + Vector3.new(0, 3, 0)
			end
			floorNormal = raycastResultHitbox.Normal
		end)
		slideHitbox:HitStart()

		onCancel(function() 
			if alignOrientation.Enabled or (slidingAnimTrack and slidingAnimTrack.IsPlaying) then
				reset()
			end
		end)
	end)
end

