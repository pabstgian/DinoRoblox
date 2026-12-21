--!strict
--[[
	UI/TopLift.luau – 19.12.2026 (Wunsch des Nutzers: "alle Benachrichtigungen höher nach oben").

	Meldungen nutzen die freie Mitte der Roblox-Leiste (Menü und Chat liegen links, rechts die Spielerliste), statt erst
	darunter zu beginnen. TopLift.get() = so viele echte Pixel darf eine Meldung über die Unterkante der Leiste hinaus
	nach oben (ScreenGui mit IgnoreGuiInset = false, also negativer Y-Offset). Im Hochformat 0: dort würden breite
	Meldungen die Roblox-Knöpfe verdecken.
]]
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TopLift = {}

--- Abstand zum oberen Bildschirmrand in echten Pixeln.
TopLift.margin = 4
--- 19.12.2026 (Wunsch des Nutzers): Fenster kleben nicht ganz am oberen Rand, so viel bleibt zusätzlich frei (echte Pixel).
TopLift.windowGap = 14

--- 19.12.2026 (Wunsch des Nutzers: Glücksbalken oben): so viel Platz (echte Pixel) belegt der Glücksbalken ganz oben in der
--- Mitte der Roblox-Leiste, samt Abstand. Meldungen beginnen darunter. Nur im Querformat.
function TopLift.barSpace(): number
	local camera = Workspace.CurrentCamera
	return if camera and camera.ViewportSize.Y < 500 then 24 else 36
end

--- Für Meldungen: wie raw(), aber unter dem Glücksbalken (kann bei schmaler Leiste knapp negativ sein).
function TopLift.get(): number
	local lift = TopLift.raw()
	return if lift > 0 then lift - TopLift.barSpace() else 0
end

--- Ganzer Platz bis zum oberen Rand, ohne Rücksicht auf den Glücksbalken. 0 im Hochformat.
function TopLift.raw(): number
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	if viewport.X <= viewport.Y then
		return 0
	end
	local topLeft = GuiService:GetGuiInset()
	return math.max(0, topLeft.Y - TopLift.margin)
end

--- So viele echte Pixel dürfen Fenster auf Handy und Tablet in die Roblox-Leiste hinein (PC und Hochformat: 0).
function TopLift.windowLift(): number
	local camera = Workspace.CurrentCamera
	local small = camera ~= nil and camera.ViewportSize.Y < 500 -- Handy, auch mit Tastatur (und im Geräte-Simulator)
	local touch = UserInputService.TouchEnabled and (small or not UserInputService.KeyboardEnabled)
	return if touch then math.max(0, TopLift.raw() - TopLift.windowGap) else 0
end

--[[
	Fenster auf Handy und Tablet höher (19.12.2026, Wunsch des Nutzers: "jedes Fenster weiter nach oben, es hat Platz").

	TopLift.anchorY(centerY, height, space, room) rechnet für ein mittiges Fenster den AnchorPoint.Y aus, mit dem es nach
	oben rückt. Die Position bleibt dabei unangetastet (einige Fenster setzen sie selbst). Alles in echten Pixeln, 0 = unter
	der Roblox-Leiste: centerY = Mitte des Fensters, height = Höhe, space = was oben über das Fenster hinausragt (Icon,
	Banner), room = verfügbare Höhe. Grosse Fenster gehen ganz nach oben, kleine Dialoge nur um die Höhe der Leiste.
	Am PC und im Hochformat kommt immer 0.5 zurück.
]]
function TopLift.anchorY(centerY: number, height: number, space: number, room: number): number
	local lift = TopLift.windowLift()
	if lift <= 0 or height < 1 then
		return 0.5
	end
	local shift = math.max(0, centerY - height / 2 - space + lift)
	if height < room * 0.7 then
		shift = math.min(shift, lift)
	end
	return 0.5 + shift / height
end

--- Rechte Kante der Roblox-Knöpfe links oben (echte Pixel), 0 wenn unbekannt.
function TopLift.buttonsRight(): number
	local ok, inset = pcall(function()
		return (GuiService :: any).TopbarInset
	end)
	return if ok and typeof(inset) == "Rect" then inset.Min.X else 0
end

return TopLift
