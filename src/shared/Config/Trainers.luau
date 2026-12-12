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
	- Teams sind FEST: dieselben Dinos, Level und dasselbe Können in jedem Durchgang (werden mit Rebirths NICHT
	  stärker). Arten aus den Eiern des eigenen Zeitalters (Eggs.forAge), Seltenheit aus Eggs.rarityPlan.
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
--- (nach Level, Variante und Ei-Bonus; Tempo bleibt). Der Kampfwert ist linear in diesen Werten, also ×0,7.
--- Gilt im Kampf (BattleService.buildBotFighters, Feld statScale). 1.0 = aus.
Trainers.statMultiplier = 0.7

Trainers.fights = {
	Trias = {
		{ step = 1, id = "Trias_T1", kind = "Trainer", name = "Wanderin Mila",
			team = {
				{ dinoId = "Melanorosaurus", level = 1, variant = "None" },
				{ dinoId = "Mussaurus", level = 1, variant = "None" },
				{ dinoId = "Melanorosaurus", level = 1, variant = "None" },
			},
			skill = 0.05, reward = { coins = 800, fossils = 0 } },
		{ step = 2, id = "Trias_T2", kind = "Trainer", name = "Knochensucher Theo",
			team = {
				{ dinoId = "Mussaurus", level = 15, variant = "None" },
				{ dinoId = "Eudimorphodon", level = 15, variant = "None" },
				{ dinoId = "Coelophysis", level = 15, variant = "None" },
			},
			skill = 0.15, reward = { coins = 3000, fossils = 20 } },
		{ step = 3, id = "Trias_T3", kind = "Trainer", name = "Fährtenleserin Jola",
			team = {
				{ dinoId = "Eudimorphodon", level = 20, variant = "None" },
				{ dinoId = "Coelophysis", level = 20, variant = "None" },
				{ dinoId = "Liliensternus", level = 20, variant = "None" },
			},
			skill = 0.25, reward = { coins = 10000, fossils = 50 } },
		{ step = 4, id = "Trias_Boss", kind = "Boss", name = "Sandfürst Raskor",
			team = {
				{ dinoId = "Herrerasaurus", level = 25, variant = "None" },
				{ dinoId = "Ichthyosaurus", level = 25, variant = "None" },
				{ dinoId = "Postosuchus", level = 25, variant = "None" },
			},
			skill = 0.35, reward = { coins = 15000, fossils = 250 } },
	},
	Jura = {
		{ step = 1, id = "Jura_T1", kind = "Trainer", name = "Farnläufer Nils",
			team = {
				{ dinoId = "Monolophosaurus", level = 75, variant = "None" },
				{ dinoId = "Sinraptor", level = 75, variant = "None" },
				{ dinoId = "Ceratosaurus", level = 75, variant = "None" },
			},
			skill = 0.3, reward = { coins = 20000, fossils = 0 } },
		{ step = 2, id = "Jura_T2", kind = "Trainer", name = "Waldhüterin Brina",
			team = {
				{ dinoId = "Yangchuanosaurus", level = 85, variant = "None" },
				{ dinoId = "Plesiosaurus", level = 85, variant = "None" },
				{ dinoId = "Brontosaurus", level = 85, variant = "None" },
			},
			skill = 0.35, reward = { coins = 60000, fossils = 60 } },
		{ step = 3, id = "Jura_T3", kind = "Trainer", name = "Kletterer Tamo",
			team = {
				{ dinoId = "Mamenchisaurus", level = 85, variant = "None" },
				{ dinoId = "Megalosaurus", level = 85, variant = "None" },
				{ dinoId = "Supersaurus", level = 85, variant = "None" },
			},
			skill = 0.4, reward = { coins = 160000, fossils = 150 } },
		{ step = 4, id = "Jura_Boss", kind = "Boss", name = "Urwaldkönigin Selvara",
			team = {
				{ dinoId = "Archaeopteryx", level = 85, variant = "None" },
				{ dinoId = "Torvosaurus", level = 85, variant = "None" },
				{ dinoId = "Allosaurus", level = 85, variant = "None" },
			},
			skill = 0.45, reward = { coins = 250000, fossils = 600 } },
	},
	Kreide = {
		{ step = 1, id = "Kreide_T1", kind = "Trainer", name = "Klippenspringer Odo",
			team = {
				{ dinoId = "Ouranosaurus", level = 165, variant = "None" },
				{ dinoId = "Pachycephalosaurus", level = 165, variant = "None" },
				{ dinoId = "Velociraptor", level = 165, variant = "None" },
			},
			skill = 0.45, reward = { coins = 300000, fossils = 0 } },
		{ step = 2, id = "Kreide_T2", kind = "Trainer", name = "Sumpfjägerin Wanja",
			team = {
				{ dinoId = "Baryonyx", level = 170, variant = "None" },
				{ dinoId = "Deinocheirus", level = 170, variant = "None" },
				{ dinoId = "Therizinosaurus", level = 170, variant = "None" },
			},
			skill = 0.5, reward = { coins = 800000, fossils = 150 } },
		{ step = 3, id = "Kreide_T3", kind = "Trainer", name = "Hornreiter Ferro",
			team = {
				{ dinoId = "Carnotaurus", level = 175, variant = "None" },
				{ dinoId = "Kronosaurus", level = 175, variant = "None" },
				{ dinoId = "Triceratops", level = 175, variant = "None" },
			},
			skill = 0.55, reward = { coins = 2000000, fossils = 400 } },
		{ step = 4, id = "Kreide_Boss", kind = "Boss", name = "Kreidekaiser Dravon",
			team = {
				{ dinoId = "Pteranodon", level = 175, variant = "None" },
				{ dinoId = "Ankylosaurus", level = 175, variant = "None" },
				{ dinoId = "Spinosaurus", level = 175, variant = "None" },
			},
			skill = 0.6, reward = { coins = 2500000, fossils = 1500 } },
	},
	Eiszeit = {
		{ step = 1, id = "Eiszeit_T1", kind = "Trainer", name = "Schneeläuferin Kaja",
			team = {
				{ dinoId = "Chalicotherium", level = 265, variant = "None" },
				{ dinoId = "Megaloceros", level = 265, variant = "None" },
				{ dinoId = "Direwolf", level = 265, variant = "None" },
			},
			skill = 0.6, reward = { coins = 3000000, fossils = 0 } },
		{ step = 2, id = "Eiszeit_T2", kind = "Trainer", name = "Fellhändler Bjarn",
			team = {
				{ dinoId = "Megalania", level = 275, variant = "None" },
				{ dinoId = "Thylacoleo", level = 275, variant = "None" },
				{ dinoId = "Gigantopithecus", level = 275, variant = "None" },
			},
			skill = 0.65, reward = { coins = 8000000, fossils = 400 } },
		{ step = 3, id = "Eiszeit_T3", kind = "Trainer", name = "Gletscherwächterin Runa",
			team = {
				{ dinoId = "WoollyRhino", level = 285, variant = "None" },
				{ dinoId = "Cryolophosaurus", level = 285, variant = "None" },
				{ dinoId = "Megatherium", level = 285, variant = "None" },
			},
			skill = 0.7, reward = { coins = 20000000, fossils = 1000 } },
		{ step = 4, id = "Eiszeit_Boss", kind = "Boss", name = "Frostherr Hrimor",
			team = {
				{ dinoId = "Andrewsarchus", level = 285, variant = "None" },
				{ dinoId = "DireBear", level = 285, variant = "None" },
				{ dinoId = "Mammoth", level = 285, variant = "None" },
			},
			skill = 0.75, reward = { coins = 25000000, fossils = 4000 } },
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
