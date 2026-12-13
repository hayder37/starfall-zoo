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
	if tool then
		prompt.Enabled = true
		prompt.ActionText = if occupied then "Cambiar" else "Poner aquí"
		prompt.ObjectText = tool.Name
	elseif occupied then
		prompt.Enabled = true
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

-- mercado: abrir el panel
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
	if prompt.Name == "MarketPrompt" then
		local pg = player:WaitForChild("PlayerGui")
		local open = pg:FindFirstChild("HudOpen") :: BindableEvent?
		if open then
			open:Fire("market")
		end
	end
end)
