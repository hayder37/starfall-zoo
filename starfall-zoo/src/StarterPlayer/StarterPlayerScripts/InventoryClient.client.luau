--!strict
-- Inventario: los huevos y mascotas están en la mochila de Roblox (tecla ` o |).
-- Equipa uno y acércate a un pedestal de tu cúpula: pulsa E (o toca/haz clic en el pedestal)
-- para ponerlo. Sin nada equipado, en un pedestal ocupado puedes guardarlo en la mochila.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent

local prompts: { [BasePart]: ProximityPrompt } = {}

local function equipped(): Tool?
	local char = player.Character
	if not char then return nil end
	for _, t in char:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("ItemId") then
			return t
		end
	end
	return nil
end

local function myZoo(): Model?
	local zi = player:GetAttribute("ZooIndex")
	local zoos = workspace:FindFirstChild("Zoos")
	return zi and zoos and zoos:FindFirstChild("Zoo" .. tostring(zi)) :: Model?
end

local function inMyCorral(pos: Vector3): boolean
	local z = myZoo()
	local c = z and z:GetAttribute("Center")
	local r = z and z:GetAttribute("Radius")
	if typeof(c) ~= "Vector3" or typeof(r) ~= "number" then return false end
	return Vector3.new(pos.X - c.X, 0, pos.Z - c.Z).Magnitude <= r + 4
end

local function myPadsFolder(): Folder?
	local zi = player:GetAttribute("ZooIndex")
	local zoos = workspace:FindFirstChild("Zoos")
	local z = zi and zoos and zoos:FindFirstChild("Zoo" .. tostring(zi))
	return z and z:FindFirstChild("Pads") :: Folder?
end

local function refreshPrompt(pad: BasePart, prompt: ProximityPrompt)
	local tool = equipped()
	local occupied = pad:GetAttribute("Occupied") == true
	local occName = (pad:GetAttribute("ItemName") :: string?) or ""
	if pad:GetAttribute("Ready") == true then
		-- huevo listo: la E lo ABRE (antes lo guardaba en la mochila)
		prompt.Enabled = true
		prompt.ActionText = "¡Abrir huevo!"
		prompt.ObjectText = occName
		prompt.HoldDuration = 0.15
		prompt.MaxActivationDistance = 12
		return
	end
	prompt.MaxActivationDistance = 6
	if tool then
		prompt.HoldDuration = 0.15
		prompt.Enabled = true
		prompt.ActionText = if occupied then "Cambiar" else "Poner aquí"
		prompt.ObjectText = tool.Name
	elseif occupied then
		prompt.Enabled = true
		prompt.HoldDuration = 0.8 -- mantener un poco: así no se guarda sin querer
		prompt.ActionText = "Guardar en mochila"
		prompt.ObjectText = occName
	else
		prompt.Enabled = false
	end
end

local function refreshAll()
	for pad, prompt in prompts do
		if pad.Parent then
			refreshPrompt(pad, prompt)
		else
			prompts[pad] = nil
		end
	end
end

local function usePad(pad: BasePart)
	local slot = pad:GetAttribute("Slot")
	if typeof(slot) ~= "number" then return end
	if pad:GetAttribute("Ready") == true then
		local id = pad:GetAttribute("ItemId")
		actionRemote:FireServer({ a = "open", id = if typeof(id) == "string" and id ~= "" then id else nil })
		return
	end
	local tool = equipped()
	if tool then
		actionRemote:FireServer({ a = "slotSet", slot = slot, id = tool:GetAttribute("ItemId") })
	elseif pad:GetAttribute("Occupied") then
		actionRemote:FireServer({ a = "slotSet", slot = slot })
	end
end

local function addPad(pad: Instance)
	if not pad:IsA("BasePart") or pad.Name ~= "Pad" or prompts[pad] then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PadPrompt"
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0.15
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.UIOffset = Vector2.new(0, 30)
	prompt.Parent = pad
	prompts[pad] = prompt
	refreshPrompt(pad, prompt)
	prompt.Triggered:Connect(function()
		usePad(pad)
	end)
	pad:GetAttributeChangedSignal("Occupied"):Connect(function()
		refreshPrompt(pad, prompt)
	end)
	pad:GetAttributeChangedSignal("Ready"):Connect(function()
		refreshPrompt(pad, prompt)
	end)
end

local watched: Folder? = nil
local function watch()
	local folder = myPadsFolder()
	if not folder or folder == watched then return end
	watched = folder
	for _, c in folder:GetChildren() do
		addPad(c)
	end
	folder.ChildAdded:Connect(function(c)
		task.defer(addPad, c)
	end)
end
player:GetAttributeChangedSignal("ZooIndex"):Connect(watch)
task.spawn(function()
	while not watched do
		watch()
		task.wait(1)
	end
end)

-- clic o toque sobre un pedestal con un huevo/mascota equipado
local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or not tool:GetAttribute("ItemId") then return end
	tool.Activated:Connect(function()
		-- mascota equipada: se suelta en el corral si estás dentro
		if tool:GetAttribute("ItemKind") == "pet" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and inMyCorral(root.Position) then
				actionRemote:FireServer({ a = "place", id = tool:GetAttribute("ItemId") })
			else
				local pg = player:FindFirstChild("PlayerGui")
				local hint = pg and pg:FindFirstChild("HudHint") :: BindableEvent?
				if hint then hint:Fire("Ve a tu corral para soltar la mascota") end
			end
			return
		end
		local mouse = player:GetMouse()
		local target = mouse.Target
		local folder = myPadsFolder()
		if not folder then return end
		local hit = mouse.Hit.Position
		local best: BasePart? = nil
		local bestD = 7
		for _, pad in folder:GetChildren() do
			if pad:IsA("BasePart") and pad.Name == "Pad" then
				local d = if target == pad then 0 else Vector3.new(pad.Position.X - hit.X, 0, pad.Position.Z - hit.Z).Magnitude
				if d < bestD then
					best, bestD = pad, d
				end
			end
		end
		if best then
			usePad(best)
		end
	end)
	tool.Equipped:Connect(refreshAll)
	tool.Unequipped:Connect(refreshAll)
end
local function hookContainer(c: Instance)
	for _, t in c:GetChildren() do
		hookTool(t)
	end
	c.ChildAdded:Connect(function(t)
		hookTool(t)
		refreshAll()
	end)
	c.ChildRemoved:Connect(refreshAll)
end
local hooked: { [Instance]: boolean } = {}
local function onCharacter(char: Model)
	hookContainer(char)
	local bp = player:WaitForChild("Backpack")
	if not hooked[bp] then
		hooked[bp] = true
		hookContainer(bp)
	end
	refreshAll()
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

-- tocar una mascota de tu corral (E) para guardarla en la mochila
local petPrompts: { [Model]: boolean } = {}
local function addPetPrompt(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Egg") or m:GetAttribute("DevLoop") or petPrompts[m] then return end
	local body = m:FindFirstChild("Body") :: BasePart?
	if not body then return end
	petPrompts[m] = true
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "PetPrompt"
	pr.ActionText = "Guardar en mochila"
	pr.ObjectText = ""
	pr.MaxActivationDistance = 7
	pr.RequiresLineOfSight = false
	pr.HoldDuration = 0.3
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.Parent = body
	pr.Triggered:Connect(function()
		actionRemote:FireServer({ a = "store", id = m.Name })
	end)
	m.AncestryChanged:Connect(function()
		if not m.Parent then petPrompts[m] = nil end
	end)
end
task.spawn(function()
	local hooked: Folder? = nil
	while true do
		local z = myZoo()
		local pets = z and z:FindFirstChild("Pets") :: Folder?
		if pets and pets ~= hooked then
			hooked = pets
			for _, m in pets:GetChildren() do addPetPrompt(m) end
			pets.ChildAdded:Connect(function(m) task.defer(addPetPrompt, m) end)
		end
		task.wait(1)
	end
end)

-- tienda de huevos y armería: abrir el panel
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	-- Tienda Estelar (Robux) y Pase Estelar de la plaza
	if prompt.Name == "RobuxShopPrompt" or prompt.Name == "SeasonPrompt" then
		local pg = player:WaitForChild("PlayerGui")
		local ex = pg:FindFirstChild("ExtrasOpen") :: BindableEvent?
		if ex then
			if prompt.Name == "RobuxShopPrompt" then player:SetAttribute("ShopTab", "top") end
			ex:Fire(if prompt.Name == "RobuxShopPrompt" then "passes" else "season")
		end
		return
	end
	local panel = if prompt.Name == "MarketPrompt" then "market" elseif prompt.Name == "ArmoryPrompt" then "armory" else nil
	if panel then
		local pg = player:WaitForChild("PlayerGui")
		local open = pg:FindFirstChild("HudOpen") :: BindableEvent?
		if open then
			open:Fire(panel)
		end
	end
end)
