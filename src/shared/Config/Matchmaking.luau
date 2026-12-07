--!strict
--[[
	Matchmaking.luau – versteckter Stärkewert, Suchfenster, Bots (neu gemacht von Agent 24,
	Designer-Entscheid 11). Ablauf und Begründungen: docs/systeme/Matchmaking.md.

	STÄRKEWERT (rechnet NUR der Server, MatchmakingService/Strength.luau)
	Der Wert wird NIE an einen Client geschickt, nie als Attribut gesetzt und nie angezeigt.
	UI-Code darf ihn weder anzeigen noch selbst ausrechnen.

	    Dino-Stärke = Balance.strengthValue(Seltenheit, Level, Hybrid, Variante, Hybrid-Faktor) × Fossil-Faktor
	                = 100 × Seltenheits-Gleichwert × Level-Faktor × (1 + Varianten-Bonus)
	                  × Hybrid-Faktor × Fossil-Faktor
	    Team-Stärke = Summe der 3 Team-Dinos

	  - Seltenheits-Gleichwert, Varianten-Bonus und Hybrid-Faktor: Shared.Data.Balance (Agent 2,
	    aus dem Kampfmodell). Level-Faktor: Balance.levelMultiplier (+0,5 % pro Level, Balance.Level.perLevel).
	  - Hybrid-Faktor seit 07.12.2026 PRO HYBRID (Hybride sind ×1,5–2 stärker als ihre Eltern):
	        (Kampfwert des Hybrids / Median-Kampfwert der normalen Dinos seiner Seltenheit)^(1/3)
	    = Balance.hybridStrengthFactor (Data.getCombatRating), ×1,17–1,23, Median 1,195 (≈ +39 Level).
	    Vorher fest 1,04. Ersatz, falls die Rechnung scheitert: Balance.HybridStrengthFactor (1,2).
	  - Alle Faktoren sind Faktoren auf die Kampfwerte. Der Wert ist deshalb PROPORTIONAL zur echten
	    Kampfstärke: 500 gegen 501 heisst wirklich nur 0,2 % Unterschied (Prompt: der 501er gewinnt
	    öfter, aber nicht immer). Die alte additive Formel passte nicht zur Level-Skalierung.
	  - Fossil-Faktor (nicht in Balance.strengthValue): Leveling.fossilize.statMultiplier, und wenn
	    der Bonus auch aufs Tempo wirkt, zusätzlich statMultiplier ^ strength.speedExponent.

	SUCHE (1v1 gewertet)
	  Zwei Spieler passen zusammen, wenn
	      |StärkeA − StärkeB| / max(StärkeA, StärkeB)  <=  Fenster
	  Fenster = das grössere Suchfenster der beiden (wer länger wartet, nimmt mehr in Kauf):
	      Fenster(t) = min(initialWindow + floor(t / expandIntervalSeconds) × expandPerStep, maxWindow)
	  Von mehreren passenden Gegnern wird der mit dem kleinsten Unterschied genommen, die am
	  längsten Wartenden zuerst.

	BOT (nur Ersatz)
	  Findet sich nach bot.waitSeconds kein Gegner, tritt ein Bot an. Sein Team hat (zufällig
	  innerhalb ±strengthVariance) dieselbe Team-Stärke wie das des Spielers.

	Alle Zahlen sind OFFENE Standardwerte.
]]

local Matchmaking = {}

--- Stärkewert.
Matchmaking.strength = {
	--- Fossil-Bonus zählt im Stärkewert mit (er ist ein echter Bonus auf die Kampfwerte).
	includeFossil = true,
	--- Gewicht eines Tempo-Bonus gegenüber HP/Angriff/Verteidigung (Exponent). Im Kampfmodell
	--- (Schaden A²/(A+V)) ändern +x % auf HP/Angriff/Verteidigung die Zeit bis zum K.O. etwa mit der
	--- 3. Potenz, +x % Tempo nur linear: Tempo-Faktor s zählt wie Werte-Faktor s^(1/3).
	speedExponent = 1 / 3,
}

--- Suchfenster (relativ: 0.05 = ±5 % Unterschied der Team-Stärke).
Matchmaking.search = {
	initialWindow = 0.05,
	expandPerStep = 0.05,
	expandIntervalSeconds = 5,
	--- Grösster Unterschied, den die Suche je akzeptiert (danach lieber ein Bot).
	maxWindow = 0.25,
	--- Takt der Suche in Sekunden.
	tickSeconds = 1,
	--- Endete der letzte Kampf zweier Spieler durch Aufgeben oder Verlassen, werden sie so lange
	--- nicht wieder gegeneinander gelost (Schutz gegen abgesprochene Siege mit Zweitkonten:
	--- Aufgeben gibt dem Gegner die volle Belohnung). Ausgespielte Kämpfe sperren nichts. 0 = aus.
	rematchCooldownSeconds = 120,
}

--- Bots (nur Ersatz, wenn kein Gegner gefunden wird).
Matchmaking.bot = {
	enabled = true,
	--- Nach so vielen Sekunden Suche ohne Gegner tritt ein Bot an.
	waitSeconds = 25,
	--- Bot-Team-Stärke liegt zufällig innerhalb ±5 % der Team-Stärke des Spielers.
	--- (Auch der Ersatz-Bot in BattleService liest diesen Wert.)
	strengthVariance = 0.05,
	--- Chance pro Kreis, dass der Bot einen Fehler macht (glaubwürdig, nicht perfekt).
	--- Gilt bei skill 0.5 (BattleService/Bot.luau).
	mistakeChance = 0.15,
	--- Chance, dass der Bot einen Block verpasst (bei skill 0.5).
	blockMissChance = 0.35,
	--- Können des Bots, zufällig zwischen skillMin und skillMax (0 = schwach, 1 = fast fehlerfrei).
	skillMin = 0.35,
	skillMax = 0.7,
	--- Bot-Team: pro Platz ein zufälliger Dino derselben Seltenheit wie der Spieler-Dino an diesem
	--- Platz. Mit dieser Chance eine Seltenheitsstufe höher oder tiefer (Level wird ausgeglichen),
	--- damit das Bot-Team nicht wie eine Kopie aussieht.
	rarityShiftChance = 0.3,
	--- Variante des Spieler-Dinos übernehmen (false = Bot-Dinos ohne Variante, Level gleicht aus).
	copyVariants = true,
	--- Hat der Spieler an einem Platz einen Hybriden, bekommt der Bot dort einen Hybriden.
	copyHybrids = true,
	--- Weicht ein Bot-Platz mehr als so viel von seiner Ziel-Stärke ab, obwohl schon Level 1 bzw. das
	--- Max-Level erreicht ist, nimmt der Bot dort eine Seltenheitsstufe tiefer bzw. höher (07.12.2026, vor allem
	--- für Hybrid-Teams: es gibt z. B. nur einen Legendär-Hybriden, normale Dinos sind ~20 % schwächer).
	maxSlotDeviation = 0.03,
}

--- Warteschlangen und Missbrauchsschutz.
Matchmaking.queue = {
	--- Modi mit Gegnersuche. Schlüssel = Modus-Name im Matchmaking, Wert = Schlüssel in Config.Battle.modes.
	--- Freundeskampf (Herausforderung) und Boss-Raid (Warteraum) laufen über BattleService.
	modes = {
		Ranked = "Ranked1v1",
	} :: { [string]: string },
	--- Andere Schreibweisen -> Modus-Name.
	aliases = {
		Ranked1v1 = "Ranked",
		["1v1"] = "Ranked",
	} :: { [string]: string },
	--- Anfragen pro Sekunde und Spieler (Net.rateLimit, Burst = 2×).
	rateLimits = {
		join = 1,
		leave = 2,
		status = 2,
	},
	--- Wer einen Handel beginnt, fliegt aus der Suche (nie gleichzeitig Handel und Kampf).
	dropWhenTrading = true,
}

--- Texte für Spieler (Deutsch). Schlüssel = Fehlercode in den Antworten.
--- %d ersetzt der Server (Zahl).
Matchmaking.messages = {
	unknown = "Das hat nicht geklappt. Bitte versuche es erneut.",
	rateLimited = "Nicht so schnell! Bitte warte einen Moment.",
	invalidArgument = "Ungültige Anfrage.",
	internalError = "Es ist ein Fehler aufgetreten. Bitte versuche es erneut.",
	unavailable = "Die Gegnersuche ist gerade nicht verfügbar.",
	notLoaded = "Dein Spielstand ist noch nicht geladen. Bitte warte einen Moment.",
	modeUnknown = "Diesen Kampfmodus gibt es nicht.",
	friendlyViaInvite = "Einen Freundeskampf startest du, indem du einen Spieler herausforderst.",
	raidViaLobby = "Für einen Boss-Raid gehst du in den Raid-Warteraum.",
	alreadyInBattle = "Du bist schon in einem Kampf.",
	alreadyQueued = "Du suchst schon nach einem Gegner.",
	notQueued = "Du suchst gerade keinen Gegner.",
	queueCooldown = "Du hast gerade aufgegeben. Warte noch %d Sekunden.",
	inTrade = "Während eines Handels kannst du keinen Gegner suchen.",
	tradeStarted = "Du hast einen Handel begonnen. Die Gegnersuche wurde beendet.",
	queueJoined = "Gegner wird gesucht …",
	queueLeft = "Suche abgebrochen.",
	matchFound = "Gegner gefunden!",
	battleStarted = "Dein Kampf beginnt. Die Gegnersuche wurde beendet.",
	startFailed = "Der Kampf konnte nicht gestartet werden.",
} :: { [string]: string }

--- Text zu einem Fehlercode (unbekannt: allgemeiner Text). Zusätzliche Werte füllen %s / %d.
function Matchmaking.getMessage(code: string, ...: any): string
	local template = Matchmaking.messages[code] or Matchmaking.messages.unknown
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, template, ...)
		if ok then
			return formatted
		end
	end
	return template
end

--- Suchfenster nach `elapsedSeconds` Suchzeit (relativ, z. B. 0.2 = ±20 %).
function Matchmaking.getSearchWindow(elapsedSeconds: number): number
	local s = Matchmaking.search
	local elapsed = if elapsedSeconds == elapsedSeconds then math.max(elapsedSeconds, 0) else 0
	local steps = math.floor(elapsed / math.max(s.expandIntervalSeconds, 0.001))
	return math.min(s.initialWindow + steps * s.expandPerStep, s.maxWindow)
end

return Matchmaking
