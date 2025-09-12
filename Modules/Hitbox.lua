local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local RockModulePro = require(game.ReplicatedStorage.Modules.RockModulePro)
local iFrameModule = require(game.ReplicatedStorage.Modules.Combat.iFrameModule)
local StuntModule = require(script.Parent.StuntModule)
local RockModule = require(game.ReplicatedStorage.Modules.RocksModule) -- Duplicate require, assuming one is correct or to be chosen
local ShatterModule = require(game.ReplicatedStorage.Modules.ShatterModule)

local HitboxModule = {}
local flinchCooldowns = {} -- per-character cooldown table
local activeVisuals = {}

--[[ HitboxModule.SpawnHitbox({
	FrameType: "Static" | "Dynamic" (optional, default = "Static"),
	CFrame: CFrame, -- used for both types
	Size: Vector3,
	Damage: number,
	Duration: number,
	Creator: Player,
	Visual: bool,
	Knockback: Vector3 or "Radial" or "LinearBack",
	Stunt: true (optional),
	StuntType: "Big" | "Small",
	Impact: "Wall" | "Ground",
	StuntTime: number (optional),
	OnHit: function({ Character, Humanoid, Root, Player, HitPosition })
}) ]]

function HitboxModule._ProcessHit(char, root, humanoid, player, options, hitTargets)
	if not humanoid or hitTargets[char] then return end
	if typeof(options.Creator) == "Instance" and options.Creator:IsA("Player") then
		if char == options.Creator.Character then return end
	end


	if char:GetAttribute("Stunned") then return end
	if char:GetAttribute("iFrame") then
		if hitTargets[char] then return end -- 🔧 Already marked dodged this frame
		hitTargets[char] = true             -- ✅ Mark it dodged even if iframe active

		if options.Creator then
			iFrameModule.RegisterHitAttempt(char, options.Creator)
		else
			warn("⚠️ Dodged but no attacker found", debug.traceback())
		end
		return
	end



	hitTargets[char] = true
	-- Tag the attacker
	local creatorTag = Instance.new("ObjectValue")
	creatorTag.Name = "creator"
	creatorTag.Value = options.Creator
	creatorTag.Parent = humanoid
	Debris:AddItem(creatorTag, 1)

	-- Damage
	humanoid:TakeDamage(options.Damage)

	-- Optional Tick Damage (Burn, Poison, etc.)
	if options.TickDamage and options.TickDuration then
		local interval = options.TickInterval or 0.25
		local totalTicks = math.floor(options.TickDuration / interval)
		local tickCount = 0

		task.spawn(function()
			while tickCount < totalTicks and humanoid and humanoid.Health > 0 do
				humanoid:TakeDamage(options.TickDamage)
				tickCount += 1
				task.wait(interval)
			end
		end)
	end

	--Apply ragdoll First
	if options.StuntType == "Big"and options.Knockback ~= "LinearBack" then
		local trigger = char:FindFirstChild("RagdollTrigger")
		if trigger then
			trigger.Value = true
		else
			char:SetAttribute("Ragdolled", true)
		end
	end

	if typeof(options.OnHit) == "function" then
		options.OnHit({
			Character = char,
			Humanoid = humanoid,
			Root = root,
			Player = player,
			HitPosition = root.Position
		})
	end

	-- Play flinch animation for NPCs with cooldown
	if not player and humanoid and not flinchCooldowns[char] then
		local animIds = {
			"rbxassetid://112706156217529",
			"rbxassetid://101432888888314",
			"rbxassetid://115435838219467",
		}
		local anim = Instance.new("Animation")
		anim.AnimationId = animIds[math.random(1, #animIds)]

		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				t:Stop(0.05)
			end
		end

		local track = humanoid:LoadAnimation(anim)
		if track then
			track.Priority = Enum.AnimationPriority.Action 
			track:Play(0.05)
			track:AdjustSpeed(1)
		end

		flinchCooldowns[char] = true
		task.delay(1.2, function()
			flinchCooldowns[char] = nil
		end)
	end




	local dir

	if options.Knockback == "LinearBack" and options.Creator and root then
		local attackerRoot = options.Creator:FindFirstChild("HumanoidRootPart")
		if options.Creator:IsA("Player") and options.Creator.Character then
			attackerRoot = options.Creator.Character:FindFirstChild("HumanoidRootPart")
		end

		if attackerRoot then
			--  Knockback direction (away from attacker)
			dir = (root.Position - attackerRoot.Position).Unit

			-- Snap to face the attacker
			root.CFrame = CFrame.lookAt(root.Position, attackerRoot.Position, Vector3.yAxis)

		end

	elseif options.Knockback == "Small" and options.Creator then
		local attackerRoot = options.Creator:FindFirstChild("HumanoidRootPart")
		if options.Creator:IsA("Player") and options.Creator.Character then
			attackerRoot = options.Creator.Character:FindFirstChild("HumanoidRootPart")
		end
		if attackerRoot then
			dir = attackerRoot.CFrame.LookVector.Unit
		end

	elseif options.Knockback == "Radial" and options.Creator then
		local attackerRoot = options.Creator:FindFirstChild("HumanoidRootPart")
		if options.Creator:IsA("Player") and options.Creator.Character then
			attackerRoot = options.Creator.Character:FindFirstChild("HumanoidRootPart")
		end
		if attackerRoot then
			local baseDir = attackerRoot.CFrame.LookVector.Unit
			dir = (baseDir + Vector3.new(0, 0.5, 0)).Unit
		end

	elseif typeof(options.Knockback) == "Vector3" then
		dir = options.Knockback.Unit
	end



	if dir then
		local arcDir

		-- Arc logic
		if options.Knockback == "Small" then
			local horizontal = Vector3.new(dir.X, 0, dir.Z) * 5
			local vertical = Vector3.new(0, 0.55, 0)
			arcDir = horizontal + vertical
		elseif options.Knockback == "LinearBack" then
			local horizontal = Vector3.new(dir.X, 0, dir.Z) * 100
			arcDir = horizontal
		else
			local horizontal = Vector3.new(dir.X, 0, dir.Z) * 80
			local vertical = Vector3.new(0, 1.5, 0)
			arcDir = horizontal + vertical
		end

		-- Always apply knockback
		root.AssemblyLinearVelocity = arcDir
		root.AssemblyAngularVelocity = Vector3.zero

		local attachment = Instance.new("Attachment")
		attachment.Parent = root
		local lv = Instance.new("LinearVelocity")
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VectorVelocity = arcDir
		lv.MaxForce = math.huge
		lv.Attachment0 = attachment
		lv.Parent = root
		Debris:AddItem(lv, 0.375)

		-- Wall Impact Interrupter (runs after force is applied)
		if options.Impact == "Wall" then
			local touched = false
			local connection
			connection = root.Touched:Connect(function(hit)
				if touched then return end
				if not hit:IsA("BasePart") or not hit.CanCollide then return end
				if hit:IsDescendantOf(char) then return end
				if Players:GetPlayerFromCharacter(hit.Parent) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Debris") or {}) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Cache") or {}) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Effects") or {}) then return end
				if hit.Name == "Floor" or hit.Name == "Ground" or hit.Name == "Terrain" then return end -- 💡 easy win if your floors are named

				local velocity = root.AssemblyLinearVelocity
				if velocity.Magnitude < 1 then return end -- ignore if almost stopped

				-- Use velocity for direction, or LookVector if you want
				local rayParams = RaycastParams.new()
				rayParams.FilterDescendantsInstances = {char}
				rayParams.FilterType = Enum.RaycastFilterType.Blacklist
				local ray = workspace:Raycast(root.Position, velocity.Unit * 2, rayParams)
				local normal = ray and ray.Normal or Vector3.new(0,1,0)
				local upDot = math.abs(normal:Dot(Vector3.new(0,1,0)))

				-- Now: also check where the root is compared to the hit part
				local hitY = hit.Position.Y
				local rootY = root.Position.Y
				local heightDiff = rootY - hitY

				-- Only count as wall if normal is sideways and root is within 2 studs vertically of the collision
				if upDot < 0.2 and math.abs(heightDiff) < 2 then
					touched = true
					print("[HITBOX WALL IMPACT] Hit wall part:", hit:GetFullName())
					connection:Disconnect()

					-- Play wall impact sound
					local sound = Instance.new("Sound")
					sound.SoundId = "rbxassetid://1741599172"
					sound.Volume = 1
					sound.Parent = root
					sound:Play()
					Debris:AddItem(sound, 2)

					-- Cancel all velocities
					for _, obj in ipairs(root:GetChildren()) do
						if obj:IsA("LinearVelocity") or obj:IsA("VectorForce") or obj:IsA("Attachment") then
							obj:Destroy()
						end
					end
					root.AssemblyLinearVelocity = Vector3.zero
					root.AssemblyAngularVelocity = Vector3.zero
					root:SetAttribute("WallLocked", true)

					local hum = char:FindFirstChildWhichIsA("Humanoid")
					if hum then hum:ChangeState(Enum.HumanoidStateType.Physics) end

					local trigger = char:FindFirstChild("RagdollTrigger")
					if trigger then
						trigger.Value = true
					else
						char:SetAttribute("Ragdolled", true)
					end

					local pos = root.Position + Vector3.new(0, 2, 0)
					RockModule.Ground(pos, 3, Vector3.new(1, 1, 1), {char}, 6, false, 0.75)
					ShatterModule.Explosion(CFrame.new(pos), 6, 0.6, 1, false)

					task.delay(1, function()
						if trigger then
							trigger.Value = false
						else
							char:SetAttribute("Ragdolled", false)
						end
					end)
				end
			end)

			-- Failsafe: disconnect after 1.5s if not touched (optional)
			task.delay(1.5, function()
				if not touched then
					print("[HITBOX WALL IMPACT] No wall hit detected after 1.5s. Force continues.")
					if typeof(options.OnNoWall) == "function" then
						options.OnNoWall({
							Character = char,
							Root = root,
							ArcDir = arcDir,
							Humanoid = root.Parent:FindFirstChildWhichIsA("Humanoid"),
						})
					end
				end
				if connection then connection:Disconnect() end
			end)
		end
	end



	if options.Knockback == "LinearBack" and options.Creator and root and humanoid then
		local attackerRoot = options.Creator:IsA("Player") and options.Creator.Character and options.Creator.Character:FindFirstChild("HumanoidRootPart")
			or options.Creator:FindFirstChild("HumanoidRootPart")

		if attackerRoot then
			-- Calculate direction and face victim away from attacker
			local dir = (root.Position - attackerRoot.Position).Unit
			root.CFrame = CFrame.lookAt(root.Position, attackerRoot.Position, Vector3.yAxis)

			-- Stop all current animations
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
					t:Stop()
				end
			end

			-- ========== [START SLIDE IMMEDIATELY] ==========
			local slideCancelled = false
			local track, anim, hum
			if animator then
				anim = Instance.new("Animation")
				anim.AnimationId = "rbxassetid://82387299630991"
				track = animator:LoadAnimation(anim)
				hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then hum.WalkSpeed = 0 end
				track:Play()
				-- Play slide sound
				local sound = Instance.new("Sound")
				sound.SoundId = "rbxassetid://70791860654493"
				sound.Volume = 1
				sound.Parent = root
				sound:Play()
				game.Debris:AddItem(sound, 1)
			end

			local slideTrailConn
			local lastPunchTime = 0
			local punchInterval = 0.15

			-- Slide trail
			slideTrailConn = RunService.Heartbeat:Connect(function()
				if slideCancelled then
					if slideTrailConn then slideTrailConn:Disconnect() end
					return
				end
				if tick() - lastPunchTime < punchInterval then return end
				lastPunchTime = tick()
				local currentPos = root.Position - root.CFrame.LookVector * 2
				local dir = root.CFrame.LookVector
				require(game.ReplicatedStorage.Modules.PunchRock).Punch(
					currentPos,
					dir,
					Vector3.new(0, -40, 0),
					0, 1, 2, 1, 1, 1, 0.75, 0, 0.05, 1
				)
			end)

			-- ========== [WALL INTERRUPT: Cancel Slide & Wall Impact] ==========
			local touched = false
			local connection
			connection = root.Touched:Connect(function(hit)
				if touched then return end
				if not hit:IsA("BasePart") or not hit.CanCollide then return end
				if hit:IsDescendantOf(char) then return end
				if Players:GetPlayerFromCharacter(hit.Parent) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Debris") or {}) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Cache") or {}) then return end
				if hit:IsDescendantOf(workspace:FindFirstChild("Effects") or {}) then return end

				-- Only trigger on wall, not floor
				local forward = root.CFrame.LookVector
				local rayParams = RaycastParams.new()
				rayParams.FilterDescendantsInstances = {char}
				rayParams.FilterType = Enum.RaycastFilterType.Blacklist
				local ray = workspace:Raycast(root.Position, forward * 3, rayParams)
				local normal = ray and ray.Normal or Vector3.new(0,1,0)
				local hitPoint = ray and ray.Position or root.Position

				-- Absolute dot for up vector
				local upDot = math.abs(normal:Dot(Vector3.new(0,1,0)))
				-- Height difference: positive means wall is below, negative means wall is above root (should be close to 0 for true wall)
				local yDiff = math.abs(hitPoint.Y - root.Position.Y)


				local upDot = math.abs(normal:Dot(Vector3.new(0,1,0)))
				if upDot > 0.1 and yDiff > 2 then
					-- This is a floor (normal points mostly up), not a wall
					return
				end

				touched = true
				slideCancelled = true

				-- CLEANUP: kill animation/sound/trail
				if track and track.IsPlaying then track:Stop() end
				if anim then anim:Destroy() end
				if hum then hum.WalkSpeed = 16 end
				if slideTrailConn then slideTrailConn:Disconnect() end
				connection:Disconnect()

				-- Wall ragdoll & rocks logic (move your wall code here, can call your Impact:Wall block or inline)
				local sound = Instance.new("Sound")
				sound.SoundId = "rbxassetid://1741599172"
				sound.Volume = 1
				sound.Parent = root
				sound:Play()
				Debris:AddItem(sound, 2)

				for _, obj in ipairs(root:GetChildren()) do
					if obj:IsA("LinearVelocity") or obj:IsA("VectorForce") or obj:IsA("Attachment") then
						obj:Destroy()
					end
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root:SetAttribute("WallLocked", true)

				local hum = char:FindFirstChildWhichIsA("Humanoid")
				if hum then hum:ChangeState(Enum.HumanoidStateType.Physics) end

				local trigger = char:FindFirstChild("RagdollTrigger")
				if trigger then
					trigger.Value = true
				else
					char:SetAttribute("Ragdolled", true)
				end

				local pos = root.Position + Vector3.new(0, 2, 0)
				RockModule.Ground(pos, 3, Vector3.new(1, 1, 1), {char}, 6, false, 0.75)
				ShatterModule.Explosion(CFrame.new(pos), 6, 0.6, 1, false)

				task.delay(1, function()
					if trigger then
						trigger.Value = false
					else
						char:SetAttribute("Ragdolled", false)
					end
				end)
			end)

			-- ========== [STOP SLIDE AFTER 1S IF NOT WALL] ==========
			task.delay(1, function()
				if not touched then
					slideCancelled = true
					if track and track.IsPlaying then track:Stop() end
					if anim then anim:Destroy() end
					if hum then hum.WalkSpeed = 16 end
					if slideTrailConn then slideTrailConn:Disconnect() end
					if connection then connection:Disconnect() end
				end
			end)

			char:SetAttribute("Stunned", true)
			task.delay(1, function()
				if char then
					char:SetAttribute("Stunned", false)
				end
			end)
		end
	end



	if options.StuntType == "Big" and options.Knockback ~= "LinearBack" then
		local trigger = char:FindFirstChild("RagdollTrigger")
		if trigger then
			trigger.Value = true
		else
			char:SetAttribute("Ragdolled", true)
		end

		task.delay(0.01, function()
			if not root or not char:IsDescendantOf(workspace) then return end

			-- 🔹 Sliding Rock Trail (client-side visual debris while sliding)
			task.delay(0.05, function()
				if not root or not char:IsDescendantOf(workspace) then return end
				local startPos = root.Position
				local steps = 6
				local delayPerStep = 0.25

				for i = 0, steps do
					task.delay(i * delayPerStep, function()
						if not root:IsDescendantOf(workspace) then return end
						local currentPos = root.Position - root.CFrame.LookVector * 2

						-- Optional: Check if close to ground
						local rayParams = RaycastParams.new()
						rayParams.FilterDescendantsInstances = {char}
						rayParams.FilterType = Enum.RaycastFilterType.Blacklist
						local ray = workspace:Raycast(currentPos, Vector3.new(0, -3, 0), rayParams)
						if not ray then return end

						local dirVector = currentPos - startPos
						local dir = dirVector.Magnitude > 1 and dirVector.Unit or Vector3.new(0, 0, -1)

						require(game.ReplicatedStorage.Modules.PunchRock).Punch(
							currentPos,
							dir,
							Vector3.new(0, -40, 0), -- downward force
							0, 1, 2, 1, 1, 1,        -- size/randomness
							0.75, 0, 0.05, 1        -- lifetime/scatter
						)

						startPos = currentPos
					end)
				end
			end)

			-- ▶️ Predict landing point now
			local velocity = root.AssemblyLinearVelocity
			if velocity.Magnitude > 0 then
				local rayParams = RaycastParams.new()
				rayParams.FilterDescendantsInstances = {char}
				rayParams.FilterType = Enum.RaycastFilterType.Blacklist

				local predictedRay = workspace:Raycast(root.Position, velocity.Unit * 25, rayParams)
				if predictedRay then
					local hitPos = predictedRay.Position
					local dir = (hitPos - root.Position).Unit
					local cframe = CFrame.new(root.Position, hitPos)
				end
			end

			-- Emit 'Flew' VFX
			local torso = char:FindFirstChild("Torso")
			local flewFolder = game.ReplicatedStorage:WaitForChild("VFX"):WaitForChild("Stunt"):WaitForChild("Flew")
			if torso and flewFolder then
				for _, vfx in ipairs(flewFolder:GetChildren()) do
					if vfx:IsA("ParticleEmitter") then
						local particle = vfx:Clone()
						particle.Parent = torso
						particle:Emit(1)
						game.Debris:AddItem(particle, 1)
					end
				end
			end

			local touched = false
			root.Touched:Connect(function(hit)
				if touched or not char:GetAttribute("Ragdolled") then return end
				if hit:IsDescendantOf(char) then return end
				if Players:GetPlayerFromCharacter(hit.Parent) then return end
				if hit.Parent and (hit:IsDescendantOf(char) or hit.Parent:FindFirstChildWhichIsA("Humanoid")) then return end

				touched = true
				local velocity = root.AssemblyLinearVelocity

				-- Ground normal
				local rayParams = RaycastParams.new()
				rayParams.FilterDescendantsInstances = {char}
				rayParams.FilterType = Enum.RaycastFilterType.Blacklist
				local ray = workspace:Raycast(root.Position, -Vector3.yAxis * 3, rayParams)
				local normal = ray and ray.Normal or Vector3.new(0, 1, 0)

				local sound = Instance.new("Sound")
				sound.SoundId = "rbxassetid://7158347304"
				sound.Volume = 0.75
				sound.PlayOnRemove = true
				sound.Parent = root
				sound:Destroy()

				-- Slow down
				root.AssemblyLinearVelocity = velocity * 0.15

				-- Explosion + Rocks
				local part = hit:IsA("BasePart") and hit or hit:FindFirstAncestorWhichIsA("BasePart")
				if part then
					require(game.ReplicatedStorage.Modules.RocksModule).Ground(
						root.Position + Vector3.new(0, 3, 0),
						3,
						Vector3.new(1, 1, 1),
						{char},
						6,
						false,
						0.75
					)

					require(game.ReplicatedStorage.Modules.ShatterModule).Explosion(
						CFrame.new(root.Position),
						6,
						0.6,
						1,
						false
					)
				end

				-- Restore
				task.delay(1.5, function()
					if trigger then
						trigger.Value = false
					else
						char:SetAttribute("Ragdolled", false)
					end
				end)
			end)
		end)

	end
	-- Only apply Small stunt if not Big or not wall-related
	if options.StuntType == "Small" and root then
		StuntModule.Stunt(char, "Small", nil, options.StuntTime or 0.25)
	end


	if root then
		local hitFolder = game:GetService("ReplicatedStorage"):WaitForChild("VFX"):WaitForChild("Hit")

		for _, vfx in ipairs(hitFolder:GetChildren()) do
			if vfx:IsA("ParticleEmitter") or vfx:IsA("Folder") then
				local attach = Instance.new("Attachment")
				attach.Parent = root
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

				Debris:AddItem(attach, 1)
			end
		end

		local sound = Instance.new("Sound")
		sound.SoundId = "rbxassetid://8595975458"
		sound.Volume = 0.3
		sound.PlayOnRemove = true
		sound.Parent = root
		sound:Destroy()
	end
end

local function runDynamicHitbox(options)
	local creator = options.Creator
	if not creator or not creator.Character then return end

	local attackerRoot = creator.Character:FindFirstChild("HumanoidRootPart")
	if not attackerRoot then return end

	local size = options.Size
	local duration = options.Duration
	local hitTargets = {}
	local visualPart

	local uniqueKey = tostring(creator.UserId) .. "_DynamicHitbox"
	if activeVisuals[uniqueKey] then
		activeVisuals[uniqueKey]:Destroy()
	end

	visualPart = Instance.new("Part")
	visualPart.Name = "DynamicHitbox"
	visualPart.Anchored = true
	visualPart.CanCollide = false
	visualPart.Size = size
	visualPart.Transparency = options.Visual and 0.5 or 1
	visualPart.BrickColor = BrickColor.new("Bright red")
	visualPart.Material = Enum.Material.ForceField
	visualPart.Parent = workspace
	activeVisuals[uniqueKey] = visualPart
	Debris:AddItem(visualPart, duration + 0.1)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {creator.Character}

	local startTime = tick()
	local steppedConn

	-- Calculate the local offset of the hitbox relative to the attacker's HRP
	-- This is done once, using the attackerRoot's CFrame at the moment of spawning.
	local initialAttackerRootCF = attackerRoot.CFrame
	local optionsCF = options.CFrame 
	if not optionsCF then
		warn("HitboxModule: Dynamic hitbox spawned without options.CFrame. Defaulting to forward offset.")
		-- Fallback to a simple forward offset if options.CFrame is not provided
        -- This ensures the code doesn't error but might not be the desired behavior if options.CFrame is expected.
		optionsCF = initialAttackerRootCF * CFrame.new(0, 0, -size.Z / 2) 
	end
	local localOffsetFromAttacker = initialAttackerRootCF:ToObjectSpace(optionsCF)

	steppedConn = RunService.Stepped:Connect(function(time, dt)
		if not visualPart or not visualPart.Parent then
			steppedConn:Disconnect()
			return
		end
        
        -- Ensure attackerRoot is still valid before using its CFrame
		if not attackerRoot or not attackerRoot.Parent then
			steppedConn:Disconnect()
			if visualPart and visualPart.Parent then visualPart:Destroy() end -- Clean up visual part
			return
		end

		if tick() - startTime > duration then
			steppedConn:Disconnect()
			return
		end

		-- Calculate the current world CFrame of the hitbox
		-- by applying the localOffsetFromAttacker to the attackerRoot's current CFrame
		local currentAttackerCF = attackerRoot.CFrame
		local cframe = currentAttackerCF * localOffsetFromAttacker
		
		visualPart.CFrame = cframe

		local parts = workspace:GetPartBoundsInBox(cframe, size, params)
		for _, part in ipairs(parts) do
			local char = part:FindFirstAncestorOfClass("Model")
			local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local player = Players:GetPlayerFromCharacter(char)

			if humanoid and root then
				HitboxModule._ProcessHit(char, root, humanoid, player, options, hitTargets)
			end
		end
	end)
end



function HitboxModule.SpawnHitbox(options)
	assert(options and typeof(options) == "table", "❌ Invalid hitbox options")

	if options.FrameType == "Dynamic" then
		runDynamicHitbox(options)
		return
	end

	local creator = options.Creator
	if not creator then
		warn("❌ Creator missing")
		return
	end

	local cframe = options.CFrame
	local size = options.Size or Vector3.new(5, 5, 5)
	local damage = options.Damage or 10
	local duration = options.Duration or 0.2

	if options.Visual then
		local visPart = Instance.new("Part")
		visPart.Size = size
		visPart.CFrame = cframe
		visPart.Anchored = true
		visPart.CanCollide = false
		visPart.Transparency = 0.5
		visPart.BrickColor = BrickColor.new("Bright red")
		visPart.Material = Enum.Material.ForceField
		visPart.Name = "DebugHitbox"
		visPart.Parent = workspace
		Debris:AddItem(visPart, duration)
	end

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {creator:IsA("Player") and creator.Character or creator}

	local parts = workspace:GetPartBoundsInBox(cframe, size, params)
	local hitTargets = {}

	for _, part in ipairs(parts) do
		local char = part:FindFirstAncestorOfClass("Model")
		local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local player = Players:GetPlayerFromCharacter(char)

		if humanoid and root then
			HitboxModule._ProcessHit(char, root, humanoid, player, options, hitTargets)
		end
	end
end

return HitboxModule

