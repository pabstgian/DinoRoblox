--!strict
--[=[
	DeviceMode – Spiel-Modus "Handy" oder "PC" auf diesem Gerät (20.12.2026, Wunsch des Nutzers).

	"phone" = leichter Modus: weniger Deko, keine Schatten, kürzere Sichtweiten, halbe Schrittzahl bei Deko.
	"pc"    = volle Grafik.
	Der Spieler wählt beim Reinladen (ModeSelectController) und kann in den Einstellungen wechseln. Bis dahin gilt, was
	das Gerät vermuten lässt (Touch ohne Tastatur = "phone"). Der Modus betrifft nur die Leistung: Grösse und Lage der
	Knöpfe richten sich weiter nach dem echten Gerät (Kit.isTouch). Nicht gespeichert, gilt für diese Sitzung.

	    DeviceMode.isPhone()         true im Handy-Modus (immer frisch fragen, nicht beim Laden merken)
	    DeviceMode.get()             "phone" | "pc"
	    DeviceMode.detected()        Vorschlag für dieses Gerät
	    DeviceMode.set(mode)         Wahl des Spielers
	    DeviceMode.hasChosen()       true nach der ersten Wahl
	    DeviceMode.onChanged(fn)     fn(mode), nur wenn sich der Modus wirklich ändert -> Abmelden
	    DeviceMode.onChosen(fn)      fn(mode) bei jeder Wahl, auch wenn sie gleich bleibt -> Abmelden
]=]

local UserInputService = game:GetService("UserInputService")

local DeviceMode = {}

export type Mode = "phone" | "pc"
type Listener = (Mode) -> ()

local chosen: Mode? = nil
local changed: { Listener } = {}
local picked: { Listener } = {}

function DeviceMode.detected(): Mode
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "phone" else "pc"
end

function DeviceMode.get(): Mode
	return chosen or DeviceMode.detected()
end

function DeviceMode.isPhone(): boolean
	return DeviceMode.get() == "phone"
end

function DeviceMode.hasChosen(): boolean
	return chosen ~= nil
end

local function subscribe(list: { Listener }, fn: Listener): () -> ()
	table.insert(list, fn)
	return function()
		local i = table.find(list, fn)
		if i then
			table.remove(list, i)
		end
	end
end

function DeviceMode.onChanged(fn: Listener): () -> ()
	return subscribe(changed, fn)
end

function DeviceMode.onChosen(fn: Listener): () -> ()
	return subscribe(picked, fn)
end

function DeviceMode.set(mode: Mode)
	local before = DeviceMode.get()
	chosen = mode
	if before ~= mode then
		for _, fn in table.clone(changed) do
			task.spawn(fn, mode)
		end
	end
	for _, fn in table.clone(picked) do
		task.spawn(fn, mode)
	end
end

return DeviceMode
