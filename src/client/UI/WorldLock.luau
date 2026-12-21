--!strict
--[[
	UI/WorldLock.luau – Zeitalter-Sperre und Fortschritt für die Anzeige im Client.

	Umbau "Eier statt Packs" (09.12.2026): Die Glücks-Schwellen und Etappen (I/II/III) der Welten entfallen. Ein
	Zeitalter (Trias, Jura, Kreide, Eiszeit) ist offen, wenn es Trias ist oder der Boss des vorigen Zeitalters besiegt
	ist; Eier gehen über die 3 Trainer und den Boss auf (Logik in Config/Eggs.luau). Dieses Modul liest nur die
	Spieler-Attribute, die der Server setzt (AgeService), und schickt nichts:
	    AgeProgress   Text "Trias:2,Jura:0,Kreide:0,Eiszeit:0" (0 nichts, 1..3 Trainer besiegt, 4 Boss besiegt)
	    UnlockedEggs  Text "Trias_1,Trias_2" (Eggs.encodeUnlocked)
	    Age           Zeitalter, in dem der Spieler steht (MapService; fehlt bei der alten Lobby)
	    Rebirths      Zahl der Rebirths (nur für onChanged)
	Der SERVER entscheidet (Kauf, Kampf, Reise). Fehlt AgeProgress (alter Server, Laden), gilt kein Zeitalter als
	gesperrt: lieber offen zeigen, was der Server dann ablehnt, als etwas Offenes fälschlich sperren.

	Der Name WorldLock bleibt (Verträge in docs/NEUBAU_BESTAND.md). Alle Funktionen nehmen eine Zeitalter-ID ("Jura"),
	eine alte Etappen-ID ("Jura_2") oder eine Ei-ID ("Jura_5"); gezählt wird das Zeitalter davor.

	    local WorldLock = require(Client.UI.WorldLock)
	    WorldLock.isLocked("Kreide")            -- true, solange der Jura-Boss nicht besiegt ist
	    WorldLock.lockedShort("Kreide")          -- "Erst nach dem Jura-Boss"
	    WorldLock.lockedBadge("Kreide")          -- "🔒 Jura-Boss"
	    WorldLock.progressText()                 -- "Kreide · Trainer 2" (aktuelles Zeitalter, nächster Kampf)
	    WorldLock.isEggUnlocked("Kreide_3")      -- Attribut UnlockedEggs, sonst aus AgeProgress
	    WorldLock.eggLockText("Kreide_3")        -- "Besiege Trainer 2 in Kreide"
	    local off = WorldLock.onChanged(function() ... end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Luck = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)

local WorldLock = {}

WorldLock.Eggs = Eggs

--- Spieler-Attribute (Vertrag mit AgeService / MapService, Brief "Eier statt Packs").
WorldLock.attributes = {
	progress = "AgeProgress",
	eggs = Eggs.ATTRIBUTE,
	age = "Age",
	rebirths = "Rebirths",
}

--- Texte (Platzhalter {age}, {prev}, {step}). Ersatz, falls Config/Trainers fehlt oder keinen Namen hat.
WorldLock.texts = {
	trainer = "Trainer {step}",
	boss = "Boss",
	lockedShort = "After the {prev} boss",
	lockedBadge = "🔒 {prev}-Boss",
	lockedLong = "Locked. {age} opens when you defeat the boss of {prev}.",
	lockedNotice = "{age} is still locked. Defeat the boss of {prev} first.",
	eggTrainer = "Defeat trainer {step} in {age}",
	eggBoss = "Defeat the boss of {age}",
	eggAge = "After the {prev} boss",
	progressTrainer = "{age} · Trainer {step}",
	progressBoss = "{age} · boss open",
	progressDone = "{age} · boss defeated",
	progressLocked = "{age} · locked",
}

--- Name des Moduls Config/Trainers (Agent C). Als Variable, damit der Aufruf dynamisch bleibt (Datei kann fehlen).
local TRAINERS_MODULE = "Trainers"

local localPlayer = Players.LocalPlayer
local trainersCache: any = nil
local trainersTried = false

--- Text mit Platzhaltern füllen ("{age}").
function WorldLock.fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		if key == "age" or key == "prev" then value = require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(value) end
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end))
end

--- Config/Trainers (verzögert, pcall). nil, solange die Datei fehlt.
function WorldLock.trainers(): any
	if trainersCache ~= nil or trainersTried then
		return trainersCache
	end
	trainersTried = true
	local module = ConfigFolder:FindFirstChild(TRAINERS_MODULE)
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			trainersCache = result
		else
			warn(`[WorldLock] Config/Trainers nicht geladen: {result}`)
		end
	end
	return trainersCache
end

--- Kampf eines Zeitalters (Config/Trainers.get) oder nil.
function WorldLock.fight(age: string, step: number): any
	local trainers = WorldLock.trainers()
	if trainers == nil or type(trainers.get) ~= "function" then
		return nil
	end
	local ok, def = pcall(trainers.get, age, step)
	if not ok or type(def) ~= "table" then
		return nil
	end
	-- 21.12.2026: in der Drachenwelt andere Trainer mit Drachen
	local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
	return trainers.view(def, Dragons.isActive(localPlayer))
end

--- Kurzer Name eines Kampfs: "Trainer 2" / "Boss" (mit Name aus Config/Trainers: "Trainer 2: Name").
function WorldLock.fightLabel(age: string?, step: number, withName: boolean?): string
	local base = if step >= Eggs.BOSS_STEP then WorldLock.texts.boss else WorldLock.fill(WorldLock.texts.trainer, { step = step })
	if withName and age ~= nil then
		local def = WorldLock.fight(age, step)
		if def and type(def.name) == "string" and def.name ~= "" then
			return `{base}: {def.name}`
		end
	end
	return base
end

--- Zeitalter-ID zu einer ID ("Jura", "Jura_2", "Jura_5") oder nil.
function WorldLock.ageOf(id: string?): string?
	if type(id) ~= "string" then
		return nil
	end
	if Eggs.ageIndex(id) ~= nil then
		return id
	end
	local head = string.match(id, "^([^_]+)_")
	if head ~= nil and Eggs.ageIndex(head) ~= nil then
		return head
	end
	return nil
end

--- Anzeigename eines Zeitalters (die IDs sind deutsch: "Trias", "Jura", "Kreide", "Eiszeit").
function WorldLock.ageName(age: string?): string
	return if type(age) == "string" then age else "?"
end

--- Vorheriges Zeitalter oder nil (Trias).
function WorldLock.previousAge(age: string): string?
	local index = Eggs.ageIndex(age)
	return if index ~= nil and index > 1 then Eggs.ageOrder[index - 1] else nil
end

--- Liest "Trias:2,Jura:0" in eine Tabelle. Unbekannte Zeitalter und kaputte Werte fallen weg.
function WorldLock.decodeProgress(raw: any): Eggs.Progress?
	if type(raw) ~= "string" then
		return nil
	end
	local progress: Eggs.Progress = {}
	for age, value in string.gmatch(raw, "([%a]+)%s*:%s*(%-?%d+)") do
		if Eggs.ageIndex(age) ~= nil then
			progress[age] = math.clamp(tonumber(value) or 0, 0, Eggs.BOSS_STEP)
		end
	end
	return progress
end

--- Fortschritt laut Attribut AgeProgress oder nil, solange der Server nichts gesetzt hat.
function WorldLock.progress(): Eggs.Progress?
	local raw = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.progress) else nil
	return WorldLock.decodeProgress(raw)
end

--- Fortschritt im Zeitalter: 0..4 (0 ohne Attribut).
function WorldLock.step(age: string): number
	return Eggs.stepOf(WorldLock.progress(), age)
end

--- true, wenn das Zeitalter offen ist (ohne Attribut: alles offen).
function WorldLock.isAgeOpen(age: string): boolean
	local progress = WorldLock.progress()
	if progress == nil then
		return true
	end
	return Eggs.isAgeOpen(progress, age)
end

--- true, wenn das Zeitalter (bzw. das Zeitalter der ID) laut Server gesperrt ist. Ohne Attribut: false.
function WorldLock.isLocked(id: string?): boolean
	local age = WorldLock.ageOf(id)
	if age == nil then
		return false
	end
	return not WorldLock.isAgeOpen(age)
end

--- Höchstes offenes Zeitalter (mindestens Trias).
function WorldLock.highestOpenAge(): string
	return Eggs.highestOpenAge(WorldLock.progress())
end

--- Aktuelles Zeitalter: Attribut Age (MapService), sonst das höchste offene.
function WorldLock.currentAge(): string
	local attr = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.age) else nil
	if type(attr) == "string" and Eggs.ageIndex(attr) ~= nil then
		return attr
	end
	return WorldLock.highestOpenAge()
end

--- Nächster offener Kampf im Zeitalter (1..3 Trainer, 4 Boss) oder nil (alles besiegt bzw. gesperrt).
function WorldLock.nextFight(age: string): number?
	local progress = WorldLock.progress() or {}
	return Eggs.nextFight(progress, age)
end

--- Anteil 0..1 im Zeitalter (3 Trainer + Boss = 4 Schritte), für den Fortschrittsbalken im HUD. Gesperrt: 0.
function WorldLock.progressFraction(age: string?): number
	local id = WorldLock.ageOf(age) or WorldLock.currentAge()
	if not WorldLock.isAgeOpen(id) then
		return 0
	end
	return math.clamp(WorldLock.step(id) / Eggs.BOSS_STEP, 0, 1)
end

--- "Kreide · Trainer 2" (nächster Trainer), "Kreide · Boss offen", "Kreide · Boss besiegt".
--- 19.12.2026 (Wunsch des Nutzers: "nur Trainer 2, nicht Trainer 2 von 3"): vorher Zahl der besiegten Trainer mit "/3".
function WorldLock.progressText(age: string?): string
	local id = WorldLock.ageOf(age) or WorldLock.currentAge()
	if not WorldLock.isAgeOpen(id) then
		return WorldLock.fill(WorldLock.texts.progressLocked, { age = id })
	end
	local step = WorldLock.step(id)
	if step >= Eggs.BOSS_STEP then
		return WorldLock.fill(WorldLock.texts.progressDone, { age = id })
	elseif step >= Eggs.TRAINER_COUNT then
		return WorldLock.fill(WorldLock.texts.progressBoss, { age = id })
	end
	return WorldLock.fill(WorldLock.texts.progressTrainer, { age = id, step = step + 1 })
end

--- Nur "Trainer 2" / "Boss" / "Boss besiegt" für die Leiste über KÄMPFEN (19.12.2026, Wunsch des Nutzers).
function WorldLock.progressShort(): string
	local step = WorldLock.step(WorldLock.currentAge())
	if step >= Eggs.BOSS_STEP then
		return "Boss defeated"
	end
	return WorldLock.fightLabel(nil, step + 1, false)
end

--- Ganze Zahl mit Apostroph ("1'100"), wie überall im Spiel (Config/Luck.formatInteger).
function WorldLock.formatInteger(value: number): string
	return Luck.formatInteger(math.floor(value))
end

--- Anzeigename (früher Portal/Etappe): Zeitalter der ID.
function WorldLock.portalName(id: string): string
	return WorldLock.ageName(WorldLock.ageOf(id) or id)
end

--- "Erst nach dem Jura-Boss" (gesperrtes Zeitalter); "" für offene oder unbekannte.
function WorldLock.lockedShort(id: string): string
	local age = WorldLock.ageOf(id)
	local prev = if age then WorldLock.previousAge(age) else nil
	if prev == nil then
		return ""
	end
	return WorldLock.fill(WorldLock.texts.lockedShort, { age = age, prev = prev })
end

--- Ganz kurz für Knöpfe: "🔒 Jura-Boss".
function WorldLock.lockedBadge(id: string): string
	local age = WorldLock.ageOf(id)
	local prev = if age then WorldLock.previousAge(age) else nil
	if prev == nil then
		return "🔒"
	end
	return WorldLock.fill(WorldLock.texts.lockedBadge, { age = age, prev = prev })
end

--- "Gesperrt. Kreide öffnet sich, wenn du den Boss von Jura besiegst."
function WorldLock.lockedLong(id: string, _have: number?): string
	local age = WorldLock.ageOf(id)
	local prev = if age then WorldLock.previousAge(age) else nil
	if age == nil or prev == nil then
		return ""
	end
	return WorldLock.fill(WorldLock.texts.lockedLong, { age = age, prev = prev })
end

--- "Kreide ist noch gesperrt. Besiege zuerst den Boss von Jura."
function WorldLock.lockedNotice(id: string): string
	local age = WorldLock.ageOf(id)
	local prev = if age then WorldLock.previousAge(age) else nil
	if age == nil or prev == nil then
		return ""
	end
	return WorldLock.fill(WorldLock.texts.lockedNotice, { age = age, prev = prev })
end

--- true, wenn das Ei offen ist: Attribut UnlockedEggs, sonst aus AgeProgress, sonst nur das Start-Ei.
function WorldLock.isEggUnlocked(eggId: string): boolean
	local raw = if localPlayer then localPlayer:GetAttribute(WorldLock.attributes.eggs) else nil
	if type(raw) == "string" then
		return Eggs.isUnlocked(localPlayer, eggId)
	end
	local progress = WorldLock.progress()
	if progress ~= nil then
		return Eggs.isUnlockedIn(progress, eggId)
	end
	local info = Eggs.get(eggId)
	return info ~= nil and info.unlockStep == 0 and Eggs.ageIndex(info.age) == 1
end

--- Was ein gesperrtes Ei öffnet: "Besiege Trainer 2 in Kreide", "Besiege den Boss von Kreide",
--- "Erst nach dem Jura-Boss". "" für offene oder unbekannte Eier.
function WorldLock.eggLockText(eggId: string, withName: boolean?): string
	local info = Eggs.get(eggId)
	if info == nil or WorldLock.isEggUnlocked(eggId) then
		return ""
	end
	if not WorldLock.isAgeOpen(info.age) then
		return WorldLock.fill(WorldLock.texts.eggAge, { age = info.age, prev = WorldLock.previousAge(info.age) or "?" })
	end
	local step = info.unlockStep
	local text = if step >= Eggs.BOSS_STEP
		then WorldLock.fill(WorldLock.texts.eggBoss, { age = info.age })
		else WorldLock.fill(WorldLock.texts.eggTrainer, { age = info.age, step = step })
	if withName then
		local def = WorldLock.fight(info.age, step)
		if def and type(def.name) == "string" and def.name ~= "" then
			text ..= ` ({def.name})`
		end
	end
	return text
end

--- Ganz kurz für Kacheln: "Trainer 2", "Boss", "Jura-Boss".
function WorldLock.eggLockShort(eggId: string): string
	local info = Eggs.get(eggId)
	if info == nil then
		return ""
	end
	if not WorldLock.isAgeOpen(info.age) then
		return `{require(game:GetService("ReplicatedStorage").Shared.Config.AgeNames).of(WorldLock.previousAge(info.age) or "?")} boss`
	end
	return WorldLock.fightLabel(info.age, info.unlockStep, false)
end

--- Meldet sich an, wenn sich AgeProgress, UnlockedEggs, Age oder Rebirths ändern. Rückgabe: Abmelden.
function WorldLock.onChanged(callback: () -> ()): () -> ()
	if localPlayer == nil then
		return function() end
	end
	local connections = {}
	for _, name in { WorldLock.attributes.progress, WorldLock.attributes.eggs, WorldLock.attributes.age, WorldLock.attributes.rebirths } do
		table.insert(connections, localPlayer:GetAttributeChangedSignal(name):Connect(callback))
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

return WorldLock
