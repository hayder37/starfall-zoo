--!strict
-- Rompeestrellas: mantén clic (o toca) para disparar al meteorito al que apuntas.
-- Si no apuntas exacto, elige el meteorito al alcance más cercano hacia donde miras.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local tool = script.Parent :: Tool
local player = Players.LocalPlayer
local mouse = player:GetMouse()
local camera = workspace.CurrentCamera
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local shoot = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shoot") :: RemoteEvent
local meteorFolder = workspace:WaitForChild("Meteors")

local firing = false
local lastShot = 0

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.fromRGB(90, 230, 255)
highlight.OutlineTransparency = 0
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Parent = player:WaitForChild("PlayerGui")

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function meteorFrom(part: Instance?): Model?
	local node = part
	while node and node.Parent ~= meteorFolder do
		node = node.Parent
	end
	if node and node:IsA("Model") then
		return node
	end
	return nil
end

local function usable(m: Model, root: BasePart): boolean
	local core = m.PrimaryPart
	if not core or m:GetAttribute("Landed") ~= true or m:GetAttribute("Broken") == true then
		return false
	end
	local ownerId = m:GetAttribute("OwnerId")
	if ownerId ~= nil and ownerId ~= player.UserId and m:GetAttribute("Giant") ~= true then
		return false
	end
	local size = (m:GetAttribute("Size") :: number?) or 10
	return (core.Position - root.Position).Magnitude <= ((player:GetAttribute("Range") :: number?) or Config.TOOL_RANGE) + size / 2
end

local function pickTarget(): Model?
	local root = rootPart()
	if not root then
		return nil
	end
	local direct = meteorFrom(mouse.Target)
	if direct and usable(direct, root) then
		return direct
	end
	local look = camera.CFrame.LookVector
	local best: Model? = nil
	local bestScore = -math.huge
	for _, m in meteorFolder:GetChildren() do
		if m:IsA("Model") and usable(m, root) then
			local to = (m.PrimaryPart :: BasePart).Position - root.Position
			local dot = look:Dot(to.Unit)
			if dot > 0.3 then
				local score = dot - to.Magnitude / 200
				if score > bestScore then
					best = m
					bestScore = score
				end
			end
		end
	end
	return best
end

tool.Activated:Connect(function()
	firing = true
end)
tool.Deactivated:Connect(function()
	firing = false
end)
tool.Unequipped:Connect(function()
	firing = false
	highlight.Adornee = nil
end)

RunService.RenderStepped:Connect(function()
	if tool.Parent ~= player.Character then
		highlight.Adornee = nil
		return
	end
	local target = pickTarget()
	highlight.Adornee = target
	if firing and target and os.clock() - lastShot >= ((player:GetAttribute("Cooldown") :: number?) or Config.FIRE_COOLDOWN) then
		lastShot = os.clock()
		shoot:FireServer(target)
	end
end)
