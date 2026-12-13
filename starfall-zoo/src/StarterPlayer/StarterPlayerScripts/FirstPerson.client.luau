--!strict
-- Primera persona: el Rompeestrellas se ve en pantalla (abajo a la derecha) con balanceo al
-- moverse, inercia al girar la cámara y retroceso al disparar. Mira en el centro.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local shotFx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShotFx") :: RemoteEvent
local TOOL = "Rompeestrellas"

local BASE_OFFSET = CFrame.new(1.35, -1.35, -3.6)

local vm: Model? = nil
local vmParts: { BasePart } = {}
local vmRel: { CFrame } = {}
local sourceTool: Tool? = nil
local recoil = 0
local swayX, swayY = 0, 0
local lastLook = camera.CFrame.LookVector
local walkT = 0

-- ===== Mira =====
local gui = Instance.new("ScreenGui")
gui.Name = "Crosshair"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local ring = Instance.new("Frame")
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.fromOffset(26, 26)
ring.BackgroundTransparency = 1
ring.Parent = gui
local rc = Instance.new("UICorner")
rc.CornerRadius = UDim.new(1, 0)
rc.Parent = ring
local rs = Instance.new("UIStroke")
rs.Thickness = 2
rs.Color = Color3.new(1, 1, 1)
rs.Transparency = 0.35
rs.Parent = ring
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(4, 4)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.Parent = ring
local dc = Instance.new("UICorner")
dc.CornerRadius = UDim.new(1, 0)
dc.Parent = dot
local ringScale = Instance.new("UIScale")
ringScale.Parent = ring

local function targetHighlight(): Highlight?
	for _, c in player.PlayerGui:GetChildren() do
		if c:IsA("Highlight") then
			return c
		end
	end
	return nil
end

-- ===== Arma en pantalla =====
local function destroyVm()
	if vm then
		vm:Destroy()
	end
	vm = nil
	vmParts, vmRel = {}, {}
	sourceTool = nil
end

local function buildVm(tool: Tool)
	destroyVm()
	local handle = tool:FindFirstChild("Handle") :: BasePart?
	if not handle then
		return
	end
	local model = Instance.new("Model")
	model.Name = "ViewModel"
	for _, p in tool:GetDescendants() do
		if p:IsA("BasePart") then
			local c = p:Clone()
			for _, w in c:GetChildren() do
				if w:IsA("WeldConstraint") or w:IsA("Weld") or w:IsA("Motor6D") or w:IsA("TouchTransmitter") then
					w:Destroy()
				end
			end
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.CastShadow = false
			c.Massless = true
			c.Parent = model
			table.insert(vmParts, c)
			table.insert(vmRel, handle.CFrame:ToObjectSpace(p.CFrame))
		end
	end
	model.Parent = camera
	vm = model
	sourceTool = tool
	player:GetMouse().TargetFilter = model
end

shotFx.OnClientEvent:Connect(function(shooter: Player)
	if shooter == player then
		recoil = math.min(1.5, recoil + 1)
		ringScale.Scale = 1.35
	end
end)

RunService:BindToRenderStep("ViewModel", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local character = player.Character
	local tool = character and character:FindFirstChild(TOOL) :: Tool?
	local firstPerson = (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5
	local active = tool ~= nil and camera.CameraType == Enum.CameraType.Custom and firstPerson

	ring.Visible = camera.CameraType == Enum.CameraType.Custom
	local hl = targetHighlight()
	local locked = hl ~= nil and hl.Adornee ~= nil
	rs.Color = if locked then Color3.fromRGB(90, 230, 255) else Color3.new(1, 1, 1)
	dot.BackgroundColor3 = rs.Color
	ringScale.Scale += (1 - ringScale.Scale) * math.min(1, dt * 12)

	if not active then
		-- fuera de primera persona: quitar la copia en pantalla y volver a mostrar el arma real
		if vm then
			destroyVm()
		end
		if tool then
			for _, p in (tool :: Tool):GetDescendants() do
				if p:IsA("BasePart") and p.LocalTransparencyModifier ~= 0 then
					p.LocalTransparencyModifier = 0
				end
			end
		end
		return
	end
	if sourceTool ~= tool or not vm or not vm.Parent then
		buildVm(tool :: Tool)
	end
	-- ocultar el arma "real" que va en la mano del personaje
	for _, p in (tool :: Tool):GetDescendants() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1
		end
	end

	-- inercia al girar la cámara
	local look = camera.CFrame.LookVector
	local delta = camera.CFrame:VectorToObjectSpace(lastLook)
	lastLook = look
	swayX += (math.clamp(delta.X * 6, -0.25, 0.25) - swayX) * math.min(1, dt * 10)
	swayY += (math.clamp(delta.Y * 6, -0.25, 0.25) - swayY) * math.min(1, dt * 10)

	-- balanceo al caminar
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air
	if moving then
		walkT += dt * 9
	end
	local bobAmt = if moving then 1 else 0
	local bob = CFrame.new(math.sin(walkT) * 0.06 * bobAmt, -math.abs(math.cos(walkT)) * 0.07 * bobAmt, 0)

	recoil = math.max(0, recoil - dt * 7)
	local r = recoil
	local kick = CFrame.new(0, 0.03 * r, 0.22 * r) * CFrame.Angles(math.rad(6) * r, 0, math.rad(-2) * r)
	local idle = CFrame.new(0, math.sin(os.clock() * 1.6) * 0.015, 0)
	local sway = CFrame.Angles(swayY * 0.6, swayX * 0.8, swayX * 0.4)

	local handleCF = camera.CFrame * BASE_OFFSET * bob * idle * sway * kick
	local cfs = table.create(#vmParts)
	for i, rel in vmRel do
		cfs[i] = handleCF * rel
		vmParts[i].LocalTransparencyModifier = 0
	end
	workspace:BulkMoveTo(vmParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end)

player.CharacterRemoving:Connect(destroyVm)
