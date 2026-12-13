-- Herramienta de edición (no corre en el juego): convierte un modelo generado por piezas
-- en un esqueleto para PetChoreo. Orienta el animal hacia -Z, nombra las piezas y calcula
-- cada articulación como el punto de la pieza más cercano al centro del cuerpo.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RigBuilder = {}

local function clean(name: string): string
	return (string.lower(name):gsub("[%[%]\"\\]", ""):gsub("_geom$", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function closestPoint(part: BasePart, target: Vector3): Vector3
	local localP = part.CFrame:PointToObjectSpace(target)
	local h = part.Size / 2
	local c = Vector3.new(math.clamp(localP.X, -h.X, h.X), math.clamp(localP.Y, -h.Y, h.Y), math.clamp(localP.Z, -h.Z, h.Z))
	return part.CFrame:PointToWorldSpace(c)
end

-- map: { ["nombre de pieza generada"] = "NombreHueso" }, debe incluir un "Body"
-- options.forwardBone: hueso que marca el frente (por defecto "Head")
-- options.centerJoints: huesos que giran sobre su propio centro (ej. un anillo)
function RigBuilder.build(tag: string, rarityId: string, map: { [string]: string }, options: { [string]: any }?)
	options = options or {}
	local src = CollectionService:GetTagged(tag)[1]
	assert(src, "no se encontró el modelo generado")

	local parts: { [string]: MeshPart } = {}
	for _, d in src:GetDescendants() do
		if d:IsA("MeshPart") then
			local key = clean(d.Parent and d.Parent.Name or d.Name)
			local bone = map[key]
			if not bone then
				key = clean(d.Name)
				bone = map[key]
			end
			if bone then
				parts[bone] = d
			end
		end
	end
	assert(parts.Body, "falta el cuerpo")

	-- Orientar: el frente (cabeza) hacia -Z
	local front = parts[options.forwardBone or "Head"]
	if front then
		local d = front.Position - parts.Body.Position
		local flat = Vector3.new(d.X, 0, d.Z)
		local yaw = math.atan2(-flat.X, -flat.Z) -- giro que lleva "flat" a -Z
		-- encajar al eje más cercano para no torcer el modelo
		yaw = math.round(yaw / (math.pi / 2)) * (math.pi / 2)
		local pivot = src:GetPivot()
		local center = parts.Body.Position
		local rot = CFrame.new(center) * CFrame.Angles(0, -yaw, 0) * CFrame.new(-center)
		for _, p in parts do
			p.CFrame = rot * p.CFrame
		end
	end

	local rig = Instance.new("Model")
	rig.Name = rarityId
	local minY = math.huge
	for _, p in parts do
		local _, size = p.CFrame, p.Size
		local corners = {}
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					table.insert(corners, p.CFrame:PointToWorldSpace(Vector3.new(sx, sy, sz) * size / 2))
				end
			end
		end
		for _, c in corners do
			minY = math.min(minY, c.Y)
		end
	end
	local body = parts.Body
	local root = CFrame.new(body.Position.X, minY, body.Position.Z)

	local centerJoints = options.centerJoints or {}
	local info = {}
	for name, p in parts do
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		local joint: Vector3
		if name == "Body" or table.find(centerJoints, name) then
			joint = p.Position
		else
			joint = closestPoint(p, body.Position)
		end
		p:SetAttribute("Joint", root:PointToObjectSpace(joint))
		p:SetAttribute("Rest", root:ToObjectSpace(p.CFrame))
		p:SetAttribute("RestSize", p.Size)
		p.Parent = rig
		table.insert(info, name)
	end
	rig.PrimaryPart = body
	local _, ext = rig:GetBoundingBox()
	local maxY = -math.huge
	for _, p in rig:GetChildren() do
		maxY = math.max(maxY, p.Position.Y + p.Size.Y / 2)
	end
	rig:SetAttribute("Height", maxY - minY)
	rig:SetAttribute("Span", math.max(ext.X, ext.Y, ext.Z))

	local rigs = ReplicatedStorage.Assets:FindFirstChild("PetRigs")
	local old = rigs:FindFirstChild(rarityId)
	if old then
		old:Destroy()
	end
	rig.Parent = rigs
	src:Destroy()
	return string.format("%s: %s | altura %.2f, tamaño %.2f", rarityId, table.concat(info, ","), maxY - minY, math.max(ext.X, ext.Y, ext.Z))
end

return RigBuilder
