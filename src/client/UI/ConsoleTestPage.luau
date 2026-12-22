--!nonstrict
-- Admin-Panel, Seite "Testliste" (22.12.2026, Wunsch des Nutzers): was vor dem Release anzuschauen ist. Knöpfe stellen den
-- Test bereit (Server: ConsoleTests, ConsoleChristmas). Links abhaken: offen -> gut -> Fehler. Häkchen stehen im Spielstand.
local UI = require(script.Parent.ConsoleUI)
local C = UI.colors
local hex = Color3.fromHex
local page = {}

local function toasts()
	local Kit = require(script.Parent.Kit)
	local Hud = require(script.Parent.Parent.Controllers.DrawUIController.Hud)
	task.spawn(function()
		for _, entry in {
			{ "Welcome to Triassic!", "info" },
			{ "New egg unlocked: Fossil Egg", "success" },
			{ "Your inventory is almost full.", "warning" },
			{ "Not enough coins.", "error" },
			{ "You unlocked the Jurassic!", "unlock" },
		} do
			Kit.toast(entry[1], entry[2], 4)
			task.wait(1.6)
		end
		task.wait(2)
		Hud.toast("Beat the trainer to open this egg.", { locked = true })
		task.wait(2)
		Hud.toast("Your inventory is full.", { actions = { { text = "Inventory", fn = function() end } } })
	end)
end

local function phone(ctx)
	local Mode = require(game:GetService("ReplicatedStorage").Shared.Modules.DeviceMode)
	local on = not Mode.isPhone()
	if on then Mode.set("phone") else Mode.set("pc") end
	ctx.status(if on then "Handy-Modus ist an (weniger Schnee, Teile und Effekte)." else "Handy-Modus ist aus.", true)
end

local function menu(id)
	return function(ctx)
		ctx.hide()
		require(script.Parent.Parent.Controllers.MenuController).open(id)
	end
end

-- { id, Titel, worauf achten, Knöpfe { Text, Aktion, Schlüssel } }. Aktion "page" = andere Seite, Funktion = nur beim Client.
-- Die id nie ändern, sonst geht das Häkchen verloren.
local LIST = {
	{ head = "1   Neu und noch nie im Spiel getestet" },
	{ "tree", "Christbaum und Portal", "Am Reise-Schild ein Ziel wählen: Baum weg, grosses Portal kommt. In den Park und zurück: Baum ist wieder da.",
		{ { "Alle Welten öffnen", "tests", "openAll" }, { "Zur Dino-Lobby", "tests", "go:age:Trias" } } },
	{ "trip", "Reise durch das Portal", "Durch das Portal laufen: Dino-Welt, Drachenwelt mit Kamerafahrt, Wasserwelt. Kommt man richtig an?",
		{ { "Kamerafahrt neu", "timeMachine" }, { "Zur Dino-Lobby", "tests", "go:age:Trias" } } },
	{ "skygate", "Portal auf den Drachen-Inseln", "Auf der Insel ein Ziel wählen und hindurchgehen. Steht nichts im Weg?",
		{ { "Tempel-Insel", "tests", "go:sky:Trias" }, { "Feuer-Insel", "tests", "go:sky:Kreide" } } },
	{ "skybox", "Himmel nach dem Park", "Aus der Drachenwelt in den Park und zurück. Der Himmel muss wieder der von der Insel sein.",
		{ { "Kristall-Insel", "tests", "go:sky:Jura" }, { "Eis-Insel", "tests", "go:sky:Eiszeit" } } },
	{ "banner", "Anzeige \"REWARD READY!\"", "Goldene Leiste mit Truhe oben. Der Knopf gibt die Belohnung, danach verschwindet die Leiste.",
		{ { "Spielzeit-Belohnung", "tests", "reward" }, { "Tages-Belohnung", "tests", "login" } } },
	{ "toasts", "Infomeldungen oben", "Bunte Leisten: Farbe, Icon und Text gut lesbar, nichts abgeschnitten, nichts übereinander.",
		{ { "Alle zeigen", toasts, hide = true } } },
	{ "snow", "Schnee und Fallschirme", "Schneit es schön und nicht zu stark? Geschenke fallen am Fallschirm und lassen sich aufheben.",
		{ { "Dauer-Schnee an/aus", "christmas", "snow" }, { "Geschenke abwerfen", "christmas", "drops" } } },
	{ "grow", "Weihnachts-Dinos wachsen mit", "Stärke im Inventar vergleichen: in Welt 4 viel stärker als in Welt 1. Achtung: setzt deine Welt zurück.",
		{ { "Alle 5 geben", "tests", "xmasDinos" }, { "Welt 1", "tests", "world:1" }, { "Welt 4", "tests", "world:4" } } },
	{ "dsleigh", "Drachen-Schlitten", "Aufsteigen, fliegen, absteigen. Sitzt die Figur richtig?",
		{ { "Losfliegen", "christmas", "ride:DragonSleigh" } } },
	{ "godly", "Kampf mit Aureon und Malgrath", "Super-Angriff von beiden anschauen: Bild, Ton und englische Texte.",
		{ { "Team bereitstellen", "tests", "godlyTeam" }, { "Zur Dino-Lobby", "tests", "go:age:Trias" } } },
	{ "levia", "Leviafrost im Drachen-Park", "Fliegt er ohne Eisscholle?",
		{ { "Leviafrost geben", "tests", "leviafrost" }, { "Zur Eis-Insel", "tests", "go:sky:Eiszeit" } } },

	{ head = "2   Weihnachts-Event" },
	{ "daily", "Tagesgeschenke", "Hinlaufen, es öffnet sich, Belohnung stimmt. Mehrmals drücken für Tag 1 bis 7.",
		{ { "Nächster Tag", "christmas", "daily" } } },
	{ "xshop", "Weihnachts-Laden", "Laden an der Hütte öffnen. Preise, Odds und Kaufen mit Geschenken.",
		{ { "5000 Geschenke", "christmas", "presents" }, { "Laden öffnen", menu("Christmas") } } },
	{ "xegg", "Weihnachts-Ei", "Animation beim Öffnen, Dino landet im Inventar.",
		{ { "3 Eier öffnen", "christmas", "eggs" } } },
	{ "xdragonegg", "Drachen-Weihnachtsei", "In der Drachenwelt: Ei in Laden und Hütte ist grün mit Hörnern. Drachen landen im Inventar, Angriffe im Kampf anschauen.",
		{ { "3 Eier öffnen", "christmas", "dragonEggs" }, { "Alle 5 Drachen", "tests", "xmasDragons" } } },
	{ "xride", "Santa-Schlitten und Rentier", "Fahren, Treppen hoch, Hände an den Zügeln.",
		{ { "Santa-Schlitten", "christmas", "ride:Sleigh" }, { "Rentier-Raptor", "christmas", "ride:Reindeer" } } },
	{ "xboss", "Boss Santa Claus Rex", "Kommt nach 15 Sekunden. Kampf bis zum Ende, Geschenke bekommen.",
		{ { "Boss rufen", "christmas", "boss" } } },
	{ "xdragonboss", "Boss Krampus Dragon King", "Der Boss der Drachenwelt. In beiden Welten ausprobieren: Ansage, Kampf, Geschenke.",
		{ { "Boss rufen", "christmas", "dragonBoss" } } },
	{ "xoff", "Event aus", "Wie nach dem 11. Januar: Baum, Schnee und Laden sind weg, das normale Portal geht. Danach wieder einschalten.",
		{ { "Event an/aus", "christmas", "toggle" } } },

	{ head = "3   Grundspiel" },
	{ "eggs", "Eier und Auto Open", "Normal, dreifach und automatisch öffnen. Der Stopp-Knopf geht.",
		{ { "Auto Open geben", "pass", "AutoOpen" }, { "Triple Open geben", "pass", "TripleOpen" }, { "Viel Geld", "tests", "money" } } },
	{ "rebirth", "Rebirth", "Rebirth machen. Dinos, Team, Arena noch da? Level, Geld weg?",
		{ { "Bereit machen", "tests", "rebirth" }, { "Fenster öffnen", menu("Rebirth") } } },
	{ "free", "Gratis-Dino", "Knopf FREE rechts: Dino abholen, danach geht es nicht nochmal.",
		{ { "Bereit machen", "tests", "freeDino" } } },
	{ "codes", "Codes", "DINO, GIGA, GALAXY und XMAS eingeben. Jeder gibt etwas und geht nur einmal.",
		{ { "Codes zurücksetzen", "tests", "codes" } } },
	{ "shop", "Shop mit neuen Icons", "Alle Seiten durchschauen: Bilder, Preise, Odds. In Studio kostet Kaufen keine Robux.",
		{ { "Shop öffnen", menu("Shop") } } },
	{ "sea", "Wasserwelt", "Umschauen, Eier, Trainer und zurück durch das Portal.",
		{ { "Korallenriff", "tests", "go:sea:Trias" }, { "Tiefsee", "tests", "go:sea:Eiszeit" } } },
	{ "arena", "Arena gegen Gegner", "Gegner suchen. Ohne zweiten Spieler kommt ein Bot. Rang-Punkte stimmen danach.",
		{ { "Zur Dino-Lobby", "tests", "go:age:Trias" } } },
	{ "meteor", "Meteoritenschauer", "Warnung, Einschläge und Krater-Ei.",
		{ { "Starten", "meteor" } } },

	{ head = "4   Handy, zu zweit und ganz von vorne" },
	{ "phone", "Handy", "In Studio oben ein Handy wählen. Knöpfe erreichbar, nichts überdeckt, läuft flüssig.",
		{ { "Handy-Modus an/aus", phone } } },
	{ "two", "Zu zweit", "Handeln, 1 gegen 1 und Parks besuchen. In Studio: Server & Clients mit 2 Spielern starten.", {} },
	{ "newbie", "Neuer Spieler", "Ganz am Schluss: Spielstand löschen und von vorne spielen. Einführung, erstes Ei, erster Kampf. Löscht auch die Häkchen.",
		{ { "Zurücksetzen …", "page", "reset" } } },
}

local LOOK = {
	none = { "", hex("26344A"), hex("B1C2D9") },
	ok = { "✓", hex("16704A"), hex("C9FFE0") },
	bad = { "✗", hex("9A2F45"), hex("FFD3DB") },
}
local NEXT = { none = "ok", ok = "bad", bad = "none" }

function page.render(ctx)
	local parent, state = ctx.parent, ctx.state
	local marks = ctx.catalog.tests and ctx.catalog.tests.marks or {}
	local total, good, bad = 0, 0, 0
	for _, item in LIST do
		if not item.head then
			total += 1
			if marks[item[1]] == "ok" then good += 1 elseif marks[item[1]] == "bad" then bad += 1 end
		end
	end
	UI.text(parent, good .. " von " .. total .. " gut" .. (if bad > 0 then "   ·   " .. bad .. " Fehler" else ""), 4, 0, 330, 34, 17,
		if bad > 0 then hex("FF90A2") elseif good == total then C.green else C.text)
	UI.button(parent, if state.openOnly then "Alle zeigen" else "Nur offene zeigen", 396, 0, 166, 34, C.raised, function()
		state.openOnly, state.scroll = not state.openOnly, 0
		ctx.redraw()
	end)
	UI.button(parent, "Häkchen löschen", 572, 0, 147, 34, hex("442737"), function() ctx.send("tests", "clearMarks") end)

	local list = Instance.new("ScrollingFrame")
	list.Name = "Tests"
	list.Size, list.Position = UDim2.fromOffset(732, 322), UDim2.fromOffset(0, 44)
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 5, C.muted
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = parent
	local y = 0
	for _, item in LIST do
		if item.head then
			UI.text(list, item.head, 4, y + 4, 700, 26, 15, C.accent)
			y += 36
			continue
		end
		local id, mark = item[1], marks[item[1]] or "none"
		if state.openOnly and mark == "ok" then continue end
		local h = math.max(88, #item[4] * 32 + 14)
		local row = UI.box(list, 1, y, 717, h, C.panel, 11, if mark == "bad" then hex("9A2F45") else nil)
		row.Name = "Test_" .. id
		local look = LOOK[mark] or LOOK.none
		local check = UI.button(row, look[1], 14, h / 2 - 20, 40, 40, look[2], function()
			ctx.send("tests", "mark:" .. id .. ":" .. (NEXT[mark] or "ok"))
		end, 24)
		check.TextColor3 = look[3]
		UI.stroke(check, look[2]:Lerp(Color3.new(1, 1, 1), 0.25))
		UI.text(row, item[2], 70, 9, 440, 24, 16)
		local info = UI.text(row, item[3], 70, 34, 440, h - 38, 13, C.muted, false)
		info.TextWrapped, info.TextYAlignment = true, Enum.TextYAlignment.Top
		local top = (h - #item[4] * 32 + 4) / 2
		for i, b in item[4] do
			UI.button(row, b[1], 524, top + (i - 1) * 32, 180, 28, C.teal, function()
				if type(b[2]) == "function" then
					if b.hide then ctx.hide() end
					b[2](ctx)
				elseif b[2] == "page" then
					ctx.go(b[3])
				else
					ctx.send(b[2], b[3])
				end
			end, 13)
		end
		y += h + 8
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	list.CanvasPosition = Vector2.new(0, state.scroll or 0)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() state.scroll = list.CanvasPosition.Y end)
end

return page
