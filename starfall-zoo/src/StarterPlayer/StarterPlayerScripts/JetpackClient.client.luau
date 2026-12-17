--!strict
-- Movilidad espacial: gravedad baja (saltos lentos y altos) y doble salto con el propulsor de la
-- espalda. En el aire, saltar otra vez da un impulso hacia arriba y un poco hacia donde caminas.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local BOOST_UP = 42
local BOOST_FORWARD = 18

local function flames(char: Model)
	local suit = char:FindFirstChild("AstronautSuit")
	if not suit then return end
	for _, nz in suit:GetChildren() do
		local a = nz.Name == "Nozzle" and nz:FindFirstChild("Thrust")
		if a and a:IsA("Attachment") then
			local e = Instance.new("ParticleEmitter")
			e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(170, 110, 255))
			e.LightEmission = 1
			e.Size = NumberSequence.new(0.7, 0)
			e.Transparency = NumberSequence.new(0.1, 1)
			e.Speed = NumberRange.new(10, 16)
			e.Lifetime = NumberRange.new(0.25, 0.4)
			e.EmissionDirection = Enum.NormalId.Left
			e.SpreadAngle = Vector2.new(12, 12)
			e.Rate = 0
			e.Parent = a
			e:Emit(30)
			Debris:AddItem(e, 0.6)
		end
	end
end

local function setup(char: Model)
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	local root = char:WaitForChild("HumanoidRootPart") :: BasePart
	local used = false
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			used = false
		end
	end)
	local conn = UserInputService.JumpRequest:Connect(function()
		if used or hum.Health <= 0 then return end
		local state = hum:GetState()
		if state ~= Enum.HumanoidStateType.Freefall and state ~= Enum.HumanoidStateType.Jumping then return end
		-- solo una vez por salto y después de despegar un poco
		if root.AssemblyLinearVelocity.Y > 20 then return end
		used = true
		local v = root.AssemblyLinearVelocity
		local move = hum.MoveDirection
		root.AssemblyLinearVelocity = Vector3.new(v.X + move.X * BOOST_FORWARD, BOOST_UP, v.Z + move.Z * BOOST_FORWARD)
		flames(char)
	end)
	char.AncestryChanged:Connect(function()
		if not char.Parent then conn:Disconnect() end
	end)
end

player.CharacterAdded:Connect(setup)
if player.Character then
	task.spawn(setup, player.Character)
end
