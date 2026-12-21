--!strict
--[=[
	ViewCull – Sichtprüfung für Client-Animationen (19.12.2026, Wunsch des Nutzers: flüssiger, vor allem am Handy).
	Kugel-gegen-Sichtkegel: was ganz ausserhalb des Kamerabilds liegt, muss nicht bewegt werden.

	    ViewCull.isVisible(center, radius)   false = Kugel sicher ausserhalb des Bildes
	    ViewCull.radiusOf(model)             grosszügiger Radius um den Pivot (einmal gemessen, neu bei anderem Massstab)
	    ViewCull.isPhone()                   Handy-Modus (DeviceMode)
]=]

local DeviceMode = require((script.Parent :: Instance):WaitForChild("DeviceMode") :: ModuleScript)
local Workspace = game:GetService("Workspace")

local ViewCull = {}

type Radius = { scale: any, value: number }
local radii: { [Model]: Radius } = setmetatable({}, { __mode = "k" }) :: any

function ViewCull.radiusOf(model: Model): number
	local scale = model:GetAttribute("Scale")
	local entry = radii[model]
	if entry == nil or entry.scale ~= scale then
		-- volle Diagonale statt der halben: Platz für Pose, Pivot am Rand und Aura
		entry = { scale = scale, value = model:GetExtentsSize().Magnitude + 4 }
		radii[model] = entry
	end
	return (entry :: Radius).value
end

function ViewCull.isVisible(center: Vector3, radius: number): boolean
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return true
	end
	local rel = camera.CFrame:PointToObjectSpace(center)
	local depth = -rel.Z
	if depth < -radius then
		return false
	end
	local view = camera.ViewportSize
	local tanV = math.tan(math.rad(camera.FieldOfView) / 2)
	local tanH = tanV * (if view.Y > 0 then view.X / view.Y else 1)
	return (math.abs(rel.X) - depth * tanH) / math.sqrt(1 + tanH * tanH) <= radius
		and (math.abs(rel.Y) - depth * tanV) / math.sqrt(1 + tanV * tanV) <= radius
end

function ViewCull.isPhone(): boolean
	return DeviceMode.isPhone()
end

return ViewCull
