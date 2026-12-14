--!strict
--[[
	Trainers.luau – Trainer und Bosse je Zeitalter (Eier statt Packs 09.12.2026).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Trainers = require(game:GetService("ReplicatedStorage").Shared.Config.Trainers)

	Ablauf (docs/systeme/Trainer.md):
	- Jedes Zeitalter (Config/Eggs.luau ageOrder) hat 3 Trainer (step 1..3) und 1 Boss (step 4). Sie kommen
	  NACHEINANDER: kämpfen darf man nur gegen Eggs.nextFight(profile.ageProgress, Zeitalter).
	- Ein Sieg setzt profile.ageProgress[Zeitalter] = step (AgeService.recordFightWin). Der Fortschritt öffnet Eier
	  (Eggs.unlockStepBySlot) und der Boss das nächste Zeitalter (Eggs.isAgeOpen). Ein Rebirth setzt alles zurück.
	- Teams sind FEST: dieselben Dinos, Level und dasselbe Können in jedem Durchgang. Seit 13.12.2026 werden sie mit
	  jedem Rebirth stärker (Trainers.rebirthScale) und je Zeitalter zusätzlich (Trainers.ageScale), siehe statScaleFor. Arten aus den Eiern des eigenen Zeitalters (Eggs.forAge), Seltenheit aus Eggs.rarityPlan.
	- Kampf: Modus "Trainer" (Config/Battle.luau modes), PvE gegen einen Bot mit `team` und `skill`
	  (BattleService/Bot.luau). Remote Battle.StartTrainer(age, step).

	Felder je Kampf:
	  step    1..3 Trainer, 4 Boss (= Eggs.BOSS_STEP)
	  id      "<Zeitalter>_T<step>" bzw. "<Zeitalter>_Boss"
	  kind    "Trainer" | "Boss"
	  name    Anzeigename (frei erfunden)
	  team    3 Dinos { dinoId, level, variant } (Battle.teamSize)
	  skill   Können des Bots 0..1 (Bot.profile: verpasste Spezial-Kreise, Perfekt-Anteil, Block-Chance)
	  reward  Einmal-Belohnung beim Sieg { coins, fossils }, zusätzlich zur normalen Sieg-Belohnung eines Bot-Kampfs

	KALIBRIERUNG (Stand 09.12.2026, Tabelle und Rechnung in docs/systeme/Trainer.md):
	- Mass: Kampfwert des Teams (Summe Data.getCombatRating × Stärke-Bonus des Heim-Eis, Eggs.statBonusOf) ×
	  Können-Faktor f(skill) (0,81 bei skill 0,05 … 1,0 bei 0,5 … 1,19 bei 0,75). Im Kampf nacheinander (K.O.,
	  dann der Nächste) entscheidet ungefähr die Summe der Kampfwerte.
	- Trias Trainer 1 = 0,82 × drei Gewöhnliche aus Trias_1 auf Level 1 (gut schaffbar für den Start).
	- Danach jeder Kampf schwerer: Trainer ×1,2, Boss ×1,35–1,5, erster Trainer eines neuen Zeitalters ×1,1 über
	  dem Boss davor. Trias steigt schneller (×3 / ×1,8 / ×1,8), weil der Spieler dort am schnellsten stärker wird
	  (Glück am Deckel nach 2 Siegen, Selten-Chance 50 %, erste Level).
	- Level steigen im Zeitalter nie. Neue Zeitalter beginnen mit tieferen Seltenheiten und darum höheren Leveln.
	Alle Werte OFFEN (Start-Vorschlag). STUDIO-TEST: Trias Trainer 1 mit 3 Dinos aus Trias_1 auf Level 1.
	12.12.2026: ZEITALTER-FAKTOR (Config/Eggs.luau ageStatBonus, seit 13.12.2026 ×12,5 je Zeitalter) und steiler Ei-Bonus
	(statBonusBySlot 1 / 1,7 / 2,9 / 5 / 3,5 / 6 / 8) machen Trainer UND Pets späterer Zeitalter und teurer Eier stärker.
	Trainer 1 = 3 × Boss davor (13.12.2026 mit ageScale, vorher 1,1 ×): mit den alten Pets geht höchstens Trainer 1,
	der Rest mit den neuen. Die Teams
	hier sind unverändert; die Faktoren wirken über Eggs.statBonusOf. Tabelle: docs/systeme/Trainer.md 6.5.

	Belohnung (OFFEN): Münzen ≈ 2 × Preis des Münz-Eis, das der Sieg öffnet (Boss: 5 × Preis des ersten Eis im
	nächsten Zeitalter), Fossilien = Preis des Fossil-Eis, das der Sieg öffnet (Boss: Spezial-Ei).
]]

local Trainers = {}

export type TeamDino = {
	dinoId: string,
	level: number,
	variant: string,
}

export type Reward = {
	coins: number,
	fossils: number,
}

export type Fight = {
	step: number,
	id: string,
	--- "Trainer" | "Boss"
	kind: string,
	name: string,
	team: { TeamDino },
	skill: number,
	reward: Reward,
	--- Beim Laden ergänzt: Zeitalter-ID.
	age: string?,
}

--- 12.12.2026: Trainer und Bosse 30 % schwächer. Faktor auf HP, Angriff und Verteidigung jedes Trainer-Dinos
--- (nach Level, Variante und Ei-Bonus; Tempo bleibt). Der Kampfwert wächst mit der dritten Potenz (×0,7 → ×0,34).
--- Gilt im Kampf (BattleService.buildBotFighters, Feld statScale). 1.0 = aus.
--- 12.12.2026 (später): wieder 20 % stärker: 0,7 × 1,2 = 0,84 (also 16 % schwächer als ursprünglich).
Trainers.statMultiplier = 0.84

--- 13.12.2026 ("nach jedem Zeitalter, das man besiegt, müssen Trainer und Bosse mehr scalen"): Extra-Faktor auf den
--- Kampfwert aller Trainer und Bosse eines Zeitalters, zusätzlich zum Zeitalter-Faktor ihrer Arten
--- (Eggs.ageStatBonus ×12,5 je Zeitalter, wirkt wie bei den Pets). Gewählt, damit Trainer 1 jedes neuen Zeitalters
--- 3 × so stark ist wie der Boss davor (vorher ≈ 2 ×). Tabelle: docs/systeme/Trainer.md 6.5.
Trainers.ageScale = { Trias = 1, Jura = 1.32, Kreide = 1.39, Eiszeit = 2.29 } :: { [string]: number }

--- 13.12.2026 ("nach jedem Rebirth müssen die Trainer und Bosse mehr scalen"): Faktor auf den Kampfwert je Rebirth
--- (×1,5, also etwas mehr als das Glück, das je Rebirth ×1,25 wächst): 1 Rebirth ×1,5, 5 ×7,6, 10 ×58. Ab
--- rebirthScaleMaxCount Rebirths wächst er nicht mehr (sonst laufen die Werte über alle Grenzen).
Trainers.rebirthScale = 1.5
Trainers.rebirthScaleMaxCount = 30

--- 13.12.2026 ("Wenn man die Trainer besiegt, sollte man 40 % weniger Geld bekommen"): Faktor auf alle Münzen
--- eines Trainer- oder Boss-Siegs: die Einmal-Belohnung reward.coins (Trainers.rewardCoins, auch in der Anzeige
--- über AgeService) und die normale Sieg-Münzen des Kampfs (BattleService.grantRewards). Die reward-Werte unten
--- bleiben die Grundwerte. Fossilien, XP und Niederlagen ändern sich nicht. 1.0 = aus.
--- 13.12.2026 (später, Wunsch des Nutzers: "man bekommt wieder 40 % mehr Coins"): Kürzung zurückgenommen, 0.6 -> 1.0
Trainers.coinMultiplier = 1.0

--- 13.12.2026 (Wunsch des Nutzers: "wenn man gegen einen Boss oder Trainer verliert, 50 % vom Max-Gewinn und
--- nicht 10"): Niederlage gegen Trainer oder Boss = dieser Anteil der Sieg-Münzen desselben Kampfs (normale
--- Sieg-Münzen × coinMultiplier, ohne die Einmal-Belohnung). Sonst gilt Economy.coins "loss" (10 % eines Siegs).
--- Aufgeben oder nicht tippen gibt weiterhin nichts.
Trainers.lossCoinShare = 0.5

--- 14.12.2026 (Wunsch des Nutzers): Wiederholung eines besiegten Trainers/Bosses = 80 % seiner Einmal-Münzen
--- (Trainers.rewardCoins), Niederlage gegen Trainer oder Boss = 50 % davon. Beides zusätzlich zu den normalen
--- Kampf-Münzen und nur in belohnten Kämpfen (Tageslimit; Aufgeben gibt nichts). Fossilien nur beim ersten Sieg.
--- Gleicher Tag: Münzen ab Jura ×2 (vorher Jura 20k/60k/160k/250k, Kreide 300k/800k/2M/2,5M, Eiszeit 3M/8M/20M/25M).
Trainers.replayRewardShare = 0.8
Trainers.lossRewardShare = 0.5

--- Münzen der Einmal-Belohnung eines Kampfs nach Trainers.coinMultiplier (ganze Zahl, nie negativ).
function Trainers.rewardCoins(fight: any): number
	local reward = if type(fight) == "table" then fight.reward else nil
	local coins = if type(reward) == "table" then reward.coins else nil
	if type(coins) ~= "number" or coins ~= coins or coins <= 0 or coins == math.huge then
		return 0
	end
	return math.max(math.floor(coins * Trainers.coinMultiplier + 0.5), 0)
end

--[[
	Stärke-Faktor auf HP, Angriff und Verteidigung jedes Trainer-Dinos (BattleService: Feld statScale des Bots).
	Der Kampfwert wächst mit der dritten Potenz dieser Werte (Data.getCombatRating: × m³), darum die Kubikwurzel
	der Kampfwert-Faktoren: statMultiplier × (ageScale × rebirthScale^Rebirths)^(1/3).
]]
function Trainers.statScaleFor(age: string, rebirths: number?): number
	local count = if type(rebirths) == "number" and rebirths == rebirths then rebirths else 0
	count = math.clamp(math.floor(count), 0, Trainers.rebirthScaleMaxCount)
	local combat = (Trainers.ageScale[age] or 1) * Trainers.rebirthScale ^ count
	return Trainers.statMultiplier * combat ^ (1 / 3)
end

Trainers.fights = {
	Trias = {
		{ step = 1, id = "Trias_T1", kind = "Trainer", name = "Wanderin Mila",
			team = {
				{ dinoId = "GlutPlateosaurus", level = 1, variant = "None" },
				{ dinoId = "UrzeitWolf", level = 1, variant = "None" },
				{ dinoId = "VulkanEchse", level = 1, variant = "None" },
			},
			skill = 0.05, reward = { coins = 800, fossils = 0 } },
		{ step = 2, id = "Trias_T2", kind = "Trainer", name = "Knochensucher Theo",
			team = {
				{ dinoId = "SandRaptor", level = 15, variant = "None" },
				{ dinoId = "FeuerFlugsaurier", level = 15, variant = "None" },
				{ dinoId = "AscheCoelophysis", level = 15, variant = "None" },
			},
			skill = 0.15, reward = { coins = 3000, fossils = 20 } },
		{ step = 3, id = "Trias_T3", kind = "Trainer", name = "Fährtenleserin Jola",
			team = {
				{ dinoId = "KnochenRaptor", level = 20, variant = "None" },
				{ dinoId = "FeuerRaptor", level = 20, variant = "None" },
				{ dinoId = "GlutDilophosaurus", level = 20, variant = "None" },
			},
			skill = 0.25, reward = { coins = 10000, fossils = 50 } },
		{ step = 4, id = "Trias_Boss", kind = "Boss", name = "Sandfürst Raskor",
			team = {
				{ dinoId = "UrzeitHerrerasaurus", level = 25, variant = "None" },
				{ dinoId = "LavahornDinosaurier", level = 25, variant = "None" },
				{ dinoId = "Ignathor", level = 25, variant = "None" },
			},
			skill = 0.35, reward = { coins = 15000, fossils = 250 } },
	},
	Jura = {
		{ step = 1, id = "Jura_T1", kind = "Trainer", name = "Farnläufer Nils",
			team = {
				{ dinoId = "StachelRaptor", level = 75, variant = "None" },
				{ dinoId = "SumpfRauisuchier", level = 75, variant = "None" },
				{ dinoId = "GiftSalamander", level = 75, variant = "None" },
			},
			skill = 0.3, reward = { coins = 40000, fossils = 0 } },
		{ step = 2, id = "Jura_T2", kind = "Trainer", name = "Waldhüterin Brina",
			team = {
				{ dinoId = "Dornenechse", level = 85, variant = "None" },
				{ dinoId = "PanzerAmphibie", level = 85, variant = "None" },
				{ dinoId = "SchildkroetenDino", level = 85, variant = "None" },
			},
			skill = 0.35, reward = { coins = 120000, fossils = 60 } },
		{ step = 3, id = "Jura_T3", kind = "Trainer", name = "Kletterer Tamo",
			team = {
				{ dinoId = "SteinPanzerechse", level = 85, variant = "None" },
				{ dinoId = "Brontar", level = 85, variant = "None" },
				{ dinoId = "PanzerStegosaurus", level = 85, variant = "None" },
			},
			skill = 0.4, reward = { coins = 320000, fossils = 150 } },
		{ step = 4, id = "Jura_Boss", kind = "Boss", name = "Urwaldkönigin Selvara",
			team = {
				{ dinoId = "Spharion", level = 85, variant = "None" },
				{ dinoId = "Gorath", level = 85, variant = "None" },
				{ dinoId = "Terragorn", level = 85, variant = "None" },
			},
			skill = 0.45, reward = { coins = 500000, fossils = 600 } },
	},
	Kreide = {
		{ step = 1, id = "Kreide_T1", kind = "Trainer", name = "Klippenspringer Odo",
			team = {
				{ dinoId = "BlitzRaptor", level = 165, variant = "None" },
				{ dinoId = "GiftCeratops", level = 165, variant = "None" },
				{ dinoId = "SchattenRaptor", level = 165, variant = "None" },
			},
			skill = 0.45, reward = { coins = 600000, fossils = 0 } },
		{ step = 2, id = "Kreide_T2", kind = "Trainer", name = "Sumpfjägerin Wanja",
			team = {
				{ dinoId = "FelsTriceratops", level = 170, variant = "None" },
				{ dinoId = "EisenAnkylosaurus", level = 170, variant = "None" },
				{ dinoId = "Magmarok", level = 170, variant = "None" },
			},
			skill = 0.5, reward = { coins = 1600000, fossils = 150 } },
		{ step = 3, id = "Kreide_T3", kind = "Trainer", name = "Hornreiter Ferro",
			team = {
				{ dinoId = "DonnerPteranodon", level = 175, variant = "None" },
				{ dinoId = "Mammorok", level = 175, variant = "None" },
				{ dinoId = "StachelTriceratops", level = 175, variant = "None" },
			},
			skill = 0.55, reward = { coins = 4000000, fossils = 400 } },
		{ step = 4, id = "Kreide_Boss", kind = "Boss", name = "Kreidekaiser Dravon",
			team = {
				{ dinoId = "Ignarok", level = 175, variant = "None" },
				{ dinoId = "Hydragon", level = 175, variant = "None" },
				{ dinoId = "NachtSpinosaurus", level = 175, variant = "None" },
			},
			skill = 0.6, reward = { coins = 5000000, fossils = 1500 } },
	},
	Eiszeit = {
		{ step = 1, id = "Eiszeit_T1", kind = "Trainer", name = "Schneeläuferin Kaja",
			team = {
				{ dinoId = "FrostBison", level = 265, variant = "None" },
				{ dinoId = "EisNashorn", level = 265, variant = "None" },
				{ dinoId = "Eiswolf", level = 265, variant = "None" },
			},
			skill = 0.6, reward = { coins = 6000000, fossils = 0 } },
		{ step = 2, id = "Eiszeit_T2", kind = "Trainer", name = "Fellhändler Bjarn",
			team = {
				{ dinoId = "KristallEchse", level = 275, variant = "None" },
				{ dinoId = "FrostSaebelzahntiger", level = 275, variant = "None" },
				{ dinoId = "Frostgar", level = 275, variant = "None" },
			},
			skill = 0.65, reward = { coins = 16000000, fossils = 400 } },
		{ step = 3, id = "Eiszeit_T3", kind = "Trainer", name = "Gletscherwächterin Runa",
			team = {
				{ dinoId = "PanzerMammut", level = 285, variant = "None" },
				{ dinoId = "Schneeraptor", level = 285, variant = "None" },
				{ dinoId = "EisGolem", level = 285, variant = "None" },
			},
			skill = 0.7, reward = { coins = 40000000, fossils = 1000 } },
		{ step = 4, id = "Eiszeit_Boss", kind = "Boss", name = "Frostherr Hrimor",
			team = {
				{ dinoId = "Chimorax", level = 285, variant = "None" },
				{ dinoId = "FrostDrache", level = 285, variant = "None" },
				{ dinoId = "Mammutrex", level = 285, variant = "None" },
			},
			skill = 0.75, reward = { coins = 50000000, fossils = 4000 } },
	},
} :: { [string]: { Fight } }

--- Texte (Client und Server). {name} = Trainer-/Boss-Name, {age} = Zeitalter, {step} = Nummer.
Trainers.texts = {
	trainerLabel = "Trainer {step}",
	bossLabel = "Boss",
	--- Kurzer Hinweis am gesperrten Portal ins nächste Zeitalter (MapService-Haken, AgeService).
	gateLocked = "Besiege zuerst {name}, den Boss von {age}.",
	gateNotLoaded = "Dein Spielstand lädt noch.",
	wonTitle = "{name} besiegt!",
	bossWonBody = "{age} ist geschafft. Das nächste Zeitalter ist offen.",
	trainerWonBody = "Neue Eier sind offen.",
	allDone = "Alle Trainer und Bosse von {age} sind besiegt.",
}

---------------------------------------------------------------------------
-- Aufbau und Hilfen (Client und Server gleich, warten nie)
---------------------------------------------------------------------------

local byId: { [string]: Fight } = {}
for age, list in Trainers.fights do
	for _, fight in list do
		fight.age = age
		byId[fight.id] = fight
	end
	table.sort(list, function(a: Fight, b: Fight): boolean
		return a.step < b.step
	end)
end

--- Kampf eines Zeitalters (step 1..4) oder nil.
function Trainers.get(age: string, step: number): Fight?
	if type(age) ~= "string" or type(step) ~= "number" then
		return nil
	end
	local list = Trainers.fights[age]
	if list == nil then
		return nil
	end
	for _, fight in list do
		if fight.step == step then
			return fight
		end
	end
	return nil
end

--- Kampf nach ID ("Jura_T2", "Kreide_Boss") oder nil.
function Trainers.getById(id: string): Fight?
	return if type(id) == "string" then byId[id] else nil
end

--- Alle Kämpfe eines Zeitalters (step 1..4, sortiert). Unbekannt: leere Liste.
function Trainers.forAge(age: string): { Fight }
	return Trainers.fights[age] or {}
end

--- Anzeige-Bezeichnung: "Trainer 2" oder "Boss".
function Trainers.label(fight: Fight): string
	if fight.kind == "Boss" then
		return Trainers.texts.bossLabel
	end
	return Trainers.fill(Trainers.texts.trainerLabel, { step = fight.step })
end

--- Text mit Platzhaltern füllen (wie Worlds.fill).
function Trainers.fill(template: string, values: { [string]: any }?): string
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

return Trainers
