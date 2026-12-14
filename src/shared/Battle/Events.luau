--!strict
--[[
	Battle/Events.luau – Ereignistypen des Kampfes (Agent 16).
	Doku: docs/systeme/Battle.md. Client-Seite: src/client/Controllers/BattleUIController (Agent 26).

	Der Server schickt während eines Kampfes höchstens EINE Nachricht pro Takt und Spieler über
	das Remote "Battle.Events": eine Liste von Ereignissen. Jedes Ereignis ist eine kleine Liste
	(Array), deren erster Eintrag der Typ ist (Zahl aus Events.Type). So bleibt die Bandbreite klein.

	    Net.event("Battle", "Events").OnClientEvent:Connect(function(battleId, list)
	        for _, e in list do
	            if e[1] == Events.Type.Hit then
	                local attackerRef, targetRef, amount, hpAfter, kind, flags = e[2], e[3], e[4], e[5], e[6], e[7]
	            end
	        end
	    end)

	REF
	- Ein "ref" bezeichnet eine Einheit (ein Spieler/Bot mit seinen Dinos): Seite × 10 + Platz.
	  11 = Seite 1, erster Spieler. 21 = Seite 2, erster Spieler (oder der Boss).
	  Events.sideOf(ref), Events.slotOf(ref).

	ZEITEN sind Server-Zeit (workspace:GetServerTimeNow()).

	FELDER (Reihenfolge nach dem Typ):
	  Enter        ref, dinoIndex, hp                      Dino betritt das Feld
	  Hit          attackerRef, targetRef, amount, hpAfter, kind, flags
	                                                        Schadenszahl. kind = Events.HitKind, flags = Summe aus Events.HitFlag
	  Heal         ref, dinoIndex, amount, hpAfter         dinoIndex: auch Dinos auf der Bank können heilen (OnKOHeal)
	  Status       ref, statusId, seconds, value            seconds > 0: läuft so lange; -1: dauerhaft; 0: entfernt
	  KO           ref, dinoIndex, nextDinoIndex, enterAt   nextDinoIndex 0 = kein Dino mehr
	  Charge       ref, charge (0..1), ratePerSecond        Spezial-Ladung; zwischen zwei Meldungen: charge + rate × Zeit
	  Super        ref, value (0..max)                      Super-Leiste
	  ComboStart   ref, isSuper, impactAt                   Einheit setzt zur Spezial/Super an (impactAt nur bei Super, sonst 0)
	  ComboCancel  ref                                      angesetzte Spezial/Super verfällt (Dino K.O.)
	  Special      attackerRef, comboPercent, isSuper       Einschlag der Spezial/Super (danach folgen die Hit-Ereignisse)
	  Left         ref                                      Spieler hat den Kampf verlassen / aufgegeben
	  Enrage       startsAt                                 Raserei beginnt (aller Schaden wächst)

	  Nur an den betroffenen Spieler:
	  Pattern      patternId, impactAt, windowScale, lifetime, circles
	                                                        circles = { x1, y1, hitAt1, x2, y2, hitAt2, … } (flach)
	  Rating       patternId, circleIndex, ratingIndex      1 = Perfekt, 2 = Gut, 3 = Verpasst
	  BlockWarning attackerRef, impactAt, isSuper, blockBonus  gegnerische Spezial blitzt rot auf
	                                                        blockBonus (Welle D) = Block-Fenster-Zugabe in s (Trait)
	  BlockResult  success, code                            code = Events.BlockCode

	REMOTES (System "Battle", alle über Shared.Net; Namen stehen in Events.Remote / Events.RemoteFunction)

	    local Net = require(ReplicatedStorage.Shared.Net)
	    local tap = Net.event(Events.System, Events.Remote.Tap)
	    local joinQueue = Net.func(Events.System, Events.RemoteFunction.JoinQueue)

	Antwort jeder RemoteFunction: { ok = boolean, code = string?, message = string? (Deutsch), … }.
	Zeiten, die der Client meldet, sind Server-Zeit (Rules.now() im Moment der Eingabe).

	RemoteEvents, Server -> Client:
	  Started         (info)            Kampf gefunden. info = { battleId, mode, arena, startAt, you (ref),
	                                    yourSide, units = { { ref, side, slot, name, userId?, isYou, active,
	                                    onField, enterAt, defeated, super, dinos = { … } }, … } }
	                                    dinos[i] = { id, variant, level, rarity, hybrid, fossil, special, maxHp, hp,
	                                    alive, charge, boss? }. Der erste Angriff fällt frühestens bei startAt.
	  Events          (battleId, list)  höchstens eine Nachricht pro Takt, list = Ereignisse (siehe oben)
	  Ended           (result)          result = { battleId, mode, reason (Events.EndReason), winnerSide (0 = keiner),
	                                    yourSide, won, forfeited, duration, message?, victoryAnimation?,
	                                    rewards = { granted, currency, xpPerDino, seasonXp, countsForLuck,
	                                    winStreak }, stats = { perfect, good, missed, blocks, blockFails,
	                                    specialsTaken, damage } }
	  QueueState      (state)           state = { searching = boolean, since = Server-Zeit?, code?, message? }
	  Notice          (info)            info = { code, message }  Hinweis ausserhalb einer Antwort
	  InviteReceived  (info)            info = { fromUserId, fromName, expiresAt }  Freundeskampf-Einladung
	  InviteClosed    (info)            info = { fromUserId, toUserId, code, message }  abgelehnt/abgelaufen/zurückgezogen
	  RaidLobby       (state)           state = { joined, players = { { userId, name }, … }, minPlayers,
	                                    maxPlayers, startsAt = Server-Zeit? }

	RemoteEvents, Client -> Server (keine Antwort; das Ergebnis kommt als Ereignis in "Events"):
	  Tap             (battleId, patternId, circleIndex, tapTime)   Kreis angetippt
	  Block           (battleId, pressTime)                         Block gedrückt
	  Super           (battleId)                                    Super-Fähigkeit auslösen (Leiste voll)
	  Forfeit         (battleId)                                    aufgeben

	RemoteFunctions, Client -> Server:
	  GetState            ()                 -> { ok, inBattle, battle = info wie bei Started?, searching,
	                                              inRaidLobby, team = { uid, … }, teamOk, teamCode?, teamMessage? }
	  SetTeam             (uids)             -> { ok, team }      0 bis 3 eigene uids (Reihenfolge = Kampf-Reihenfolge)
	  JoinQueue           ()                 -> { ok }            1v1-Suche (Platzhalter bis Agent 24)
	  LeaveQueue          ()                 -> { ok }
	  InviteFriend        (targetUserId)     -> { ok }            Freundeskampf anbieten
	  RespondInvite       (fromUserId, accept) -> { ok, battleId? }
	  CancelInvite        ()                 -> { ok }
	  JoinRaid            ()                 -> { ok }            Raid-Warteraum
	  LeaveRaid           ()                 -> { ok }
	  SetVictoryAnimation (animationId)      -> { ok }            id aus Config.Battle.victoryAnimations
]]

local Events = {}

--- System-Name für Shared.Net (Ordner ReplicatedStorage.Remotes.Battle).
Events.System = "Battle"

--- Namen der RemoteEvents (Net.event(Events.System, name)).
Events.Remote = {
	-- Server -> Client
	Started = "Started",
	Events = "Events",
	Ended = "Ended",
	QueueState = "QueueState",
	Notice = "Notice",
	InviteReceived = "InviteReceived",
	InviteClosed = "InviteClosed",
	RaidLobby = "RaidLobby",
	-- Client -> Server
	Tap = "Tap",
	Block = "Block",
	Super = "Super",
	Forfeit = "Forfeit",
}

--- Namen der RemoteFunctions (Net.func(Events.System, name)).
Events.RemoteFunction = {
	GetState = "GetState",
	SetTeam = "SetTeam",
	JoinQueue = "JoinQueue",
	LeaveQueue = "LeaveQueue",
	InviteFriend = "InviteFriend",
	RespondInvite = "RespondInvite",
	CancelInvite = "CancelInvite",
	JoinRaid = "JoinRaid",
	LeaveRaid = "LeaveRaid",
	SetVictoryAnimation = "SetVictoryAnimation",
	--- Fehler-Runde 07.12.2026: Einstellung "Kampf-Einladungen annehmen" (enabled: boolean).
	SetInvitesEnabled = "SetInvitesEnabled",
}

Events.Type = {
	Enter = 1,
	Hit = 2,
	Heal = 3,
	Status = 4,
	KO = 5,
	Charge = 6,
	Super = 7,
	ComboStart = 8,
	ComboCancel = 9,
	Special = 10,
	Left = 11,
	Enrage = 12,
	Pattern = 20,
	Rating = 21,
	BlockWarning = 22,
	BlockResult = 23,
}

--- Art eines Treffers.
Events.HitKind = {
	Normal = 1,
	Special = 2,
	Super = 3,
	--- Schaden über Zeit (Blutung, Gift, Brand).
	Dot = 4,
	--- Rückschaden.
	Reflect = 5,
}

--- Zusätze eines Treffers (werden addiert).
Events.HitFlag = {
	Crit = 1,
	Blocked = 2,
	--- Ausgewichen: amount = 0.
	Dodged = 4,
	--- Teil eines Mehrfachtreffers.
	Multi = 8,
	--- Sonderangriff (erster Treffer, jeder N-te Angriff, Eröffnungstreffer).
	Bonus = 16,
	--- Schild des Ziels hat Schaden abgefangen.
	Shielded = 32,
}

--- Zustände eines Dinos.
Events.Status = {
	Stun = 1,
	Slow = 2,
	WeakenAttack = 3,
	WeakenDefense = 4,
	--- value: 1 = Blutung, 2 = Gift, 3 = Brand.
	Bleed = 5,
	Shield = 6,
	BuffAttack = 7,
	BuffDefense = 8,
	BuffSpeed = 9,
	--- Wut bei wenig HP (dauerhaft bis zum K.O.).
	Rage = 10,
	--- value = Anzahl Stufen.
	Stack = 11,
	--- Team-Bonus für den Rest des Kampfes.
	TeamBuff = 12,
}

Events.BleedKind = {
	Bleed = 1,
	Poison = 2,
	Burn = 3,
}

--- Ergebnis einer Block-Eingabe.
Events.BlockCode = {
	Ok = 1,
	TooEarly = 2,
	TooLate = 3,
	--- Gedrückt, ohne dass eine Spezial angekündigt war.
	Whiff = 4,
	--- Zu schnell hintereinander gedrückt oder gesperrt.
	Locked = 5,
	--- 11.12.2026: genau zum Einschlag (Config.Battle.block.perfectSeconds), Schaden × (1 - perfectReduction).
	Perfect = 6,
}

--- Gründe für das Kampfende.
Events.EndReason = {
	KO = "KO",
	Forfeit = "Forfeit",
	Timeout = "Timeout",
	Aborted = "Aborted",
}

function Events.makeRef(side: number, slot: number): number
	return side * 10 + slot
end

function Events.sideOf(ref: number): number
	return math.floor(ref / 10)
end

function Events.slotOf(ref: number): number
	return ref % 10
end

--- true, wenn `flags` den Zusatz `flag` enthält.
function Events.hasFlag(flags: number, flag: number): boolean
	return bit32.band(flags, flag) ~= 0
end

--- Zerlegt die flache Kreis-Liste eines Pattern-Ereignisses.
--- Rückgabe: Liste von { x, y, hitAt, appearAt, expireAt }.
function Events.unpackCircles(
	flat: { number },
	lifetime: number,
	hitWindowSeconds: number
): { { x: number, y: number, hitAt: number, appearAt: number, expireAt: number } }
	local approach = math.max(lifetime - hitWindowSeconds, 0.3)
	local circles = {}
	for i = 1, #flat, 3 do
		local hitAt = flat[i + 2]
		table.insert(circles, {
			x = flat[i],
			y = flat[i + 1],
			hitAt = hitAt,
			appearAt = hitAt - approach,
			expireAt = hitAt + hitWindowSeconds,
		})
	end
	return circles
end

return Events
