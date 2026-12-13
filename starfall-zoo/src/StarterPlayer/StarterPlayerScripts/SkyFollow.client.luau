--!strict
-- El cielo (planetas y nebulosas) sigue a la cámara: así siempre está cerca y nunca se recorta
-- por distancia de dibujo, pero se ve como si estuviera infinitamente lejos.
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local space = workspace:WaitForChild("Space", 30) :: Model?
if not space then return end
RunService.RenderStepped:Connect(function()
	local p = camera.CFrame.Position
	space:PivotTo(CFrame.new(p.X, p.Y * 0.2, p.Z))
end)
