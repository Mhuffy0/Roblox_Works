--[[
		Module made by: Maplestorm (@Maplestorm_0) | Discord: maplestorm


]]

local RockModule = {}

local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")
local ObjectCache = require(rs.Modules.ObjectCache)

local cache = ObjectCache.new(script.RockDebris, 100, workspace.Cache)

function RockModule.Punch(origin:Vector3, direction:Vector3, raycastDirection:Vector3, angle:number, lines:number, distance:number, startsize:number, endsize:number, numrocks:number, lifetime:number, startdist:number, popuptime:number, retracttime:number)
	local rayparams = RaycastParams.new()
	rayparams.FilterType = Enum.RaycastFilterType.Include
	rayparams.FilterDescendantsInstances = {workspace.Map} -- Folder .Map if u want na
	
	local result = workspace:Raycast(origin, raycastDirection, rayparams)
	
	if result then
		local normal = result.Normal
		local startCF = CFrame.new(result.Position, result.Position + direction)
		startCF = startCF:ToWorldSpace(CFrame.Angles(0,math.rad(-angle/2),0))
		local rocksPerLine = numrocks/lines

		for i = 1, lines do
			local dir = startCF:ToWorldSpace(CFrame.Angles(0,math.rad(angle/(lines-1)*(i-1)),0))
			if lines == 1 then
				dir = startCF
			end
			--	local dir = CFrame.new(startCF.Position, startCF.Position+direction)
			local amount = rocksPerLine + math.round(math.random(rocksPerLine*1.5,rocksPerLine*1.5)/(rocksPerLine))
			task.spawn(function()
				for i = 1, amount do
					local size = startsize+(endsize-startsize)*(i/amount)
					local torigin = startCF+dir.LookVector*(1+(distance-1)*(i/amount))+dir.LookVector*startdist
					--print(dir.LookVector*i*(size/1.5))
					local result = workspace:Raycast(torigin.Position+Vector3.new(0,raycastDirection.Y/-2,0), raycastDirection, rayparams)
					if result then
						local rock = cache:GetPart()
						rock.Massless = true
						rock.Anchored = true
						rock.AssemblyLinearVelocity = Vector3.zero
						rock.Position = result.Position - Vector3.new(0,size/2,0)
						rock.Size = Vector3.new(size,size,size)
						rock.Smoke.Size = NumberSequence.new(size*math.random(3,6))
						rock.Parent = workspace.Debris
						if result.Instance and result.Instance:IsA("BasePart") then
							rock.Material = result.Material
							rock.Color = result.Instance.Color
						else
							rock.Material = Enum.Material.Rock
							rock.Color = Color3.new(0.4, 0.4, 0.4) -- fallback
						end

						rock.Rotation = Vector3.new(math.random(0,360),math.random(0,360),math.random(0,360))
						ts:Create(rock, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = result.Position}):Play()
						if (math.random(i, amount)/amount) >= 0.75 then
							rock.Smoke:Emit(1)
						end
						task.delay(0.21, function()
							rock.Position = result.Position
						end)
						task.delay(lifetime, function()
							retracttime = retracttime or 1
							local t = ts:Create(rock, TweenInfo.new(retracttime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = result.Position-Vector3.new(0,size,0)})
							t.Completed:Connect(function()
								cache:ReturnPart(rock)
							end)
							t:Play()
						end)
					end
					popuptime = popuptime or 0.1
					if popuptime ~= 0 then
						task.wait(popuptime/amount)
					end
				end
			end)
		end

	end
end

return RockModule
