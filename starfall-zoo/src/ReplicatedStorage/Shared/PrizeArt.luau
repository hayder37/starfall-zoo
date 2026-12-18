--!strict
-- Premios dibujados (imágenes 2D con el mismo estilo de los regalos: borde grueso y colores planos).
-- Livianos: no usan 3D, así no bajan los FPS.
local PrizeArt = {}

PrizeArt.IMAGES = {
	coin1 = "rbxassetid://94649357639221",
	coin3 = "rbxassetid://83259082020523",
	potion_money = "rbxassetid://86028119351516",
	potion_luck = "rbxassetid://95672221782677",
	gem = "rbxassetid://114890641095828",
	["egg:Rare"] = "rbxassetid://118830055528698",
	["egg:Epic"] = "rbxassetid://117992691653735",
	["egg:Legendary"] = "rbxassetid://111552886721960",
	["egg:Mythic"] = "rbxassetid://86450084806271",
}

-- Ya no hay modelos 3D (se dejó por compatibilidad)
function PrizeArt.build(_art: string?): Model?
	return nil
end

function PrizeArt.image(art: string?): string?
	return art and PrizeArt.IMAGES[art] or nil
end

-- Imagen del premio lista para la interfaz. bob = sube y baja suave (opcional).
function PrizeArt.view(parent: Instance, art: string?, opts: { bob: boolean?, spin: boolean?, zoom: number? }?): ImageLabel
	local o = opts or {}
	local img = Instance.new("ImageLabel")
	img.Name = "Prize"
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	local k = 1 / math.max(0.6, o.zoom or 1)
	img.Size = UDim2.fromScale(math.min(1, k), math.min(1, k))
	img.ScaleType = Enum.ScaleType.Fit
	img.Image = PrizeArt.image(art) or ""
	img.Parent = parent
	return img
end

return PrizeArt
