--!strict
-- PRUEBA DE ANIMACIONES DEL CORRAL (solo el dueño del juego o en Studio)
-- Botón "Probar animales" arriba a la derecha, o en el chat:
--   /animal Cristaciervo     (o la clave: /animal Legendary_2)
--   /animal todos            (pone todos los de la lista, uno al lado del otro)
--   /animal quitar           (los quita)
-- La mascota aparece frente a ti y repite su movimiento especial sin parar, con su nombre encima.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer
if not (RunService:IsStudio() or player.UserId == game.CreatorId) then
	return
end
local Rarities = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarities"))
local action = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Action") :: RemoteEvent

local function spawnPet(key: string)
	action:FireServer({ a = "devPet", key = key })
end
local function clear()
	action:FireServer({ a = "devPetsClear" })
end

-- nombre o clave -> clave
local function findKey(q: string): string?
	q = q:lower():gsub("%s+", "")
	for _, r in Rarities.list do
		for _, e in Rarities.speciesList(r.id) do
			local info = e :: any
			if info.key:lower() == q or (info.creature or ""):lower():gsub("%s+", "") == q then
				return info.key
			end
		end
	end
	return nil
end

-- ===== Panel =====
local gui = Instance.new("ScreenGui")
gui.Name = "DevAnimals"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local toggle = Instance.new("TextButton")
toggle.AnchorPoint = Vector2.new(1, 0)
toggle.Position = UDim2.new(1, -200, 0, 80)
toggle.Size = UDim2.fromOffset(150, 34)
toggle.BackgroundColor3 = Color3.fromRGB(40, 110, 90)
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.Font = Enum.Font.GothamBold
toggle.TextSize = 14
toggle.Text = "Probar animales"
corner(toggle, 10)
toggle.Parent = gui

local box = Instance.new("ScrollingFrame")
box.AnchorPoint = Vector2.new(1, 0)
box.Position = UDim2.new(1, -200, 0, 120)
box.Size = UDim2.fromOffset(250, 440)
box.CanvasSize = UDim2.new()
box.AutomaticCanvasSize = Enum.AutomaticSize.Y
box.ScrollBarThickness = 6
box.BackgroundColor3 = Color3.fromRGB(24, 20, 48)
box.BorderSizePixel = 0
box.Visible = false
corner(box, 12)
box.Parent = gui
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingBottom = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 14)
pad.Parent = box
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 4)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = box

local order = 0
local function button(text: string, color: Color3, fn: () -> ())
	order += 1
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 28)
	b.BackgroundColor3 = Color3.fromRGB(40, 34, 70)
	b.TextColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.Text = text
	corner(b, 8)
	b.Parent = box
	b.Activated:Connect(fn)
end
button("✖ Quitar las de prueba", Color3.fromRGB(255, 130, 130), clear)
local all: { string } = {}
for _, r in Rarities.list do
	for _, e in Rarities.speciesList(r.id) do
		local info = e :: any
		table.insert(all, info.key)
		button((info.creature or info.key) .. "  (" .. r.name .. ")", r.color, function()
			spawnPet(info.key)
		end)
	end
end
toggle.Activated:Connect(function()
	box.Visible = not box.Visible
end)

-- ===== Comando de chat =====
local cmd = Instance.new("TextChatCommand")
cmd.Name = "AnimalCommand"
cmd.PrimaryAlias = "/animal"
cmd.SecondaryAlias = "/animales"
cmd.Parent = TextChatService
cmd.Triggered:Connect(function(_src, text: string)
	local arg = text:match("^%S+%s+(.+)$")
	if not arg then
		box.Visible = not box.Visible
		return
	end
	arg = arg:gsub("^%s+", ""):gsub("%s+$", "")
	local low = arg:lower()
	if low == "quitar" or low == "borrar" then
		clear()
	elseif low == "todos" then
		for _, k in all do
			spawnPet(k)
			task.wait(0.15)
		end
	else
		local key = findKey(arg)
		if key then
			spawnPet(key)
		end
	end
end)
