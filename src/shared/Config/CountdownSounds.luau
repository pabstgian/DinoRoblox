--!strict
--[[
	Config/CountdownSounds – Countdown-Ton beim Weihnachts-Boss und beim Meteoritenregen.
	22.12.2026 (Wunsch des Nutzers): beim Boss spricht eine Stimme "3, 2, 1, Fight!", beim Meteor kommen fünf gleiche
	Pieptöne und der letzte klingt aus. Beides ist je EINE Aufnahme, die genau im Sekundentakt läuft: sie startet bei
	`from` Sekunden und läuft von selbst durch. Plätze in Config/Sounds.list: bossCountdown, meteorCountdown.
]]

local CountdownSounds = {}

--- Bei so vielen Sekunden vor Schluss startet die Aufnahme.
CountdownSounds.from = { boss = 3, meteor = 5 } :: { [string]: number }
CountdownSounds.key = { boss = "bossCountdown", meteor = "meteorCountdown" } :: { [string]: string }

--- Im Spiel: einmal pro Sekunde aufrufen. sound(Platz, Lautstärke, Tonhöhe).
function CountdownSounds.play(kind: string, second: number, sound: (string, number, number) -> ())
	if second == CountdownSounds.from[kind] then
		sound(CountdownSounds.key[kind], 1, 1)
	end
end

return CountdownSounds
