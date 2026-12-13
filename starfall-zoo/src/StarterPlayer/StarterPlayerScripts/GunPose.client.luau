--!strict
-- Pose de arma con las dos manos para todos los jugadores con el Rompeestrellas:
-- brazo derecho apuntando, mano izquierda sosteniendo el cañón, el arma sigue hacia donde mira
-- la cámara (solo el propio jugador), balanceo al caminar y retroceso al disparar.
-- Se aplica después de las animaciones (PreSimulation), así que las piernas siguen caminando normal.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local TOOL = "Rompeestrellas"
local rad = math.rad

type Rig = { rs: Motor6D, re: Motor6D, ls: Motor6D, le: Motor6D, neck: Motor6D?, hum: Humanoid, root: BasePart, walk: number, recoil: number, blend: number }
local rigs: { [Model]: Rig } = {}

local function getRig(char: Model): Rig?
	local r = rigs[char]
	if r and r.rs.Parent then
		return r
	end
	local function m(part: string, name: string): Motor6D?
		local p = char:FindFirstChild(part)
		return p and p:FindFirstChild(name) :: Motor6D?
	end
	local rs, re, ls, le = m("RightUpperArm", "RightShoulder"), m("RightLowerArm", "RightElbow"), m("LeftUpperArm", "LeftShoulder"), m("LeftLowerArm", "LeftElbow")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (rs and re and ls and le and hum and root) then
		return nil
	end
	r = { rs = rs, re = re, ls = ls, le = le, neck = m("Head", "Neck"), hum = hum, root = root, walk = 0, recoil = 0, blend = 0 }
	rigs[char] = r
	char.AncestryChanged:Connect(function()
		if not char.Parent then
			rigs[char] = nil
		end
	end)
	return r
end

-- retroceso al disparar (lo ve todo el servidor)
local shotFx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShotFx") :: RemoteEvent
shotFx.OnClientEvent:Connect(function(shooter: Player)
	local char = shooter.Character
	local r = char and getRig(char)
	if r then
		r.recoil = math.min(1.4, r.recoil + 1)
	end
end)

local function poseFor(char: Model, r: Rig, dt: number)
	local holding = char:FindFirstChild(TOOL) ~= nil and r.hum.Health > 0
	r.blend += ((if holding then 1 else 0) - r.blend) * math.min(1, dt * 12)
	if r.blend < 0.01 then
		return
	end
	local pitch = 0
	if char == player.Character then
		pitch = math.clamp(math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)), -0.9, 0.9)
		-- en tercera persona la cámara mira desde arriba: apuntar un poco más alto
		pitch = pitch * 0.8 + 0.12
	end
	local speed = (r.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local moving = speed > 1 and r.hum.FloorMaterial ~= Enum.Material.Air
	if moving then
		r.walk += dt * math.clamp(speed, 6, 30) * 0.55
	end
	local bob = if moving then math.sin(r.walk) * 0.06 else math.sin(os.clock() * 1.7) * 0.015
	local sway = if moving then math.cos(r.walk) * 0.05 else 0
	r.recoil = math.max(0, r.recoil - dt * 8)
	local kick = r.recoil * 0.28
	local b = r.blend
	local function mix(motor: Motor6D, target: CFrame)
		motor.Transform = if b >= 0.999 then target else motor.Transform:Lerp(target, b)
	end
	-- brazo derecho: empuña y apunta
	mix(r.rs, CFrame.Angles(0, rad(14) + sway, 0) * CFrame.Angles(rad(84) + pitch + bob + kick, 0, 0))
	mix(r.re, CFrame.Angles(rad(14) - kick * 0.5, 0, 0))
	-- brazo izquierdo: cruza hacia el cañón para sostenerlo
	mix(r.ls, CFrame.Angles(0, rad(-38) + sway, 0) * CFrame.Angles(rad(82) + pitch + bob + kick, 0, rad(4)))
	mix(r.le, CFrame.Angles(rad(22), 0, 0))
	if r.neck then
		mix(r.neck, CFrame.Angles(pitch * 0.45, 0, 0))
	end
end

RunService.PreSimulation:Connect(function(dt)
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		if char then
			local r = getRig(char)
			if r then
				poseFor(char, r, dt)
			end
		end
	end
end)
