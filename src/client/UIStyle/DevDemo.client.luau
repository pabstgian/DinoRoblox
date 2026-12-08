--!strict
--[[
	UIStyle/DevDemo.client.luau – Entwickler-Schalter für die Demo-Fenster des neuen UI (Kontrollpunkt Phase 1).

	Läuft NUR in Roblox Studio (RunService:IsStudio()); im echten Spiel beendet es sich sofort. Kein Controller:
	Main.client.luau lädt nur den Ordner Controllers. Das alte UI bleibt unverändert.

	Bedienung in Studio (Play):
	  F6  Beispiel-Inventar (Referenz 04_Inventar) öffnen/schliessen
	  F7  Baukasten-Musterseite öffnen/schliessen (Knopf "Bist du sicher?" darin)
	  F8  HUD-Skizze ein/aus
	Oder per Attribut (z. B. in der Client-Befehlszeile):
	  game.Players.LocalPlayer:SetAttribute("UIStyleDemo", "Inventar")   -- "Baukasten", "Hud", "" = alles zu
	  game.Players.LocalPlayer:SetAttribute("UIStyleDemoCount", 600)     -- Inventar mit 600 Dinos (Leistung)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

if not RunService:IsStudio() then
	return
end

local Demo = script.Parent:WaitForChild("Demo")
-- STUDIO-TEST: prüfen, ob Studio F6–F8 im Play-Modus selbst abfängt; sonst Attribut "UIStyleDemo" setzen
local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.F6] = "Inventar",
	[Enum.KeyCode.F7] = "Baukasten",
	[Enum.KeyCode.F8] = "Hud",
}
local ATTRIBUTE = "UIStyleDemo"
local COUNT_ATTRIBUTE = "UIStyleDemoCount"

local loaded: { [string]: any } = {}

local function demo(name: string): any
	local existing = loaded[name]
	if existing then
		return existing
	end
	local module = Demo:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		warn(`[UIStyle] Demo "{name}" fehlt.`)
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn(`[UIStyle] Demo "{name}" konnte nicht geladen werden: {result}`)
		return nil
	end
	loaded[name] = result
	return result
end

local function toggle(name: string)
	local d = demo(name)
	if d then
		local ok, err = pcall(d.toggle)
		if not ok then
			warn(`[UIStyle] Demo "{name}": {err}`)
		end
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	local name = KEYS[input.KeyCode]
	if name then
		toggle(name)
	end
end)

local player = Players.LocalPlayer

player:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
	local wanted = player:GetAttribute(ATTRIBUTE)
	for _, name in KEYS do
		local d = loaded[name]
		local open = d and d.isOpen()
		if name == wanted and not open then
			toggle(name)
		elseif name ~= wanted and open then
			toggle(name)
		end
	end
end)

player:GetAttributeChangedSignal(COUNT_ATTRIBUTE):Connect(function()
	local count = tonumber(player:GetAttribute(COUNT_ATTRIBUTE))
	local inv = demo("Inventar")
	if count and inv then
		inv.setCount(math.clamp(math.floor(count), 0, 5000))
	end
end)

print("[UIStyle] Demo bereit: F6 Inventar, F7 Baukasten, F8 HUD-Skizze (nur Studio).")
