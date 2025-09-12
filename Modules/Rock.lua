local TS = game:GetService("TweenService")
local RockType = {}
RockType.__index = RockType

local RockModel = script:WaitForChild("Rock")

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
function GetRandomRotation()
	local r = math.random
	return Vector3.new(r(-360,360),r(0,360),r(-360,360))
end

local DefaultDescription = {
	Color = RockModel.Color,
	Lifetime = 3,
	Size = RockModel.Size,
	Material = RockModel.Material,
	TweenTime = 0.3
}

function RockType.New(Info)
	local Object = {}
	for i,v in pairs(DefaultDescription) do
		Object[i] = Info[i] or v
	end

	Object.TextureList = Info.TextureList or nil

	local self = setmetatable(Object,RockType)
	return self
end



function RockType:MakeRock(Start : Vector3, End : Vector3)
	local NewRock = RockModel:Clone()
	NewRock.Parent = workspace.Effects

	NewRock.Size = self.Size
	NewRock.Color = self.Color
	NewRock.Position = Start
	NewRock.Orientation = GetRandomRotation()
	NewRock.Material = self.Material

	if self.TextureList and #self.TextureList > 0 then
		local FirstTexture = nil

		local ExistingNormals = {}
		local ExistingMeta = {
			__index = function()
				return FirstTexture
			end,
		}
		setmetatable(ExistingNormals,ExistingMeta)

		local AllNormals = {
			Enum.NormalId.Top,
			Enum.NormalId.Back,
			Enum.NormalId.Right,
			Enum.NormalId.Left,
			Enum.NormalId.Front,
			Enum.NormalId.Bottom
		}

		for i,v in pairs(self.TextureList) do
			if v:IsA("Texture") then
				if not FirstTexture then
					FirstTexture = v
				end

				ExistingNormals[v.Face] = v
			end
		end

		for i,v in pairs(AllNormals) do
			local TextureToClone = ExistingNormals[v]
			local ClonedTexture = TextureToClone:Clone()

			ClonedTexture.Parent = NewRock
			ClonedTexture.Face = v
		end
	end

	TweenService:Create(NewRock,TweenInfo.new(self.TweenTime or .5),{Position = End}):Play()

	task.delay(self.Lifetime,function()
		TweenService:Create(NewRock,TweenInfo.new(.35),{Position = End - Vector3.new(0,NewRock.Size.Y/2,0)}):Play()
		Debris:AddItem(NewRock,.35)
	end)
end

function RockType:Line(Start : CFrame, Amount : number, DistanceBetweenRocks : number, DistanceFromCenter : number, OffsetTime : number, ...)
	local function RoundToWhole(n)
		return math.floor(n)+.5
	end

	local MainCFrame = Start
	local PrimaryLook = MainCFrame.LookVector
	local PrimaryRight = MainCFrame.RightVector

	for i = 0,RoundToWhole(Amount/2) do
		local CurrentPosition = (MainCFrame + PrimaryLook * (i * DistanceBetweenRocks)).Position
		self:MakeRock(CurrentPosition,CurrentPosition + PrimaryRight * DistanceFromCenter)
		self:MakeRock(CurrentPosition,CurrentPosition + -PrimaryRight * DistanceFromCenter)
		task.wait(OffsetTime or .07)
	end
end

function RockType:newRock(CF,BaseSize,RemoveTime)
	local Params = RaycastParams.new()
	Params.FilterType = Enum.RaycastFilterType.Whitelist
	Params.FilterDescendantsInstances = {workspace}
	local Raye = workspace:Raycast(CF.Position,Vector3.new(0,-10+(-BaseSize*2),0),Params)
	if Raye and Raye.Instance then 
		local Position = Raye.Position
		local startpos = Position-Vector3.new(0,BaseSize,0)
		local Part = Instance.new("Part",workspace.Effects)
		Part.Name = "newRock"
		Part.Anchored = true
		Part.CanCollide = false
		Part.Size = Vector3.new(BaseSize,BaseSize,BaseSize*1.2)
		Part.CFrame = CF * CFrame.new(0,-BaseSize,0) * CFrame.Angles(Random.new():NextNumber(0,2)*math.pi,0,Random.new():NextNumber(0,2)*math.pi)

		if Raye.Instance:IsA("BasePart") then 
			Part.Material = Raye.Instance.Material 
			Part.BrickColor = Raye.Instance.BrickColor
		end

		TS:Create(Part,TweenInfo.new(.1,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Position = Position}):Play()
		delay(Random.new():NextNumber(RemoveTime-.2,RemoveTime+.2),function()
			local x,y,z = Part.CFrame:ToOrientation()
			local increase = Random.new():NextInteger(6,14)/10
			local startpos = Position-Vector3.new(0,BaseSize*1.5,0)
			local CF = CFrame.new(startpos) * CFrame.Angles(x*increase,y*increase,z*increase)
			TS:Create(Part,TweenInfo.new(1,Enum.EasingStyle.Cubic,Enum.EasingDirection.In),{CFrame = CF}):Play()
			game.Debris:AddItem(Part,1)
		end)	
	end
end

function RockType:flyRock(CF,BaseSize,Min,Max)
	local Params = RaycastParams.new()
	Params.FilterType = Enum.RaycastFilterType.Whitelist
	Params.FilterDescendantsInstances = {workspace}
	local Raye = workspace:Raycast(CF.Position,Vector3.new(0,-10+(-BaseSize*2),0),Params)
	if Raye and Raye.Instance then 
		local Position = Raye.Position
		local startpos = Position-Vector3.new(0,BaseSize,0)
		local Part = Instance.new("Part",workspace.Effects)
		Part.Name = "newRock"
		Part.Anchored = false
		Part.CanCollide = false
		Part.Size = Vector3.new(BaseSize,BaseSize,BaseSize)
		Part.CFrame = CF * CFrame.new(0,-BaseSize,0) * CFrame.Angles(Random.new():NextNumber(0,2)*math.pi,0,Random.new():NextNumber(0,2)*math.pi)
		Part.Velocity = (CF * CFrame.Angles(0,math.rad(Random.new():NextInteger(0,360)),0) * CFrame.Angles(math.rad(Random.new():NextNumber(70,80)),0,0) ).LookVector * Random.new():NextInteger(Min,Max)

		game.Debris:AddItem(Part,5)

		if Raye.Instance:IsA("BasePart") then 
			Part.Material = Raye.Instance.Material 
			Part.BrickColor = Raye.Instance.BrickColor
		end

		local Sound = script.Crumble:Clone()
		Sound.Parent = Part 
		Sound:Play()
	end
end

function RockType:rockCircle(CFR,Radius,Parts,Size,Reverse,Bonus1,Bonus2)
	for i = 0,360,360/Parts+8 do 
		local Params = RaycastParams.new()
		Params.FilterType = Enum.RaycastFilterType.Whitelist
		Params.FilterDescendantsInstances = {workspace}
		local Raye = workspace:Raycast(CFR.Position+Vector3.new(0,0,0),Vector3.new(0,-10,0),Params)
		if Raye and Raye.Instance then 
			local function newrock(Angle)
				local increment = (360/Parts)
				local CF = CFrame.new(Raye.Position,Raye.Position+CFR.LookVector*2)
				local nRadius = Random.new():NextNumber(.85,1.15)*Radius

				local newCF = CF * CFrame.Angles(0,math.rad(Angle),0) * CFrame.new(0,0,nRadius) - Vector3.new(0,Random.new():NextNumber(0,.5),0)
				local nextCF = CF * CFrame.Angles(0,math.rad(Angle+increment),0) * CFrame.new(0,0,nRadius)
				local Dist = (newCF.Position-nextCF.Position).Magnitude

				local RandAngle = Random.new():NextNumber(-25,-15)
				if Reverse then 
					RandAngle = Random.new():NextNumber(-25,-15)
				end
				local RandSize = Random.new():NextNumber(.7,1.1)

				local StartCF = newCF * CFrame.Angles(math.rad(RandAngle),0,0)
				local EndCF = newCF * CFrame.new(0,-5,0)

				local Part = Instance.new("Part",workspace.Effects)
				--Part.Size = Vector3.new(Size.X * 1.3, Size.Y/1.4, Size.Z * 1.3) + Vector3.new(Dist*RandSize,2,Random.new():NextNumber(2,3))
				Part.CFrame = StartCF
				Part.Anchored = true 
				Part.CanCollide = false

				delay(Random.new():NextNumber(1.5,3),function()
					game:GetService("TweenService"):Create(Part,TweenInfo.new(1.8,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{CFrame = EndCF}):Play()
					game.Debris:AddItem(Part,2)
				end)

				for _, v in pairs(Raye.Instance:GetChildren()) do
					if v:IsA("Texture") then
						v:Clone().Parent = Part
					end
				end

				if Raye.Instance:IsA("BasePart") then 
					Part.Material = Raye.Instance.Material 
					Part.BrickColor = Raye.Instance.BrickColor
				end
			end
			newrock(i)
			if Bonus1 == true then
				newrock(i+5)
			elseif Bonus2 == true then
				newrock(i-5)
			else
			end
		end
	end
end

function RockType:createFlyLine(CF,StartSize,Length,Step,Multiplier,Min,Max)
	if not Multiplier then 
		Multiplier = 1.2
	end
	coroutine.wrap(function()
		local Size = StartSize
		for i = 0,Length,Step do 
			RockType:flyRock(CF * CFrame.new(0,0,-i),Size,Min,Max)
			Size += Multiplier
			task.wait()
			--game:GetService("RunService").RenderStepped:Wait()
		end
	end)()
end

function RockType:createLine(CF,StartSize,Length,Step,Multiplier)
	if not Multiplier then 
		Multiplier = 1.2
	end
	local Time = 1
	coroutine.wrap(function()
		local Size = StartSize
		local count = Length/Step
		local TimePer = 1/count
		local currentcount = 0
		for i = 0,Length,Step do
			if currentcount >= .1 then
				currentcount = 0
				game:GetService("RunService").RenderStepped:Wait()
			end
			currentcount += TimePer
			RockType:newRock(CF * CFrame.new(0,0,-i),Size,3)
			Size += Multiplier
			--game:GetService("RunService").RenderStepped:Wait()
		end
	end)()
end

return RockType
