--!nonstrict
-- Admin-Panel, Seite "Weihnachten" (21.12.2026): alles vom Event testen. Server: ConsoleChristmas.
local UI = require(script.Parent.ConsoleUI)
local C = UI.colors
local hex = Color3.fromHex
local page = {}

function page.render(ctx)
	local state = ctx.catalog.christmas or {}
	local list = {
		{ "ride:Sleigh", "🛷  Santa-Schlitten", "Fahren, Raptoren ziehen dich", hex("A3263A") },
		{ "ride:Reindeer", "🦌  Rentier-Raptor", "Aufsitzen und losreiten", hex("7A5230") },
		{ "ride:DragonSleigh", "🐉  Drachen-Schlitten", "Reist hin und fliegt los", hex("5B2FA8") },
		{ "drops", "🎁  Geschenke fallen", "Santa fliegt und wirft ab", hex("087F77") },
		{ "boss", "🦖  Santa Claus Rex", "Boss in 15 Sekunden", hex("CB465F") },
		{ "dragonBoss", "🐲  Krampus Dragon King", "Boss in 15 Sekunden", hex("8C2A12") },
		{ "snow", if state.snow then "❄️  Dauer-Schnee: AN" else "❄️  Dauer-Schnee: AUS", "Immer Schneefall zeigen", hex("2F6FB8") },
		{ "eggs", "🥚  3 Weihnachts-Eier", "Öffnen sich sofort", hex("3669DD") },
		{ "dragonEggs", "🐲  3 Drachen-Eier", "Weihnachts-Ei der Drachenwelt", hex("17804E") },
		{ "daily", "📦  Tagesgeschenk", "Nächster Tag ist bereit", hex("087F77") },
		{ "presents", "➕  5000 Geschenke", "Zum Einkaufen im Shop", hex("8A6A12") },
		{ "items", "✨  Trail und Rahmen", "Beides sofort geben", hex("5B2FA8") },
		{ "toggle", if state.active then "🎄  Event: AN" else "🎄  Event: AUS", "Für diesen Server umschalten", hex("26344A") },
		{ "clear", "🗑️  Zurücksetzen", "Weihnachts-Sachen löschen", hex("442737") },
	}
	for i, entry in list do
		local x, y = (i - 1) % 3 * 248, math.floor((i - 1) / 3) * 74 -- 22.12.2026: 5 Reihen
		local button = UI.button(ctx.parent, "", x, y, 236, 66, entry[4], function() ctx.send("christmas", entry[1]) end)
		button.Name = "Xmas_" .. entry[1]
		UI.stroke(button, entry[4]:Lerp(Color3.new(1, 1, 1), 0.3))
		UI.text(button, entry[2], 14, 7, 214, 28, 16)
		UI.text(button, entry[3], 14, 35, 214, 24, 13, C.muted, false)
	end
end

return page
