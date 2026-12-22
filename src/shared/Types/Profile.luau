--!strict
--[[
	Types/Profile.luau – Typdefinition und Standardprofil des Spielstands.

	Benutzung (Client und Server):

	    local ProfileTypes = require(game:GetService("ReplicatedStorage").Shared.Types.Profile)
	    type Profile = ProfileTypes.Profile
	    type DinoInstance = ProfileTypes.DinoInstance

	WICHTIG
	- Geändert wird ein Profil NUR über den Daten-Dienst (ServerScriptService.Server.Data).
	  Dieses Modul beschreibt nur die Form der Daten.
	- Alles hier muss als JSON speicherbar sein (DataStore):
	    * Tabellen sind ENTWEDER Listen (1..n ohne Lücken) ODER Wörterbücher mit Text-Schlüsseln.
	    * Keine Zahlen als Schlüssel in Wörterbüchern, keine Instanzen, keine Color3/Vector3, kein NaN.
	- Wer das Schema ändert (Feld umbenennen, Bedeutung ändern), erhöht SCHEMA_VERSION und
	  schreibt einen Migrationsschritt in src/server/Data/Migrations.luau.
	  Nur neue Felder mit Standardwert brauchen KEINE neue Version (werden beim Laden ergänzt).
]]

local Profile = {}

--- Version des Schemas. Siehe src/server/Data/Migrations.luau.
Profile.SCHEMA_VERSION = 1

--- Team-Grösse im Kampf.
Profile.TEAM_SIZE = 3

--- Standardwerte für neue Profile. Der Server überschreibt sie beim Anlegen mit den
--- Werten aus Shared.Config (siehe src/server/Data/DataConfig.luau), falls vorhanden.
Profile.DEFAULT_INVENTORY_SLOTS = 1000 -- = Config.Draw.inventory.startSlots (13.12.2026: 1000, davor 100, bis 07.12.2026: 50)
Profile.DEFAULT_COMPANION_SLOTS = 3 -- = Config.Companions.freeSlots
Profile.DEFAULT_VICTORY_ANIMATION = "RoarShockwave" -- = Config.Battle.defaultVictoryAnimationId
Profile.DEFAULT_START_WORLD = "Trias" -- = Config.Worlds.startWorld (Rebirth/Welten 07.12.2026)
--- Eier statt Packs 09.12.2026: Münzen eines neuen Profils (= Config/Eggs.luau startCoins; Server liest den Wert dort).
Profile.DEFAULT_START_COINS = 300

---------------------------------------------------------------------------
-- Typen
---------------------------------------------------------------------------

--- Ein Dino im Besitz eines Spielers. Jeder Dino ist eine eigene Instanz.
export type DinoInstance = {
	--- Eindeutige, vom Server erzeugte ID (32 Hex-Zeichen). Zugleich der Schlüssel in `dinos`.
	--- Bleibt beim Handel gleich: derselbe Dino hat bei jedem Besitzer dieselbe uid.
	uid: string,
	--- Dino-ID ("TyrannosaurusRex") oder Hybrid-ID ("Rexatops").
	dinoId: string,
	--- Varianten-ID: None, Gold, Diamond, Shadow, Neon, Galaxy, Rainbow.
	variant: string,
	level: number,
	--- XP innerhalb des aktuellen Levels (ganze Zahl >= 0). Die Kurve gehört dem Level-System.
	xp: number,
	--- true = fossilisiert (Prestige).
	fossilized: boolean,
	paid: boolean?, -- 15.12.2026: mit Robux geöffnet (bleibt beim Rebirth)
	isHybrid: boolean,
	--- Server-Unixzeit, zu der DIESER Spieler den Dino bekommen hat.
	obtainedAt: number,
	--- Vom Spieler gesetzter Schutz (Favorit): kann nicht verkauft, fusioniert oder gehandelt werden.
	--- nil = nicht geschützt.
	locked: boolean?,
	--- Vom Daten-Dienst gesetzt, solange der Dino in einem laufenden Handel steckt (Trade-ID).
	--- Solange gesetzt: nicht entfernbar, nicht veränderbar, nicht in Team/Begleiter/Park setzbar.
	tradeId: string?,
	--- Sicherheit C2 08.12.2026: true = dieser Spieler hat den Dino über den Handel bekommen (ProfileOps.applyTrade).
	--- Zählt nicht für die Bestenlisten "Seltenster Dino" und "Höchstes Dino-Level". nil = selbst erhalten.
	--- Neues optionales Feld ohne Schema-Version (fehlt = nil).
	traded: boolean?,
	--- 13.12.2026: Ei, aus dem der Dino gezogen wurde (z. B. "Trias_4"); bestimmt mit Shared.Data.getDinoStatFactor
	--- die Stärke (besseres Ei = stärker, ausser Gewöhnlich). nil = alter Dino, Hybrid, Belohnung.
	--- 22.12.2026: "Grow_<Zeitalter>" = Gratis-Dino, wächst mit dem Spieler mit und bleibt beim Rebirth (Eggs.growAge).
	egg: string?,
}

--- Ein vorbereiteter, noch nicht abgeschlossener Handel (siehe docs/speichern.md).
export type PendingTrade = {
	partnerUserId: number,
	--- uids, die dieser Spieler abgibt.
	give: { string },
	--- Anzahl Dinos, die dieser Spieler bekommt (reserviert Inventarplätze).
	receiveCount: number,
	createdAt: number,
}

--- Ein Dino im Park. Der Platz-Schlüssel ist ein Text (z. B. "p1"). x/z/rotation sind frei
--- für das Park-System (Anordnung).
export type ParkPlacement = {
	uid: string,
	x: number?,
	z: number?,
	rotation: number?,
}

export type Park = {
	placements: { [string]: ParkPlacement },
}

--- Lexikon: gefundene Kombinationen aus Dino-/Hybrid-ID und Variante.
--- lexicon.dinos["TyrannosaurusRex"]["Gold"] == true
export type Lexicon = {
	dinos: { [string]: { [string]: boolean } },
	hybrids: { [string]: { [string]: boolean } },
}

--- Kampf- und Glückswerte.
export type BattleRecord = {
	--- Gesamtsiege (Bestenliste "Meiste Siege").
	wins: number,
	losses: number,
	--- Aktuelle Siegesserie (Serien-Glück). Eine Niederlage setzt sie auf 0.
	winStreak: number,
	bestWinStreak: number,
	--- Siege, die für das erspielte Glück zählen (Luck.luckPerWin). Kann von `wins` abweichen,
	--- z. B. zählen Boss-Raids fürs Glück, aber nicht für die Serie.
	luckWins: number,
	--- Tageszähler für belohnte Kämpfe (Config.Battle.dailyLimits). Neu seit 07.12.2026.
	daily: BattleDaily,
}

--- Tageszähler. Bei einem neuen UTC-Tag (day = os.time() // 86400) setzt BattleService alles auf 0.
export type BattleDaily = {
	day: number,
	--- Belohnte 1v1 gegen echte Spieler: [tostring(userId)] = Anzahl.
	pairs: { [string]: number },
	--- Belohnte 1v1 gegen Bots.
	bot: number,
	--- Belohnte Boss-Raids.
	raid: number,
}

export type SeasonPass = {
	--- ID der Saison, zu der dieser Fortschritt gehört ("" = noch keine).
	seasonId: string,
	xp: number,
	premium: boolean,
	--- Eingelöste Stufen (Liste von Stufen-Nummern) je Spur.
	claimedFree: { number },
	claimedPremium: { number },
}

export type Potion = {
	--- Server-Unixzeit, bis zu der der Trank wirkt (0 = nie aktiv gewesen).
	expiresAt: number,
	--- Noch nicht benutzte Tränke im Vorrat.
	stock: number,
}

export type Tutorial = {
	step: number,
	completed: boolean,
	flags: { [string]: boolean },
}

export type FossilTrophy = {
	dinoId: string,
	variant: string,
	isHybrid: boolean,
	fossilizedAt: number,
}

export type SettingValue = string | number | boolean

--- Spielzeit-Belohnungen (PlaytimeService, fast-paced 07.12.2026). Neu seit 07.12.2026.
--- Welle E 08.12.2026: pro Server-Sitzung statt pro UTC-Tag. `day` ist jetzt die Sitzungs-ID (os.time() beim
--- Start der Sitzung). Eine Sitzung läuft weiter, wenn der Spieler binnen
--- Config.PlaytimeRewards.session.resumeSeconds zurückkommt (Server-Absturz, kurzes Neu-Beitreten), sonst beginnt
--- eine neue (kein Gewinn durch Neu-Beitreten: Sekunden und Abgeholtes gehören zur Sitzung).
export type Playtime = {
	--- Sitzungs-ID (os.time() beim Start), zu der seconds und claimed gehören (0 = noch nie gezählt).
	--- Vor Welle E: UTC-Tag (os.time() // 86400); solche Werte gelten beim Laden als alte Sitzung.
	day: number,
	--- Aktive Spielsekunden in dieser Sitzung.
	seconds: number,
	--- Abgeholte Belohnungen der Sitzung (Liste der `minutes`-Werte aus Config.PlaytimeRewards.rewards).
	claimed: { number },
	--- Welle E 08.12.2026: Server-Unixzeit der letzten gezählten Sekunde (bei jedem Speichern der Sekunden).
	--- nil = älteres Profil (beim Laden neue Sitzung).
	lastSeen: number?,
	--- Münzen-Wirtschaft 08.12.2026: aktive Spielsekunden über ALLE Tage zusammen (setzt sich nie zurück, auch
	--- nicht beim Rebirth). Für einmalige Meilensteine (Config.PlaytimeRewards.milestones, z. B. Auto-Ziehen nach
	--- 60 Min.). Zählt erst ab diesem Stand; ältere Profile starten mit den Sekunden des laufenden Tages.
	total: number,
}

--- Eintrag im Abhol-Fach (Belohnungen, die noch nicht ausgeliefert sind). Gleichartige Einträge werden
--- zusammengelegt (gleiche Art + Seltenheit / Trank-ID / Gamepass). Neu seit 07.12.2026.
export type MailboxEntry = {
	--- "Dino" | "Potion" | "Boost" | "Currency" | "Coins" (wie Config.PlaytimeRewards; Coins seit Welle E,
	--- Menge in amount; SessionPass kommt nie ins Fach, er gilt nur in der Sitzung).
	kind: string,
	--- Dino: Seltenheit und Anzahl.
	rarity: string?,
	count: number?,
	--- Potion: Trank-ID. Boost: Gamepass-Schlüssel. Beide: Wirkzeit in Sekunden (summiert).
	potionId: string?,
	passKey: string?,
	seconds: number?,
	--- Currency: Menge.
	amount: number?,
	--- Dino (mega fast-paced 08.12.2026): true = beim Rebirth zurückgelegter Gratis-Dino. Wird beim Ausliefern
	--- NICHT wieder als Gratis-Dino gemerkt (überlebt genau einen Rebirth). Eigener Eintrag (nicht mit neuen
	--- Belohnungen zusammengelegt).
	returned: boolean?,
	--- Dino (Welle B 08.12.2026): feste Variante (sonst "None").
	variant: string?,
	--- Dino (Welle B 08.12.2026): Wochen-Champion-Gewinn "<Woche>_<Liste>" (LeaderboardService/Weekly.luau). Eigener
	--- Eintrag (nie zusammengelegt), Art aus allen Welten, kein Gratis-Dino für den Rebirth.
	champion: string?,
}

--- Rebirth des ganzen Kontos (RebirthService, Config/Rebirth.luau). Neu seit 07.12.2026.
export type RebirthRecord = {
	--- Anzahl Rebirths (Rebirth-Faktor (1 + luckFactorPerRebirth) ^ count, Deckel Luck.capFor(count)).
	--- Bestenliste "Rebirths".
	count: number,
	--- Server-Unixzeit des letzten Rebirths (0 = nie).
	lastAt: number,
	--- Summe aller bezahlten Rebirth-Preise (Fossilien, Statistik).
	spent: number,
	--- mega fast-paced 08.12.2026: Glücks-Züge im laufenden Durchgang (Karten aus Ziehungen am Portal, ohne Packs).
	--- Erspieltes Glück = Luck.startLuckFor(count) + Glücks-Siege × Luck.luckPerWin + draws × Luck.luckPerDraw
	--- (Start-Glück seit Welle E 08.12.2026, aus count berechnet, kein eigenes Feld). Rebirth setzt draws auf 0.
	draws: number,
	--- mega fast-paced 08.12.2026: UIDs der Gratis-Dinos aus der Spielzeit in diesem Durchgang (PlaytimeService).
	--- Beim Rebirth kommen die noch vorhandenen zurück in den Briefkasten (mailbox, returned = true).
	--- Welle E 08.12.2026: Dinos bleiben beim Rebirth, darum keine Rückgabe mehr; Rebirth leert die Liste nur.
	--- Seit Welle E gibt die Spielzeit keine Gratis-Dinos mehr, die Liste bleibt meist leer.
	gifts: { string },
	--- Welle D 08.12.2026 (Config/Traits.luau): gewählte Traits { [TraitId] = Stapel }. Bleiben für immer
	--- (Rebirth ändert sie nie). Wirkung nur über Traits.getBonuses (Deckel dort).
	traits: { [string]: number },
	--- Offenes Angebot (vom Server gewürfelt, gespeichert, damit Rejoin nicht neu würfelt). Leer = keins.
	--- Solange es offen ist, sperrt der RebirthService den nächsten Rebirth (Code "traitPending").
	pendingTraitOffer: { string },
	--- Anzahl gewählter Traits (Statistik, Nachholen: Rebirths ohne Wahl = count - traitPicks).
	traitPicks: number,
}

--- Freigeschaltete Welten (Portale, Config/Worlds.luau). Neu seit 07.12.2026.
--- Eier statt Packs 09.12.2026: VERALTET. Offen ist ein Zeitalter jetzt über ageProgress (Boss besiegt,
--- Config/Eggs.luau isAgeOpen). Das Feld bleibt für alte Leser; es enthält nur noch Zeitalter-IDs (Start "Trias"),
--- alte Etappen-IDs ("Trias_2" …) fallen beim Laden weg.
export type WorldsRecord = {
	--- Offene Zeitalter-IDs (veraltet, siehe oben). Ein Rebirth setzt auf { Worlds.startStage } = { "Trias" } zurück.
	unlocked: { string },
}

export type Profile = {
	schemaVersion: number,
	createdAt: number,
	lastJoinAt: number,

	--- Sammlung / Inventar: uid -> Dino.
	dinos: { [string]: DinoInstance },
	--- Anzahl Inventarplätze (schrumpft nie).
	inventorySlots: number,

	--- Kampf-Team: bis zu TEAM_SIZE uids, ohne Lücken, ohne Doppelte.
	team: { string },
	--- Begleiter: uids, höchstens companionSlots.
	companions: { string },
	companionSlots: number,

	park: Park,
	lexicon: Lexicon,
	battle: BattleRecord,

	--- Zweitwährung "Fossilien" (ganze Zahl, nie negativ). Labor, Rebirth, Spezial-Packs. Bleibt beim Rebirth.
	currency: number,
	--- Münzen-Wirtschaft 08.12.2026: Hauptwährung "Münzen" (ganze Zahl, nie negativ). Aus Verkauf, Kämpfen und
	--- Pets. Nur über Data.addCoins/spendCoins ändern. Der Rebirth setzt sie auf 0 (Welle E 08.12.2026: die Dinos
	--- bleiben, nur ihr Level geht auf 1).
	coins: number,
	--- Münzen-Wirtschaft 08.12.2026: dauerhaft freigeschaltete Wirkungen, die KEIN Gamepass-Besitz sind
	--- (Schlüssel -> true). "AutoOpen" = Auto-Ziehen gratis nach 60 Min. Spielzeit (PlaytimeService).
	--- Bleiben beim Rebirth. Nur über Data.setUnlock ändern.
	unlocks: { [string]: boolean },

	seasonPass: SeasonPass,
	--- Tränke: Trank-ID (z. B. "Luck") -> Zustand.
	potions: { [string]: Potion },

	--- Verarbeitete Dev-Product-Käufe (PurchaseId), älteste zuerst, begrenzte Länge.
	receipts: { string },

	--- Einstellungen des Spielers. settings.victoryAnimation = gewählte Siegesanimation.
	settings: { [string]: SettingValue },
	tutorial: Tutorial,

	--- Zahlen für Bestenlisten und Statistik (highestLevel, rarityScore, totalDraws, ...).
	--- Welle B 08.12.2026: auch packsOpened, coinsEarned, bestRarityScore (Bestenlisten).
	stats: { [string]: number },

	--- Fossil-Trophäen (eine pro fossilisiertem Dino).
	fossilTrophies: { FossilTrophy },
	--- Sonstige permanente Trophäen: Trophäen-ID -> Unixzeit des Erhalts.
	trophies: { [string]: number },

	--- Vom Daten-Dienst verwaltet: vorbereitete Handel, Trade-ID -> Eintrag.
	pendingTrades: { [string]: PendingTrade },

	--- Spielzeit-Belohnungen (PlaytimeService, fast-paced 07.12.2026). Neu seit 07.12.2026.
	playtime: Playtime,
	--- Abhol-Fach: verdiente, noch nicht ausgelieferte Belohnungen (PlaytimeService). Neu seit 07.12.2026.
	mailbox: { MailboxEntry },

	--- Rebirth (RebirthService). Neu seit 07.12.2026.
	rebirth: RebirthRecord,
	--- Offene Welten (RebirthService schaltet frei, DrawService prüft). Neu seit 07.12.2026.
	--- Eier statt Packs 09.12.2026: veraltet, siehe WorldsRecord und ageProgress.
	worlds: WorldsRecord,
	--- Eier statt Packs 09.12.2026 (AgeService, Config/Eggs.luau): Fortschritt je Zeitalter im laufenden Durchgang,
	--- Zeitalter-ID -> 0..4 (0 nichts, 1..3 Trainer 1..3 besiegt, 4 Boss besiegt = nächstes Zeitalter offen).
	--- Fehlende Zeitalter gelten als 0. Nur über Data.recordAgeFight ändern; der Rebirth leert die Tabelle.
	ageProgress: { [string]: number },

	--- Reserve für spätere Systeme (ein Unterschlüssel pro System, nur JSON-taugliche Werte).
	--- Welle E 08.12.2026 in extra.Shop: slotUpgrades (gekaufte "Mehr Platz"-Stufen, Draw.inventory.slotUpgrade),
	--- traitRerolls (gespeichertes Neu-Würfeln, höchstens Monetization.traitReroll.maxStock), neben rebirthSkips.
	extra: { [string]: any },
}

export type DefaultOverrides = {
	inventorySlots: number?,
	companionSlots: number?,
	victoryAnimation: string?,
	--- Eier statt Packs 09.12.2026: Start-Münzen (Server: Config/Eggs.luau startCoins).
	startCoins: number?,
}

---------------------------------------------------------------------------
-- Standardprofil
---------------------------------------------------------------------------

--- Erzeugt ein neues, leeres Profil. Jeder Aufruf liefert eine eigene Tabelle.
function Profile.createDefault(now: number?, overrides: DefaultOverrides?): Profile
	local timestamp: number = now or os.time()
	local custom: DefaultOverrides = overrides or {}

	local profile: Profile = {
		schemaVersion = Profile.SCHEMA_VERSION,
		createdAt = timestamp,
		lastJoinAt = timestamp,

		dinos = {},
		inventorySlots = custom.inventorySlots or Profile.DEFAULT_INVENTORY_SLOTS,

		team = {},
		companions = {},
		companionSlots = custom.companionSlots or Profile.DEFAULT_COMPANION_SLOTS,

		park = {
			placements = {},
		},
		lexicon = {
			dinos = {},
			hybrids = {},
		},
		battle = {
			wins = 0,
			losses = 0,
			winStreak = 0,
			bestWinStreak = 0,
			luckWins = 0,
			daily = {
				day = 0,
				pairs = {},
				bot = 0,
				raid = 0,
			},
		},

		currency = 0,
		-- Münzen-Wirtschaft 08.12.2026: neue Felder mit Standardwert (reconcile ergänzt sie, keine neue Version).
		-- Eier statt Packs 09.12.2026: neue Profile starten mit Eggs.startCoins (kein Gratis-Ziehen mehr).
		coins = custom.startCoins or Profile.DEFAULT_START_COINS,
		unlocks = {},

		seasonPass = {
			seasonId = "",
			xp = 0,
			premium = false,
			claimedFree = {},
			claimedPremium = {},
		},
		potions = {},

		receipts = {},

		settings = {
			victoryAnimation = custom.victoryAnimation or Profile.DEFAULT_VICTORY_ANIMATION,
		},
		tutorial = {
			step = 0,
			completed = false,
			flags = {},
		},

		stats = {
			highestLevel = 0,
			rarityScore = 0,
			totalDraws = 0,
			fusions = 0,
			tradesCompleted = 0,
			fossilized = 0,
			-- Welle B 08.12.2026 (Packs, B1): geöffnete Packs (gekauft und geschenkt), Bestenliste "Meiste geöffnete
			-- Packs". DrawService erhöht über Data.incrementStat. Bleibt beim Rebirth (wie alle stats).
			packsOpened = 0,
			-- Welle B 08.12.2026 (Bestenlisten, B2): alle je gutgeschriebenen Münzen (ProfileOps.addCoins zählt mit,
			-- Ausgeben und Rebirth senken ihn nicht), Bestenliste "Meiste Münzen".
			coinsEarned = 0,
			-- Welle B 08.12.2026 (Bestenlisten, B2): Punktzahl des seltensten je besessenen Dinos
			-- (Config/Leaderboards.rarestScore, LeaderboardService setzt per Data.setStatMax), Bestenliste
			-- "Seltenster Dino". Bleibt beim Rebirth.
			bestRarityScore = 0,
		},

		fossilTrophies = {},
		trophies = {},

		pendingTrades = {},

		-- fast-paced 07.12.2026: neue Felder mit Standardwert (reconcile ergänzt sie, keine neue Version).
		playtime = {
			day = 0,
			seconds = 0,
			claimed = {},
			total = 0, -- Münzen-Wirtschaft 08.12.2026: Spielzeit über alle Tage
		},
		mailbox = {},

		-- Rebirth/Welten 07.12.2026: neue Felder mit Standardwert (reconcile ergänzt sie, keine neue Version).
		-- Bestehende Profile: RebirthService öffnet beim Laden sofort alle Welten, deren Schwelle ihr Glück erreicht.
		rebirth = {
			count = 0,
			lastAt = 0,
			spent = 0,
			draws = 0,
			gifts = {},
			traits = {},
			pendingTraitOffer = {},
			traitPicks = 0,
		},
		worlds = {
			unlocked = { Profile.DEFAULT_START_WORLD },
		},
		-- Eier statt Packs 09.12.2026: neues Feld mit Standardwert (reconcile ergänzt es, keine neue Version).
		ageProgress = {},

		extra = {},
	}
	return profile
end

---------------------------------------------------------------------------
-- Kleine Lese-Helfer (ändern nichts; auch für den Client)
---------------------------------------------------------------------------

--- true, wenn der Dino gerade in einem Handel steckt.
function Profile.isInTrade(dino: DinoInstance): boolean
	return dino.tradeId ~= nil
end

--- true, wenn der Dino frei verfügbar ist (kein Handel, kein Spieler-Schutz).
function Profile.isFree(dino: DinoInstance): boolean
	return dino.tradeId == nil and dino.locked ~= true
end

--- true, wenn die Kombination im Lexikon steht.
function Profile.lexiconHas(profile: Profile, dinoId: string, variant: string, isHybrid: boolean): boolean
	local book = if isHybrid then profile.lexicon.hybrids else profile.lexicon.dinos
	local entry = book[dinoId]
	return entry ~= nil and entry[variant] == true
end

--- Anzahl Dinos im Inventar (zählt durch; auf dem Server besser Data.getDinoCount nehmen).
function Profile.countDinos(profile: Profile): number
	local count = 0
	for _ in profile.dinos do
		count += 1
	end
	return count
end

return Profile
