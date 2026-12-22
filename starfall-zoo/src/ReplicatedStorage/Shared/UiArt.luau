--!strict
-- Íconos dibujados para la interfaz (mismo estilo: contorno oscuro grueso, brillo y chispa).
local function aid(n: number): string
	return "rbxassetid://" .. tostring(n)
end
return {
	dice = aid(118835167059304), book = aid(131553253209602), paw = aid(124151936386217), bolt = aid(119126236918024),
	dome = aid(108388473731139), egg = aid(75384880894092), social = aid(112905944853116), scroll = aid(130707607889687),
	calendar = aid(122717582129074), wheel = aid(111392984531702), trophy = aid(73473927216611), rebirth = aid(83595062597756),
	tree = aid(119216269220514), gift = aid(126056792475097), gem = aid(114890641095828), coin = aid(94649357639221),
	coins = aid(83259082020523), spark = aid(88061471386428), rays = aid(118194342959491), glow = aid(78619855708056),
	target = aid(121241929286830), boom = aid(99140823460456), shoe = aid(112093080308020), bag = aid(106682417109137),
	potionMoney = aid(86028119351516), potionLuck = aid(95672221782677),
	eggRare = aid(118830055528698), eggEpic = aid(117992691653735), eggLegendary = aid(111552886721960), eggMythic = aid(86450084806271),
	-- texturas de estilo juego (en gris: se tiñen con ImageColor3)
	bevel = aid(84438205195225), bevelSmall = aid(92040083868886), ribbon = aid(71489842058306), tag = aid(80654739841798),
	pedestal = aid(74311708378374), stripes = aid(76737554244124), burst = aid(112343730909840), porthole = aid(133614022721585),
	portal = aid(115784809823729), snowflake = aid(90855502547082), ticket = aid(116767320272126),
	badgeOk = aid(77765898349840), badgeNo = aid(119237248124448), chest = "rbxassetid://80206521547403",
	cart = "rbxassetid://126313670842638",
	friends = "rbxassetid://75207703364995",
	card = "rbxassetid://114125097849408",
	check = "rbxassetid://123676613601606",
	cardSmall = "rbxassetid://104931884478404",
	clock = "rbxassetid://75540781563671",
	lock = "rbxassetid://96554619351897",
	pass = "rbxassetid://94899476794356",
	crown = "rbxassetid://109088502356108",
	starfield = aid(111342272451724),
}
