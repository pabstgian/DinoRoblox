--!strict
--[[
	BattleService/Engine.luau – die Kampf-Simulation (nur Server, Agent 16).

	Die Engine rechnet einen Kampf in festen Schritten (Config.Battle.tickSeconds). Sie kennt keine
	Spieler-Objekte, keine Remotes und keinen Spielstand: sie bekommt Kämpfer-Vorgaben
	(Fighters.luau), eine Zufallsquelle und zwei Funktionen zum Melden von Ereignissen. Der Dienst
	(init.luau) ruft sie auf und verteilt die Ereignisse an die Clients.

	BEGRIFFE
	- Seite (side): 1 oder 2. Wer keine kampffähige Einheit mehr hat, verliert.
	- Einheit (unit): ein Spieler oder Bot mit seinen Dinos in fester Reihenfolge. Genau ein Dino
	  steht auf dem Feld. 1v1: eine Einheit pro Seite. Boss-Raid: Seite 1 = 2–4 Spieler, Seite 2 = Boss.
	- ref = Seite × 10 + Platz (siehe Shared.Battle.Events).

	ZEIT
	- `now` ist Server-Zeit (workspace:GetServerTimeNow). Alles, was der Client sehen und treffen
	  muss (Kreise, Einschlag, Block-Fenster, Einwechseln), hängt an `now`.
	- Angriffstakt, Ladung und Effekt-Dauern laufen über `dt` pro Schritt.

	ABLAUF EINES SCHRITTS (Engine.step)
	  1. Einwechseln (enterAt erreicht)
	  2. Zustände: Betäubung, Buffs, Schild, Blutung, Regeneration, Stufen
	  3. Eröffnungstreffer (FirstHitBonus.alwaysFirst, Ranged)
	  4. Normale Angriffe, dann Spezial-Ladung; volle Ladung -> Kreis-Muster
	  5. Laufende Spezial/Super: Bot-Tipps, verfallene Kreise, Block-Vorwarnung, Einschlag
	  6. Ladebalken-Abgleich, Raserei, Zeitlimit

	Formeln und Regeln: docs/systeme/Battle.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function requireChild(parent: Instance, name: string): any
	return (require :: any)(parent:WaitForChild(name))
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = requireChild(Shared, "Config")
local GameData = requireChild(Shared, "Data")
local BattleShared = requireChild(Shared, "Battle")
local Combo = (require :: any)(script.Parent:WaitForChild("Combo"))

local BattleConfig = Config.Battle
-- Trainer duels: both teams open hot and get one comeback on their final entry.
local OPENING_CHARGE = 0.4
local BLOCK_CHARGE = 0.15
local COMMAND_SECONDS = 0.85
local Balance = GameData.Balance
local Rules = BattleShared.Rules
local Events = BattleShared.Events

local T = Events.Type
local HK = Events.HitKind
local HF = Events.HitFlag
local ST = Events.Status
local BC = Events.BlockCode

local EPSILON = 1e-6
-- 18.12.2026 Zeitfessel: Nach dem Spezial-Einschlag hält der Dino sein Ziel fest. So lange greifen
-- beide nicht an und starten keine Spezial (Sekunden; passt zu SpecialFx: Festhalten 1,5 s + Rückweg).
local SPECIAL_HOLD: { [string]: number } = { Chronodon = 1.95 }
local STAT_KEYS = { "attack", "defense", "speed" }

type Fighter = { [string]: any }
type Unit = { [string]: any }
type Battle = { [string]: any }
type Action = { [string]: any }

local Engine = {}

---------------------------------------------------------------------------
-- Kleine Helfer
---------------------------------------------------------------------------

local function emit(battle: Battle, event: { any })
	battle.emit(event)
end

--- Ereignis nur an den Spieler dieser Einheit (Bots bekommen nichts).
local function emitTo(battle: Battle, unit: Unit, event: { any })
	if unit.controller.kind == "player" then
		battle.emitPrivate(unit, event)
	end
end

local function round2(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

local function hasAllTags(tags: { string }, required: { string }): boolean
	for _, tag in required do
		if not table.find(tags, tag) then
			return false
		end
	end
	return true
end

local function hasAnyTag(tags: { string }, wanted: { string }): boolean
	for _, tag in wanted do
		if table.find(tags, tag) then
			return true
		end
	end
	return false
end

--- Der Dino dieser Einheit, der gerade auf dem Feld steht (nil während des Einwechselns).
local function fieldFighter(unit: Unit): Fighter?
	if unit.defeated then
		return nil
	end
	local fighter = unit.fighters[unit.active]
	if fighter and fighter.alive and fighter.onField then
		return fighter
	end
	return nil
end

local function enemyUnits(battle: Battle, unit: Unit): { Unit }
	return battle.sides[3 - unit.side].units
end

--- Widerstand des Kämpfers gegen eine Effekt-Art (0 = keiner, 1 = immun).
local function resist(fighter: Fighter, kind: string): number
	if fighter.passiveType == "Resist" and table.find(fighter.passiveParams.kinds, kind) then
		return math.clamp(fighter.passiveParams.pct, 0, 1)
	end
	return 0
end

local function scopeMatches(scope: string?, kind: string): boolean
	return scope == "all" or scope == kind
end

--- Stärkste gegnerische Aura (Slow / Weaken mit trigger "aura"), die auf `fighter` wirkt.
local function enemyAura(battle: Battle, unit: Unit, fighter: Fighter, auraType: string, stat: string?): number
	local best = 0
	for _, enemy in enemyUnits(battle, unit) do
		local other = fieldFighter(enemy)
		if other and other.passiveType == auraType and other.passiveParams.trigger == "aura" then
			if stat == nil or other.passiveParams.stat == stat then
				best = math.max(best, other.passiveParams.pct)
			end
		end
	end
	if best > 0 then
		best *= 1 - resist(fighter, auraType)
	end
	return best
end

--[[
	Aktueller Wert ("attack" | "defense" | "speed") eines Kämpfers:
	    Basis (inkl. StatBonus, ArenaBonus, TeamSynergy)
	    × (1 + TeamBuff + Buff + Wut + Stufen)
	    × (1 - stärkste Senkung)        Senkung = Weaken bzw. Slow, zeitlich oder als Aura
]]
local function effStat(battle: Battle, unit: Unit, fighter: Fighter, stat: string): number
	local bonus = unit.teamBuff[stat] or 0
	local buff = fighter.buffs[stat]
	if buff then
		bonus += buff.pct
	end
	if fighter.rage then
		bonus += fighter.passiveParams.stats[stat] or 0
	end
	if fighter.stacks > 0 then
		bonus += (fighter.passiveParams.stats[stat] or 0) * fighter.stacks
	end

	local reduction = 0
	if stat == "speed" then
		if fighter.slow then
			reduction = fighter.slow.pct
		end
		reduction = math.max(reduction, enemyAura(battle, unit, fighter, "Slow", nil))
	else
		local weaken = fighter.weakens[stat]
		if weaken then
			reduction = weaken.pct
		end
		reduction = math.max(reduction, enemyAura(battle, unit, fighter, "Weaken", stat))
	end

	return math.max(fighter.base[stat] * (1 + bonus) * (1 - math.min(reduction, 0.9)), 1)
end

--- Pauschaler Schadensbonus aller Dinos (Battle.globalDamageMultiplier, 10.12.2026: ×1,30). Ungültig/fehlt = 1.
local function globalDamageFactor(): number
	local value = (BattleConfig :: any).globalDamageMultiplier
	if type(value) ~= "number" or value ~= value or value <= 0 or value > 100 then
		return 1
	end
	return value
end

--- Faktor der Raserei auf direkten Schaden.
local function enrageFactor(battle: Battle): number
	local over = battle.elapsed - battle.enrageStart
	if over <= 0 then
		return 1
	end
	return 1 + over * BattleConfig.enrage.damagePerSecond
end

--- Faktoren des Angreifers auf einen direkten Treffer (kind = "normal" | "special").
local function outgoingFactor(battle: Battle, fighter: Fighter, target: Fighter, kind: string): number
	local factor = BattleConfig.damageScale * globalDamageFactor() * enrageFactor(battle)
	if fighter.passiveType == "DamageBonus" and scopeMatches(fighter.passiveParams.scope, kind) then
		factor *= 1 + fighter.passiveParams.pct
	elseif fighter.passiveType == "TypeBonus" and hasAnyTag(target.spec.tags, fighter.passiveParams.vsTags) then
		factor *= 1 + fighter.passiveParams.damagePct
	end
	-- Welle D 08.12.2026: Rebirth-Trait "Schaden" (Fleischfresser, Kreide-Team; BattleService rechnet Deckel)
	factor *= 1 + (fighter.traitDamage or 0)
	-- 15.12.2026: Schadensfaktor je Kampfart aus dem Trainer-Team (spec.damageScale = { normal, special }, z. B. Eiszeit-Boss)
	local spec = fighter.spec
	local scale = if type(spec) == "table" then spec.damageScale else nil
	if type(scale) == "table" then
		local k = tonumber(scale[kind])
		if k and k == k and k > 0 and k <= 10 then
			factor *= k
		end
	end
	local variance = BattleConfig.damageVariance
	if variance > 0 then
		factor *= 1 + (battle.rng:NextNumber() * 2 - 1) * variance
	end
	return factor
end

--- Mittlere Stärke einer Boss-Spezial (power × Kombo-Faktor), auf die sich percentDamage.special bezieht.
local PERCENT_SPECIAL_POWER = 2.17 * 0.8

--[[
	Grundtreffer A² / (A + D). 22.12.2026 Event-Boss mit spec.percentDamage: stattdessen ein Anteil vom Leben des Ziels,
	so umgerechnet, dass die Faktoren danach (damageScale, power, Kombo) wieder genau diesen Anteil ergeben. Geänderte
	Werte (Weaken auf den Boss, Verteidigungs-Buff) wirken im gleichen Verhältnis wie beim normalen Treffer.
]]
local function percentHit(fighter: Fighter, target: Fighter, attack: number, defense: number, kind: string): number
	local hit = Balance.normalHitDamage(attack, defense)
	local percent = (fighter.spec :: any).percentDamage
	if type(percent) ~= "table" then
		return hit
	end
	local plain = math.max(Balance.normalHitDamage(fighter.base.attack, target.base.defense), 1e-6)
	local share = percent[kind] * ((target.spec :: any).percentShare or 1)
	if kind == "special" then
		share /= PERCENT_SPECIAL_POWER
	end
	return target.maxHp * share * (hit / plain) / (BattleConfig.damageScale * globalDamageFactor())
end

--- Anteil der gegnerischen Verteidigung, den das Passiv ArmorPierce ignoriert.
local function passivePierce(fighter: Fighter, kind: string): number
	if fighter.passiveType == "ArmorPierce" and scopeMatches(fighter.passiveParams.scope, kind) then
		return fighter.passiveParams.pct
	end
	return 0
end

local function blockReduction(target: Fighter): number
	if target.passiveType == "BlockBonus" and type(target.passiveParams.blockReduction) == "number" then
		return math.clamp(target.passiveParams.blockReduction, 0, 1)
	end
	return BattleConfig.block.damageReduction
end

--- Vorwarnzeit, die dieser Kämpfer vor einer gegnerischen Spezial bekommt.
local function warningSeconds(target: Fighter): number
	local extra = 0
	if target.passiveType == "BlockBonus" and type(target.passiveParams.warningExtraSec) == "number" then
		extra = math.max(target.passiveParams.warningExtraSec, 0)
	end
	return BattleConfig.block.warningSeconds + extra
end

--- Ladung pro Sekunde (0 während einer Betäubung oder wenn die Ladung pausiert).
local function chargeRate(unit: Unit, fighter: Fighter): number
	if fighter.stun > 0 or fighter.charge >= 1 then
		return 0
	end
	local pending = unit.pending
	if pending ~= nil and pending.kind == "combo" and not BattleConfig.combo.chargeDuringCombo then
		return 0
	end
	local rate = 1 / math.max(fighter.spec.combo.chargeSeconds, 0.5)
	if fighter.passiveType == "ChargeSpeed" then
		rate *= 1 + fighter.passiveParams.pct
	end
	-- Welle D 08.12.2026: Rebirth-Trait "Spezialfähigkeit lädt schneller" (Hybride)
	rate *= 1 + (fighter.traitCharge or 0)
	return rate
end

local function emitCharge(battle: Battle, unit: Unit, fighter: Fighter)
	emit(battle, { T.Charge, unit.ref, round2(fighter.charge), round2(chargeRate(unit, fighter)) })
end

local function emitStatus(battle: Battle, unit: Unit, statusId: number, seconds: number, value: number)
	emit(battle, { T.Status, unit.ref, statusId, round2(seconds), round2(value) })
end

---------------------------------------------------------------------------
-- Kampfende
---------------------------------------------------------------------------

local function endBattle(battle: Battle, winnerSide: number, reason: string)
	if battle.ended then
		return
	end
	battle.ended = true
	battle.winnerSide = winnerSide
	battle.endReason = reason
end

local function checkSideDefeated(battle: Battle, sideIndex: number, reason: string?)
	if battle.ended then
		return
	end
	for _, unit in battle.sides[sideIndex].units do
		if not unit.defeated then
			return
		end
	end
	endBattle(battle, 3 - sideIndex, reason or Events.EndReason.KO)
end

---------------------------------------------------------------------------
-- Heilung, Schaden, K.O.
---------------------------------------------------------------------------

local function heal(battle: Battle, unit: Unit, fighter: Fighter, amount: number)
	if not fighter.alive or amount <= 0 then
		return
	end
	local before = fighter.hp
	fighter.hp = math.min(fighter.maxHp, fighter.hp + math.max(1, math.floor(amount + 0.5)))
	local gained = fighter.hp - before
	if gained > 0 then
		emit(battle, { T.Heal, unit.ref, fighter.index, gained, fighter.hp })
	end
end

local function knockOut(battle: Battle, unit: Unit, fighter: Fighter, killerUnit: Unit?, killerFighter: Fighter?)
	fighter.alive = false
	fighter.onField = false
	fighter.hp = 0

	-- Eine angesetzte Spezial/Super dieses Dinos verfällt. Die Super-Leiste gehört dem Spieler:
	-- eine noch nicht eingeschlagene Super wird zurückerstattet.
	local action = unit.pending
	if action ~= nil then
		unit.pending = nil
		if action.kind == "super" then
			unit.super = BattleConfig.super.maxCharge
			unit.superFireAt = nil
			emit(battle, { T.Super, unit.ref, unit.super })
		end
		emit(battle, { T.ComboCancel, unit.ref })
	end

	local nextIndex = 0
	for index = unit.active + 1, #unit.fighters do
		if unit.fighters[index].alive then
			nextIndex = index
			break
		end
	end

	if nextIndex > 0 then
		unit.active = nextIndex
		unit.enterAt = battle.now + BattleConfig.koSwapSeconds
		emit(battle, { T.KO, unit.ref, fighter.index, nextIndex, unit.enterAt })
	else
		unit.defeated = true
		unit.enterAt = nil
		emit(battle, { T.KO, unit.ref, fighter.index, 0, 0 })
	end

	-- OnKOHeal: der Sieger und alle lebenden Dinos seines Teams heilen.
	if
		killerUnit ~= nil
		and killerFighter ~= nil
		and killerUnit.side ~= unit.side
		and killerFighter.alive
		and killerFighter.passiveType == "OnKOHeal"
	then
		local pct = killerFighter.passiveParams.pctMaxHp or 0
		for _, mate in killerUnit.fighters do
			if mate.alive then
				heal(battle, killerUnit, mate, mate.maxHp * pct)
			end
		end
	end

	-- Welle D 08.12.2026: Rebirth-Trait "Heilung nach K.O.": geht ein gegnerischer Dino K.O. (egal wodurch),
	-- heilt der Dino auf dem Feld jeder Einheit der anderen Seite mit dem Trait um traitKoHeal × max. HP.
	-- STUDIO-TEST: Trait KoHeal (+5 %): gegnerischer Dino K.O. -> eigener Dino +5 % max. HP (Anzeige wie andere Heilung, nie über max.).
	for _, other in battle.units do
		if other.side ~= unit.side and (other.traitKoHeal or 0) > 0 and not other.defeated then
			local standing = fieldFighter(other)
			if standing ~= nil then
				heal(battle, other, standing, standing.maxHp * other.traitKoHeal)
			end
		end
	end

	checkSideDefeated(battle, unit.side, nil)
end

--[[
	Zieht Schaden ab und meldet ihn. Rückgabe: tatsächlich abgezogener Schaden.
	kind = Events.HitKind. Schilde wirken nur gegen direkte Treffer (normal, Spezial, Super).
	sourceUnit/sourceFighter dürfen nil sein.
]]
local function dealDamage(
	battle: Battle,
	sourceUnit: Unit?,
	sourceFighter: Fighter?,
	targetUnit: Unit,
	target: Fighter,
	rawAmount: number,
	kind: number,
	flags: number
): number
	if battle.ended or not target.alive then
		return 0
	end
	local amount = rawAmount
	local direct = kind == HK.Normal or kind == HK.Special or kind == HK.Super
	if direct and target.shield ~= nil then
		amount *= 1 - target.shield.pct
		flags = bit32.bor(flags, HF.Shielded)
	end
	if amount ~= amount then
		amount = 1
	end
	amount = math.min(math.max(1, math.floor(amount + 0.5)), target.hp)
	target.hp -= amount
	if sourceUnit ~= nil then
		sourceUnit.stats.damage += amount
	end
	emit(battle, { T.Hit, if sourceUnit then sourceUnit.ref else 0, targetUnit.ref, amount, target.hp, kind, flags })

	if target.hp <= 0 then
		knockOut(battle, targetUnit, target, sourceUnit, sourceFighter)
		return amount
	end

	-- One last stand per fighter. Charge the button, leaving activation to the player.
	if target.spec.rarity == "Godly" and not target.lastStand and target.hp <= target.maxHp * BattleConfig.super.godlyLastStandHp then
		target.lastStand = true
		targetUnit.super = BattleConfig.super.maxCharge
		emit(battle, { T.Super, targetUnit.ref, targetUnit.super })
	end

	-- LowHpRage: unter der Schwelle gelten die Boni bis zum K.O.
	if not target.rage and target.passiveType == "LowHpRage" then
		if target.hp / target.maxHp < target.passiveParams.hpThreshold then
			target.rage = true
			emitStatus(battle, targetUnit, ST.Rage, -1, 0)
		end
	end
	return amount
end

--- Stacking mit trigger "onHitTaken": eine Stufe pro erlittenem Angriff (nicht pro Teiltreffer).
local function onAttackTaken(battle: Battle, targetUnit: Unit, target: Fighter)
	if not target.alive or target.passiveType ~= "Stacking" then
		return
	end
	local params = target.passiveParams
	if params.trigger == "onHitTaken" and target.stacks < (params.maxStacks or 10) then
		target.stacks += 1
		emitStatus(battle, targetUnit, ST.Stack, -1, target.stacks)
	end
end

--- Rückschaden an den Angreifer. kind = "normal" | "special".
local function applyReflect(
	battle: Battle,
	unit: Unit,
	fighter: Fighter,
	targetUnit: Unit,
	target: Fighter,
	damage: number,
	kind: string
)
	if battle.ended or target.passiveType ~= "Reflect" or not fighter.alive then
		return
	end
	local params = target.passiveParams
	if kind ~= "normal" and params.trigger ~= "any" then
		return
	end
	if fighter.passiveType == "Ranged" and fighter.passiveParams.ignoresReflect ~= false then
		return
	end
	dealDamage(battle, targetUnit, target, unit, fighter, damage * params.pct, HK.Reflect, 0)
end

---------------------------------------------------------------------------
-- Zustände anwenden
---------------------------------------------------------------------------

local function applyStun(battle: Battle, targetUnit: Unit, target: Fighter, duration: number)
	if target.stun > 0 or target.stunImmune > 0 then
		return
	end
	local seconds = duration * (1 - resist(target, "Stun"))
	if seconds <= 0.05 then
		return
	end
	target.stun = seconds
	emitStatus(battle, targetUnit, ST.Stun, seconds, 0)
	emitCharge(battle, targetUnit, target)
end

local function applySlow(battle: Battle, targetUnit: Unit, target: Fighter, pct: number, duration: number)
	local value = pct * (1 - resist(target, "Slow"))
	if value <= 0 or duration <= 0 then
		return
	end
	local current = target.slow
	if current ~= nil and current.pct > value then
		return -- der stärkere Wert bleibt
	end
	target.slow = { pct = value, remaining = duration }
	emitStatus(battle, targetUnit, ST.Slow, duration, value)
end

local function applyWeaken(battle: Battle, targetUnit: Unit, target: Fighter, stat: string, pct: number, duration: number)
	if stat ~= "attack" and stat ~= "defense" then
		return
	end
	local value = pct * (1 - resist(target, "Weaken"))
	if value <= 0 or duration <= 0 then
		return
	end
	local current = target.weakens[stat]
	if current ~= nil and current.pct > value then
		return
	end
	target.weakens[stat] = { pct = value, remaining = duration }
	emitStatus(battle, targetUnit, if stat == "attack" then ST.WeakenAttack else ST.WeakenDefense, duration, value)
end

local function applyBleed(
	battle: Battle,
	unit: Unit,
	fighter: Fighter,
	targetUnit: Unit,
	target: Fighter,
	params: { [string]: any }
)
	local duration = params.duration or 0
	-- 10.12.2026: +30 % Schaden für alle Dinos gilt auch für Blutung/Gift (globalDamageFactor)
	local perSecond = (params.pctOfAttackPerSec or 0)
		* effStat(battle, unit, fighter, "attack")
		* (1 - resist(target, "Bleed"))
		* globalDamageFactor()
	-- 19.12.2026: Faktor auf Blutung/Gift aus dem Trainer-Team (spec.damageScale.dot, z. B. Eiszeit Trainer 2)
	local dotScale = if type(fighter.spec) == "table" and type((fighter.spec :: any).damageScale) == "table"
		then tonumber((fighter.spec :: any).damageScale.dot)
		else nil
	if dotScale and dotScale == dotScale and dotScale > 0 and dotScale <= 10 then
		perSecond *= dotScale
	end
	if perSecond <= 0 or duration <= 0 then
		return
	end
	local kindId = Events.BleedKind[params.kind or "Bleed"] or Events.BleedKind.Bleed
	local current = target.bleed
	if current ~= nil and current.perSecond > perSecond then
		-- Kein Stapeln: der stärkere Effekt bleibt, die Dauer wird aufgefrischt.
		current.remaining = math.max(current.remaining, duration)
		emitStatus(battle, targetUnit, ST.Bleed, current.remaining, current.kindId)
		return
	end
	target.bleed = {
		perSecond = perSecond,
		remaining = duration,
		sinceTick = 0,
		kindId = kindId,
		sourceUnit = unit,
		sourceFighter = fighter,
	}
	emitStatus(battle, targetUnit, ST.Bleed, duration, kindId)
end

local function applyShield(battle: Battle, unit: Unit, fighter: Fighter, pct: number, duration: number)
	if pct <= 0 or duration <= 0 then
		return
	end
	local current = fighter.shield
	local value = math.clamp(if current ~= nil then math.max(current.pct, pct) else pct, 0, 0.9)
	fighter.shield = { pct = value, remaining = duration }
	emitStatus(battle, unit, ST.Shield, duration, value)
end

local BUFF_STATUS = { attack = ST.BuffAttack, defense = ST.BuffDefense, speed = ST.BuffSpeed }

local function applyBuff(battle: Battle, unit: Unit, fighter: Fighter, stat: string, pct: number, duration: number)
	local statusId = BUFF_STATUS[stat]
	if statusId == nil or pct <= 0 or duration <= 0 then
		return
	end
	local current = fighter.buffs[stat]
	local value = if current ~= nil then math.max(current.pct, pct) else pct
	fighter.buffs[stat] = { pct = value, remaining = duration }
	emitStatus(battle, unit, statusId, duration, value)
end

--- Der Gegner verliert pct seiner Ladung (Anteil der vollen Leiste), der Nutzer bekommt dieselbe Menge.
local function energySteal(battle: Battle, unit: Unit, fighter: Fighter, targetUnit: Unit, target: Fighter, pct: number)
	local amount = math.min(math.max(pct, 0), target.charge)
	if amount <= 0 then
		return
	end
	target.charge -= amount
	fighter.charge = math.min(1, fighter.charge + amount)
	emitCharge(battle, targetUnit, target)
	emitCharge(battle, unit, fighter)
end

---------------------------------------------------------------------------
-- Zielwahl
---------------------------------------------------------------------------

--[[
	Ziel eines normalen Angriffs: eine gegnerische Einheit, deren Dino auf dem Feld steht.
	Bei mehreren Gegnern (Boss gegen Spieler) reihum. advance = true rückt den Zeiger weiter.
]]
local function pickTarget(battle: Battle, unit: Unit, advance: boolean): Unit?
	local enemies = enemyUnits(battle, unit)
	local count = #enemies
	if count == 1 then
		local only = enemies[1]
		return if fieldFighter(only) ~= nil then only else nil
	end
	local start = unit.targetCursor
	for offset = 1, count do
		local index = (start + offset - 1) % count + 1
		local enemy = enemies[index]
		if fieldFighter(enemy) ~= nil then
			if advance then
				unit.targetCursor = index
			end
			return enemy
		end
	end
	return nil
end

--- Ziele einer Spezial/Super: bei Flächen-Spezial (Boss) alle Gegner, sonst der erste kampffähige.
local function specialTargets(battle: Battle, unit: Unit): { Unit }
	local targets: { Unit } = {}
	for _, enemy in enemyUnits(battle, unit) do
		if not enemy.defeated then
			table.insert(targets, enemy)
			if not unit.aoeSpecial then
				break
			end
		end
	end
	return targets
end

---------------------------------------------------------------------------
-- Normaler Angriff
---------------------------------------------------------------------------

--- Passive mit trigger "onHit": einmal pro normalem Angriff würfeln.
local function onHitProcs(battle: Battle, unit: Unit, fighter: Fighter, targetUnit: Unit, target: Fighter)
	local params = fighter.passiveParams
	if params == nil or params.trigger ~= "onHit" then
		return
	end
	local chance = if type(params.chance) == "number" then params.chance else 1
	if chance < 1 and battle.rng:NextNumber() >= chance then
		return
	end
	local passiveType = fighter.passiveType
	if passiveType == "Bleed" then
		applyBleed(battle, unit, fighter, targetUnit, target, params)
	elseif passiveType == "Stun" then
		applyStun(battle, targetUnit, target, params.duration or 0)
	elseif passiveType == "Slow" then
		applySlow(battle, targetUnit, target, params.pct or 0, params.duration or 0)
	elseif passiveType == "Weaken" then
		applyWeaken(battle, targetUnit, target, params.stat, params.pct or 0, params.duration or 0)
	elseif passiveType == "EnergySteal" then
		energySteal(battle, unit, fighter, targetUnit, target, params.pct or 0)
	end
end

--[[
	Ein normaler Angriff von `fighter` auf den Feld-Dino von `targetUnit`.
	    Schaden = A² / (A + D × (1 - Durchdringung)) × Faktoren, Krit × 1,5
	mult = zusätzlicher Faktor (Eröffnungstreffer). opening = true markiert den Treffer als Sonderangriff.
]]
local function normalAttack(battle: Battle, unit: Unit, fighter: Fighter, targetUnit: Unit, mult: number, opening: boolean)
	local target = fieldFighter(targetUnit)
	if target == nil then
		return
	end
	local rng = battle.rng
	local factor = mult
	local flags = if opening then HF.Bonus else 0

	fighter.attackCount += 1
	if fighter.firstHitPending then
		fighter.firstHitPending = false
		if fighter.passiveType == "FirstHitBonus" then
			factor *= fighter.passiveParams.mult or 1
			flags = bit32.bor(flags, HF.Bonus)
		end
	end
	if fighter.passiveType == "PeriodicStrike" then
		local everyN = math.max(1, fighter.passiveParams.everyN or 1)
		if fighter.attackCount % everyN == 0 then
			factor *= fighter.passiveParams.mult or 1
			flags = bit32.bor(flags, HF.Bonus)
		end
	end

	-- Ausweichen (nur gegen normale Angriffe).
	if target.passiveType == "Dodge" and rng:NextNumber() < (target.passiveParams.chance or 0) then
		emit(battle, { T.Hit, unit.ref, targetUnit.ref, 0, target.hp, HK.Normal, bit32.bor(flags, HF.Dodged) })
		return
	end

	local hits = 1
	local each = 1
	if fighter.passiveType == "MultiHit" and fighter.passiveParams.scope == "normal" then
		if rng:NextNumber() < (fighter.passiveParams.chance or 1) then
			hits = math.max(1, fighter.passiveParams.hits or 1)
			each = fighter.passiveParams.multEach or 1
			flags = bit32.bor(flags, HF.Multi)
		end
	end

	local attack = effStat(battle, unit, fighter, "attack")
	local defense = effStat(battle, targetUnit, target, "defense") * (1 - passivePierce(fighter, "normal"))
	local base = percentHit(fighter, target, attack, defense, "normal")

	local critChance = Balance.Battle.baseCritChance
	if fighter.passiveType == "Crit" then
		critChance += fighter.passiveParams.chanceBonus or 0
	end
	-- Welle D 08.12.2026: Rebirth-Trait "Krit-Chance" (Hybride)
	critChance += fighter.traitCrit or 0
	local critExtra = (Balance.Battle.critMultiplier - 1) * (1 - resist(target, "Crit"))

	local total = 0
	for _ = 1, hits do
		if battle.ended or not target.alive or not fighter.alive then
			break
		end
		local hitFlags = flags
		local damage = base * factor * each * outgoingFactor(battle, fighter, target, "normal")
		if rng:NextNumber() < critChance then
			damage *= 1 + critExtra
			hitFlags = bit32.bor(hitFlags, HF.Crit)
		end
		total += dealDamage(battle, unit, fighter, targetUnit, target, damage, HK.Normal, hitFlags)
	end
	if battle.ended or total <= 0 then
		return
	end

	onAttackTaken(battle, targetUnit, target)
	applyReflect(battle, unit, fighter, targetUnit, target, total, "normal")
	if battle.ended or not fighter.alive or not target.alive then
		return
	end
	onHitProcs(battle, unit, fighter, targetUnit, target)
end

---------------------------------------------------------------------------
-- Spezial und Super
---------------------------------------------------------------------------

--- Trägt die Bewertung eines Kreises ein (Super-Leiste, Statistik, Meldung an den Spieler).
local function registerRating(battle: Battle, unit: Unit, action: Action, index: number, ratingIndex: number)
	local rating = ratingIndex
	if unit.ratingCap ~= nil and rating < unit.ratingCap then
		rating = unit.ratingCap -- Makro-Schutz: höchstens diese Bewertung
	end
	action.results[index] = rating
	action.nextIndex = index + 1

	if rating == Rules.RATING_PERFECT then
		unit.stats.perfect += 1
	elseif rating == Rules.RATING_GOOD then
		unit.stats.good += 1
	else
		unit.stats.missed += 1
	end

	-- 13.12.2026: Kampf-Training im ersten Kampf lädt schneller (Engine.setSuperGain, Config.Tutorial.battleCoach)
	local gain = Rules.superCharge(rating) * (tonumber(unit.superGain) or 1)
	local maxCharge = BattleConfig.super.maxCharge
	if gain > 0 and unit.super < maxCharge then
		unit.super = math.min(maxCharge, unit.super + gain)
		emit(battle, { T.Super, unit.ref, unit.super })
	end

	emitTo(battle, unit, { T.Rating, action.id, index, rating })

	if action.nextIndex > #action.circles then
		action.complete = true
	end
end

--- 21.12.2026 Event-Boss: Name der laufenden Attacke als Zusatzfeld (nur mit spec.specials, sonst nil = wie bisher).
local function attackTag(fighter: Fighter): string?
	return if fighter.spec.specials ~= nil then fighter.spec.special.id else nil
end

--- Volle Ladung: Kreis-Muster erzeugen und dem Spieler schicken.
local function startCombo(battle: Battle, unit: Unit, fighter: Fighter)
	local rotation = fighter.spec.specials
	if rotation ~= nil then
		fighter.specialTurn = (fighter.specialTurn or 0) % #rotation + 1
		fighter.spec.special = rotation[fighter.specialTurn]
	end
	local combo = fighter.spec.combo
	local windowScale = combo.windowScale
	if fighter.passiveType == "ComboAssist" then
		windowScale *= 1 + (fighter.passiveParams.windowPct or 0)
	end
	-- Welle D 08.12.2026: Rebirth-Trait "Kombo-Fenster" (+Sekunden, ganze Breite des Gut-Fensters). Lebensdauer
	-- wächst um die halbe Zugabe, damit der Kreis gleich schnell schrumpft (Rules.comboWindowBonus).
	-- STUDIO-TEST: Trait Kombo-Meister (+0,2 s): Kreise schrumpfen gleich schnell, bleiben länger, "Gut" kommt öfter.
	local lifetime = combo.lifetime
	if (unit.traitComboWindow or 0) > 0 then
		local extraLife
		windowScale, extraLife = Rules.comboWindowBonus(windowScale, unit.traitComboWindow)
		lifetime += extraLife
	end
	local pattern = Combo.generate(battle.rng, combo.circles, lifetime, windowScale, battle.now)

	battle.nextActionId += 1
	local action: Action = {
		kind = "combo",
		id = battle.nextActionId,
		fighter = fighter,
		circles = pattern.circles,
		windowScale = windowScale,
		impactAt = pattern.impactAt,
		results = {},
		nextIndex = 1,
		complete = false,
		warned = {},
		blocks = {},
		plan = nil,
	}

	-- Automatische Steuerung (Bot, Boss): Bewertung jedes Kreises vorab würfeln.
	if unit.controller.kind ~= "player" then
		local profile = unit.controller.profile
		local plan = {}
		for index, circle in pattern.circles do
			local roll = battle.rng:NextNumber()
			local rating = Rules.RATING_GOOD
			if roll < profile.perfect then
				rating = Rules.RATING_PERFECT
			elseif roll >= 1 - profile.missed then
				rating = Rules.RATING_MISSED
			end
			plan[index] = {
				at = if rating == Rules.RATING_MISSED then circle.expireAt else circle.hitAt,
				rating = rating,
			}
		end
		action.plan = plan
	end

	unit.pending = action
	fighter.charge = 0
	emit(battle, { T.ComboStart, unit.ref, false, 0, attackTag(fighter) :: any })
	emitCharge(battle, unit, fighter)
	emitTo(battle, unit, {
		T.Pattern,
		action.id,
		pattern.impactAt,
		round2(windowScale),
		lifetime,
		Combo.flatten(pattern),
	})
end

--- Gegner-Effekt der Spezialfähigkeit (nach dem Treffer).
local function applySpecialDebuff(
	battle: Battle,
	unit: Unit,
	fighter: Fighter,
	targetUnit: Unit,
	target: Fighter,
	special: { [string]: any }
)
	local params = special.params
	local specialType = special.type
	if specialType == "Bleed" then
		applyBleed(battle, unit, fighter, targetUnit, target, params)
	elseif specialType == "Stun" then
		applyStun(battle, targetUnit, target, params.duration or 0)
	elseif specialType == "Slow" then
		applySlow(battle, targetUnit, target, params.pct or 0, params.duration or 0)
	elseif specialType == "Weaken" then
		applyWeaken(battle, targetUnit, target, params.stat, params.pct or 0, params.duration or 0)
	elseif specialType == "EnergySteal" then
		energySteal(battle, unit, fighter, targetUnit, target, params.pct or 0)
	end
end

--[[
	Einschlag der Spezial/Super.
	    Schaden = power × A² / (A + D × (1 - Durchdringung)) × Kombo-Faktor × (Super: 2,5) × Faktoren
	    geblockt: × (1 - Block-Reduktion)
	MultiHit teilt den Schaden auf mehrere Treffer auf. Danach folgen die Effekte des Typs.
]]
local function resolveAction(battle: Battle, unit: Unit, action: Action, targets: { Unit })
	unit.pending = nil
	local fighter: Fighter = action.fighter
	if not fighter.alive or not fighter.onField then
		return
	end

	local isSuper = action.kind == "super"
	local comboFactor = 1
	if not isSuper then
		comboFactor = Rules.comboFactor(action.results, #action.circles)
	end
	local special = fighter.spec.special
	local params = special.params
	local kind = if isSuper then HK.Super else HK.Special
	local superFactor = if isSuper then BattleConfig.super.damageMultiplier else 1

	emit(battle, { T.Special, unit.ref, math.floor(comboFactor * 100 + 0.5), isSuper, attackTag(fighter) :: any })

	for _, targetUnit in targets do
		local target = fieldFighter(targetUnit)
		if battle.ended or not fighter.alive then
			return
		end
		if target ~= nil then
			local pierce = passivePierce(fighter, "special")
			if special.type == "ArmorPierce" then
				pierce = math.max(pierce, params.pct or 0)
			end
			local attack = effStat(battle, unit, fighter, "attack")
			local defense = effStat(battle, targetUnit, target, "defense") * (1 - math.clamp(pierce, 0, 1))
			local damage = special.power
				* percentHit(fighter, target, attack, defense, "special")
				* comboFactor
				* superFactor
				* outgoingFactor(battle, fighter, target, "special")

			local flags = 0
			targetUnit.stats.specialsTaken += 1
			-- blocks[ref]: true = geblockt, "perfect" = perfekt geblockt (11.12.2026, ganzer Schaden weg)
			local blocked = action.blocks[targetUnit.ref]
			if blocked == true or blocked == "perfect" then
				local reduction = blockReduction(target)
				if blocked == "perfect" then
					reduction = math.max(reduction, math.clamp(tonumber(BattleConfig.block.perfectReduction) or 1, 0, 1))
				end
				damage *= 1 - reduction
				flags = bit32.bor(flags, HF.Blocked)
				targetUnit.stats.blocks += 1
			end

			local hits = 1
			if special.type == "MultiHit" then
				hits = math.max(1, math.floor(params.hits or 1))
			end
			if fighter.passiveType == "MultiHit" and fighter.passiveParams.scope == "special" then
				if battle.rng:NextNumber() < (fighter.passiveParams.chance or 1) then
					local extraHits = math.max(1, fighter.passiveParams.hits or 1)
					damage *= extraHits * (fighter.passiveParams.multEach or 1)
					hits *= extraHits
				end
			end
			if hits > 1 then
				flags = bit32.bor(flags, HF.Multi)
			end

			local total = 0
			for _ = 1, hits do
				if battle.ended or not target.alive then
					break
				end
				total += dealDamage(battle, unit, fighter, targetUnit, target, damage / hits, kind, flags)
			end
			if battle.ended then
				return
			end
			if total > 0 then
				onAttackTaken(battle, targetUnit, target)
				applyReflect(battle, unit, fighter, targetUnit, target, total, "special")
			end
			if battle.ended then
				return
			end
			if target.alive and fighter.alive then
				applySpecialDebuff(battle, unit, fighter, targetUnit, target, special)
				-- 18.12.2026 Zeitfessel: Festhalten, niemand von beiden greift an (SPECIAL_HOLD)
				local holdSeconds = SPECIAL_HOLD[fighter.spec.dinoId]
				if holdSeconds ~= nil then
					fighter.hold = math.max(fighter.hold or 0, holdSeconds)
					target.hold = math.max(target.hold or 0, holdSeconds)
				end
			end
		end
	end

	if battle.ended or not fighter.alive then
		return
	end
	-- Eigen-Effekte (einmal, nicht pro Ziel).
	if special.type == "Heal" then
		heal(battle, unit, fighter, fighter.maxHp * (params.pctMaxHp or 0))
	elseif special.type == "Shield" then
		applyShield(battle, unit, fighter, params.pct or 0, params.duration or 0)
	elseif special.type == "Buff" then
		applyBuff(battle, unit, fighter, params.stat, params.pct or 0, params.duration or 0)
	end
end

-- Only an accepted Godly Super can finish a match this way. Bench fighters
-- cannot swap in. Only the active fighter contributes to damage stats.
local function verdict(battle: Battle, caster: Unit)
	caster.pending = nil
	battle.cinematicUnit = nil
	emit(battle, { T.Special, caster.ref, 100, true })
	for _, target in battle.sides[3 - caster.side].units do
		if not target.defeated then
			local fighter = target.fighters[target.active]
			local amount = fighter.hp
			target.stats.specialsTaken += 1
			caster.stats.damage += amount
			target.superQueued, target.superFireAt = nil, nil
			for _, other in target.fighters do
				if other ~= fighter then
					other.alive, other.onField, other.hp = false, false, 0
				end
			end
			emit(battle, { T.Hit, caster.ref, target.ref, amount, 0, HK.Super, 0 })
			knockOut(battle, target, fighter, caster, caster.fighters[caster.active])
		end
	end
	endBattle(battle, caster.side, Events.EndReason.KO)
end

--- Laufende Spezial/Super einer Einheit: Tipps, verfallene Kreise, Vorwarnung, Einschlag.
local function processPending(battle: Battle, unit: Unit)
	local action: Action? = unit.pending
	if action == nil then
		return
	end
	local now: number = battle.now
	local isSuper = action.kind == "super"
	if action.cinematic then
		if now >= action.impactAt then verdict(battle, unit) end
		return
	end

	if not isSuper and not action.complete then
		local circles = action.circles
		if action.plan ~= nil then
			while action.nextIndex <= #circles do
				local step = action.plan[action.nextIndex]
				if now < step.at then
					break
				end
				registerRating(battle, unit, action, action.nextIndex, step.rating)
			end
		else
			-- Spieler: ein Kreis verfällt erst, wenn auch eine verspätete Meldung nicht mehr zählen kann.
			local grace = BattleConfig.netcode.maxBackdateSeconds
			while action.nextIndex <= #circles do
				local circle = circles[action.nextIndex]
				if now <= circle.expireAt + grace then
					break
				end
				registerRating(battle, unit, action, action.nextIndex, Rules.RATING_MISSED)
			end
		end
	end

	local targets = specialTargets(battle, unit)
	if #targets == 0 then
		return
	end

	-- Ein Ziel ist erst kurz vor dem Einschlag aufs Feld gekommen (Einwechseln nach K.O.) und hätte
	-- nicht mehr die volle Vorwarnzeit: Einschlag verschieben und alle neu warnen (im nächsten Schritt).
	for _, targetUnit in targets do
		if not action.warned[targetUnit.ref] then
			local target = fieldFighter(targetUnit)
			if target ~= nil then
				local warn = warningSeconds(target)
				if action.impactAt - now < warn - BattleConfig.block.lateWarningToleranceSeconds then
					action.impactAt = now + warn
					action.warned = {}
					action.blocks = {}
					emit(battle, { T.ComboStart, unit.ref, isSuper, action.impactAt, attackTag(action.fighter) :: any })
					return
				end
			end
		end
	end

	-- Block-Vorwarnung: das Ziel sieht die Spezial kurz vor dem Einschlag rot aufblitzen.
	for _, targetUnit in targets do
		if not action.warned[targetUnit.ref] then
			local target = fieldFighter(targetUnit)
			if target ~= nil and now >= action.impactAt - warningSeconds(target) then
				action.warned[targetUnit.ref] = true
				if targetUnit.controller.kind == "player" then
					-- 5. Feld (Welle D 08.12.2026): Block-Fenster-Zugabe aus dem Trait (Client zeichnet das Fenster)
					emitTo(battle, targetUnit, {
						T.BlockWarning,
						unit.ref,
						action.impactAt,
						isSuper,
						round2(targetUnit.traitBlockWindow or 0),
						attackTag(action.fighter) :: any,
					})
				else
					action.blocks[targetUnit.ref] = battle.rng:NextNumber() < targetUnit.controller.profile.block
				end
			end
		end
	end

	if now < action.impactAt then
		return
	end

	local anyOnField = false
	local waitingForBlock = false
	local blockEndsAt = action.impactAt + BattleConfig.block.windowAfterSeconds
	for _, targetUnit in targets do
		if fieldFighter(targetUnit) ~= nil then
			anyOnField = true
			if targetUnit.controller.kind == "player" and action.blocks[targetUnit.ref] == nil then
				waitingForBlock = true
				-- Welle D 08.12.2026: längeres Block-Fenster (Trait) wartet entsprechend länger
				-- STUDIO-TEST: Trait Block-Fenster (+0,1 s): Block kurz nach dem Aufprall zählt noch, Anzeige passt dazu.
				local _, to = Rules.blockWindow(action.impactAt, targetUnit.traitBlockWindow)
				blockEndsAt = math.max(blockEndsAt, to)
			end
		end
	end

	if not anyOnField then
		-- Alle Ziele wechseln gerade ein: Einschlag verschieben und neu ankündigen.
		local latest = now
		local warn = BattleConfig.block.warningSeconds
		for _, targetUnit in targets do
			if targetUnit.enterAt ~= nil and targetUnit.enterAt > latest then
				latest = targetUnit.enterAt
			end
			local incoming = targetUnit.fighters[targetUnit.active]
			if incoming ~= nil then
				warn = math.max(warn, warningSeconds(incoming))
			end
		end
		action.impactAt = latest + warn
		action.warned = {}
		action.blocks = {}
		emit(battle, { T.ComboStart, unit.ref, isSuper, action.impactAt, attackTag(action.fighter) :: any })
		return
	end

	-- Auf verspätete Block-Meldungen warten (Fenster nach dem Einschlag + Netzwerk-Toleranz).
	if waitingForBlock then
		local block = BattleConfig.block
		if now < blockEndsAt + block.latencyToleranceSeconds then
			return
		end
	end

	if not isSuper and not action.complete then
		-- Sicherheitsnetz: nicht bewertete Kreise zählen als verpasst.
		while action.nextIndex <= #action.circles do
			registerRating(battle, unit, action, action.nextIndex, Rules.RATING_MISSED)
		end
	end

	resolveAction(battle, unit, action, targets)
end

--- Super auslösen (intern, nach allen Prüfungen in Engine.useSuper).
local function startSuper(battle: Battle, unit: Unit, fighter: Fighter)
	-- A solo finishing scene would preempt the rest of the party and erase the boss HP.
	local cinematic = battle.mode ~= "BossRaid" and fighter.spec.rarity == "Godly"
	unit.super = 0
	unit.superFireAt = nil
	if fighter.spec.superSpecial ~= nil then
		fighter.spec.special = fighter.spec.superSpecial
	end
	battle.nextActionId += 1
	local action: Action = {
		kind = "super",
		id = battle.nextActionId,
		fighter = fighter,
		cinematic = cinematic,
		impactAt = battle.now + BattleConfig.super.windupSeconds
			+ (if cinematic then BattleConfig.super.godlySceneSeconds else 0)
			+ (if battle.mode == "Trainer" and unit.controller.kind ~= "player" then COMMAND_SECONDS else 0),
		complete = true,
		warned = {},
		blocks = {},
	}
	unit.pending = action
	if action.cinematic then
		battle.cinematicUnit = unit
	end
	emit(battle, { T.Super, unit.ref, unit.super })
	emit(battle, { T.ComboStart, unit.ref, true, action.impactAt, attackTag(fighter) :: any })
end

local function canUseSuper(battle: Battle, unit: Unit): Fighter?
	if battle.ended or not battle.started or unit.defeated or unit.pending ~= nil then
		return nil
	end
	if unit.super < BattleConfig.super.maxCharge then
		return nil
	end
	local fighter = fieldFighter(unit)
	if fighter == nil or fighter.stun > 0 then
		return nil
	end
	if battle.cinematicUnit then return nil end
	if battle.mode ~= "BossRaid" and fighter.spec.rarity == "Godly" then
		-- Never cover another live pattern, block prompt or incoming switch.
		for _, other in battle.units do
			if other.pending or other.enterAt then return nil end
		end
	end
	return fighter
end

--- Bots (und Spieler, falls super.autoFireSeconds > 0) lösen die Super nach einer Wartezeit selbst aus.
local function autoSuper(battle: Battle, unit: Unit)
	if unit.defeated or unit.super < BattleConfig.super.maxCharge then
		unit.superFireAt = nil
		unit.superQueued = nil
		return
	end
	-- 13.12.2026 (Wunsch des Nutzers: "Super lässt sich manchmal nicht benutzen"): Ein Klick, während der Dino
	-- gerade seine Spezial-Kombo macht, betäubt ist oder eingewechselt wird, ist gemerkt (Engine.useSuper). Die
	-- Super startet, sobald es wieder geht.
	if unit.superQueued then
		local queuedFighter = canUseSuper(battle, unit)
		if queuedFighter ~= nil then
			unit.superQueued = nil
			startSuper(battle, unit, queuedFighter)
		end
		return
	end
	if unit.superFireAt == nil then
		if unit.controller.kind ~= "player" then
			local profile = unit.controller.profile
			local span = math.max(profile.superDelayMax - profile.superDelayMin, 0)
			unit.superFireAt = battle.now + profile.superDelayMin + battle.rng:NextNumber() * span
		elseif BattleConfig.super.autoFireSeconds > 0 then
			unit.superFireAt = battle.now + BattleConfig.super.autoFireSeconds
		else
			return
		end
	end
	if battle.now >= unit.superFireAt then
		local fighter = canUseSuper(battle, unit)
		if fighter ~= nil then
			startSuper(battle, unit, fighter)
		end
	end
end

---------------------------------------------------------------------------
-- Schritt-Teile
---------------------------------------------------------------------------

--- Ein Dino betritt das Feld.
local function enterFighter(battle: Battle, unit: Unit)
	local fighter: Fighter = unit.fighters[unit.active]
	if fighter == nil or not fighter.alive then
		return
	end
	fighter.onField = true
	fighter.attackProgress = 0
	fighter.firstHitPending = true
	emit(battle, { T.Enter, unit.ref, fighter.index, fighter.hp })
	if battle.mode == "Trainer" and fighter.index > 1 and fighter.index == #unit.fighters then
		unit.super = BattleConfig.super.maxCharge
		emit(battle, { T.Super, unit.ref, unit.super })
	end

	local params = fighter.passiveParams
	if fighter.passiveType == "TeamBuff" and not unit.teamBuffSources[fighter.spec.dinoId] then
		-- Gilt für den Rest des Kampfes für das ganze Team; derselbe Hybrid-Typ zählt nur einmal.
		unit.teamBuffSources[fighter.spec.dinoId] = true
		for stat, pct in params.stats do
			if unit.teamBuff[stat] ~= nil then
				unit.teamBuff[stat] += pct
			end
		end
		emitStatus(battle, unit, ST.TeamBuff, -1, 0)
	end

	if fighter.passiveType == "FirstHitBonus" and params.alwaysFirst == true then
		fighter.openingPending = 1
	elseif fighter.passiveType == "Ranged" then
		fighter.openingPending = if type(params.openingHitMult) == "number" then params.openingHitMult else 1
	end

	emitCharge(battle, unit, fighter)
end

--- Zustände eines Feld-Dinos um dt weiterlaufen lassen.
local function tickFighter(battle: Battle, unit: Unit, fighter: Fighter, dt: number)
	if (fighter.hold or 0) > 0 then
		fighter.hold = math.max(0, fighter.hold - dt)
	end
	-- Betäubung, danach Immunität.
	if fighter.stun > 0 then
		fighter.stun -= dt
		if fighter.stun <= EPSILON then
			fighter.stun = 0
			fighter.stunImmune = Balance.Battle.stunImmunitySec
			emitStatus(battle, unit, ST.Stun, 0, 0)
			emitCharge(battle, unit, fighter)
		end
	elseif fighter.stunImmune > 0 then
		fighter.stunImmune = math.max(0, fighter.stunImmune - dt)
	end

	for _, stat in STAT_KEYS do
		local buff = fighter.buffs[stat]
		if buff ~= nil then
			buff.remaining -= dt
			if buff.remaining <= EPSILON then
				fighter.buffs[stat] = nil
				emitStatus(battle, unit, BUFF_STATUS[stat], 0, 0)
			end
		end
		local weaken = fighter.weakens[stat]
		if weaken ~= nil then
			weaken.remaining -= dt
			if weaken.remaining <= EPSILON then
				fighter.weakens[stat] = nil
				emitStatus(battle, unit, if stat == "attack" then ST.WeakenAttack else ST.WeakenDefense, 0, 0)
			end
		end
	end

	if fighter.slow ~= nil then
		fighter.slow.remaining -= dt
		if fighter.slow.remaining <= EPSILON then
			fighter.slow = nil
			emitStatus(battle, unit, ST.Slow, 0, 0)
		end
	end

	if fighter.shield ~= nil then
		fighter.shield.remaining -= dt
		if fighter.shield.remaining <= EPSILON then
			fighter.shield = nil
			emitStatus(battle, unit, ST.Shield, 0, 0)
		end
	end

	-- Regeneration (ggf. nur in bestimmten Arenen).
	if fighter.passiveType == "Regen" then
		local params = fighter.passiveParams
		if params.arenas == nil or table.find(params.arenas, battle.arena) then
			local interval = math.max(params.interval or 1, 0.1)
			fighter.regenTimer += dt
			if fighter.regenTimer >= interval - EPSILON then
				fighter.regenTimer -= interval
				heal(battle, unit, fighter, fighter.maxHp * (params.pctMaxHpPerTick or 0))
			end
		end
	end

	-- Stufen über Zeit.
	if fighter.passiveType == "Stacking" then
		local params = fighter.passiveParams
		if params.trigger == "time" and fighter.stacks < (params.maxStacks or 10) then
			local interval = math.max(params.interval or 1, 0.1)
			fighter.stackTimer += dt
			if fighter.stackTimer >= interval - EPSILON then
				fighter.stackTimer -= interval
				fighter.stacks += 1
				emitStatus(battle, unit, ST.Stack, -1, fighter.stacks)
			end
		end
	end

	-- Schaden über Zeit: jede Sekunde ein Tick, am Ende der anteilige Rest. Ignoriert Verteidigung.
	local bleed = fighter.bleed
	if bleed ~= nil then
		bleed.sinceTick += dt
		bleed.remaining -= dt
		if bleed.remaining <= EPSILON then
			fighter.bleed = nil
			emitStatus(battle, unit, ST.Bleed, 0, 0)
			local portion = math.min(bleed.sinceTick, 1)
			if portion > 0.05 then
				dealDamage(battle, bleed.sourceUnit, bleed.sourceFighter, unit, fighter, bleed.perSecond * portion, HK.Dot, 0)
			end
		elseif bleed.sinceTick >= 1 - EPSILON then
			bleed.sinceTick -= 1
			dealDamage(battle, bleed.sourceUnit, bleed.sourceFighter, unit, fighter, bleed.perSecond, HK.Dot, 0)
		end
	end
end

--- Angriffstakt eines Feld-Dinos.
local function attackPhase(battle: Battle, unit: Unit, fighter: Fighter, dt: number)
	if fighter.stun > 0 or fighter.openingPending ~= nil or (fighter.hold or 0) > 0 then
		return
	end
	if pickTarget(battle, unit, false) == nil then
		return -- kein Gegner auf dem Feld: der Takt läuft nicht weiter
	end
	local minInterval = Balance.Battle.minAttackInterval
	local maxInterval = Balance.Battle.maxAttackInterval
	local interval = Rules.attackInterval(effStat(battle, unit, fighter, "speed"), minInterval, maxInterval)
	fighter.attackProgress += dt / interval
	if fighter.attackProgress >= 1 - EPSILON then
		fighter.attackProgress = math.max(fighter.attackProgress - 1, 0)
		local targetUnit = pickTarget(battle, unit, true)
		if targetUnit ~= nil then
			normalAttack(battle, unit, fighter, targetUnit, 1, false)
		end
	end
end

--- Spezial-Ladung eines Feld-Dinos; volle Ladung startet das Kreis-Muster.
local function chargePhase(battle: Battle, unit: Unit, fighter: Fighter, dt: number)
	local rate = chargeRate(unit, fighter)
	if rate > 0 then
		fighter.charge = math.min(1, fighter.charge + rate * dt)
	end
	if fighter.charge >= 1 - EPSILON and unit.pending == nil and fighter.stun <= 0 and (fighter.hold or 0) <= 0 then
		fighter.charge = 1
		startCombo(battle, unit, fighter)
	end
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------

--- Welle D 08.12.2026: ein Trait-Wert aus spec.trait (BattleService, Traits.fighterBonuses), geklemmt.
local function traitValue(spec: { [string]: any }, key: string, maximum: number): number
	local trait = spec.trait
	local value = if type(trait) == "table" then trait[key] else nil
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(value, 0, maximum)
end

local function newFighter(spec: { [string]: any }, index: number): Fighter
	local passive = spec.passive
	return {
		spec = spec,
		index = index,
		passiveType = if passive then passive.id else nil,
		passiveParams = if passive then passive.params else nil,
		-- Welle D 08.12.2026: Rebirth-Traits (Schaden, Krit, Ladung; Kampfwerte in applyPermanentBonuses)
		traitDamage = traitValue(spec, "damagePct", 1),
		traitCrit = traitValue(spec, "critChance", 0.5),
		traitCharge = traitValue(spec, "chargePct", 1),
		maxHp = 1,
		hp = 1,
		base = { attack = spec.stats.attack, defense = spec.stats.defense, speed = spec.stats.speed },
		alive = true,
		onField = false,
		attackProgress = 0,
		attackCount = 0,
		firstHitPending = false,
		openingPending = nil,
		charge = 0,
		stun = 0,
		stunImmune = 0,
		hold = 0, -- 18.12.2026 Zeitfessel (SPECIAL_HOLD)
		buffs = {},
		weakens = {},
		slow = nil,
		shield = nil,
		bleed = nil,
		rage = false,
		stacks = 0,
		stackTimer = 0,
		regenTimer = 0,
	}
end

--- Dauerhafte Boni beim Kampfstart: StatBonus, ArenaBonus, TeamSynergy.
local function applyPermanentBonuses(battle: Battle, unit: Unit)
	for _, fighter in unit.fighters do
		local bonus = { hp = 0, attack = 0, defense = 0, speed = 0 }
		local function add(stats: any, times: number)
			if type(stats) ~= "table" then
				return
			end
			for stat, pct in stats do
				if bonus[stat] ~= nil and type(pct) == "number" then
					bonus[stat] += pct * times
				end
			end
		end

		local params = fighter.passiveParams
		if fighter.passiveType == "StatBonus" then
			add(params.stats, 1)
		elseif fighter.passiveType == "ArenaBonus" then
			if type(params.arenas) == "table" and table.find(params.arenas, battle.arena) then
				add(params.stats, 1)
			end
		elseif fighter.passiveType == "TeamSynergy" then
			local members = 0
			for _, other in unit.fighters do
				if other ~= fighter and hasAllTags(other.spec.tags, params.requireTags or {}) then
					members += 1
				end
			end
			add(params.perMember, math.min(members, params.maxMembers or 2))
		end
		-- Welle D 08.12.2026: Rebirth-Traits (Kampfwerte, additiv zu den Passiven)
		for _, stat in { "hp", "attack", "defense", "speed" } do
			bonus[stat] += traitValue(fighter.spec, stat, 1)
		end

		fighter.maxHp = math.max(1, math.floor(fighter.spec.stats.hp * math.max(1 + bonus.hp, 0.1) + 0.5))
		fighter.hp = fighter.maxHp
		for _, stat in STAT_KEYS do
			fighter.base[stat] = math.max(1, fighter.spec.stats[stat] * math.max(1 + (bonus :: any)[stat], 0.1))
		end
	end
end

--[[
	Legt einen Kampf an.

	params = {
		mode = "Ranked1v1" | "Friendly" | "BossRaid",
		arena = "Land" | "Wasser" | "Luft",
		rng = Random,
		enrageStart = Sekunden bis zur Raserei,
		emit = function(event),                 -- an alle Teilnehmer
		emitPrivate = function(unit, event),    -- nur an den Spieler dieser Einheit
		sides = {
			{ units = { { controller = …, fighters = { FighterSpec, … }, aoeSpecial = boolean? }, … } },
			{ units = { … } },
		},
	}
	controller = { kind = "player", … } oder { kind = "bot", profile = Bot.Profile, … }
]]
function Engine.new(params: { [string]: any }): Battle
	local battle: Battle = {
		mode = params.mode,
		arena = params.arena,
		rng = params.rng,
		emit = params.emit,
		emitPrivate = params.emitPrivate,
		enrageStart = params.enrageStart or BattleConfig.enrage.startSeconds,
		sides = {},
		units = {},
		unitByRef = {},
		now = 0,
		elapsed = 0,
		started = false,
		ended = false,
		winnerSide = nil,
		endReason = nil,
		nextActionId = 0,
		syncTimer = 0,
		enrageAnnounced = false,
	}

	for sideIndex, sideSpec in params.sides do
		local side = { index = sideIndex, units = {} }
		for slot, unitSpec in sideSpec.units do
			local unit: Unit = {
				ref = Events.makeRef(sideIndex, slot),
				side = sideIndex,
				slot = slot,
				controller = unitSpec.controller,
				aoeSpecial = unitSpec.aoeSpecial == true,
				fighters = {},
				active = 1,
				enterAt = nil,
				defeated = false,
				left = false,
				super = if params.mode == "Trainer" then BattleConfig.super.maxCharge * OPENING_CHARGE else 0,
				superFireAt = nil,
				pending = nil,
				teamBuff = { attack = 0, defense = 0 },
				teamBuffSources = {},
				targetCursor = 0,
				blockLockedUntil = 0,
				ratingCap = nil,
				superGain = 1,
				stats = { perfect = 0, good = 0, missed = 0, blocks = 0, blockFails = 0, specialsTaken = 0, damage = 0 },
				-- Welle D 08.12.2026: Rebirth-Traits der Einheit (unitSpec.traits, BattleService rechnet Deckel)
				traitComboWindow = 0,
				traitBlockWindow = 0,
				traitKoHeal = 0,
			}
			local unitTraits = unitSpec.traits
			if type(unitTraits) == "table" then
				local function clampTrait(value: any, maximum: number): number
					return if type(value) == "number" and value == value then math.clamp(value, 0, maximum) else 0
				end
				unit.traitComboWindow = clampTrait(unitTraits.comboWindow, 1)
				unit.traitBlockWindow = clampTrait(unitTraits.blockWindow, 0.5)
				unit.traitKoHeal = clampTrait(unitTraits.koHealPct, 0.5)
			end
			for index, spec in unitSpec.fighters do
				unit.fighters[index] = newFighter(spec, index)
			end
			applyPermanentBonuses(battle, unit)
			table.insert(side.units, unit)
			table.insert(battle.units, unit)
			battle.unitByRef[unit.ref] = unit
		end
		battle.sides[sideIndex] = side
	end

	return battle
end

--- Startet den Kampf: die ersten Dinos betreten im nächsten Schritt das Feld.
function Engine.start(battle: Battle, now: number)
	if battle.started then
		return
	end
	battle.started = true
	battle.now = now
	for _, unit in battle.units do
		if not unit.defeated then
			unit.enterAt = now
		end
	end
end

--- Ein Simulationsschritt von dt Sekunden. now = Server-Zeit.
function Engine.step(battle: Battle, dt: number, now: number)
	if battle.ended or not battle.started then
		return
	end
	battle.now = now
	-- The presentation owns no damage logic. Advance just the authoritative
	-- finish, never ordinary attacks, timers or status ticks during the scene.
	local caster = battle.cinematicUnit
	if caster then
		if caster.pending and caster.pending.cinematic and not caster.defeated then
			processPending(battle, caster)
			if not caster.pending then battle.cinematicUnit = nil end
			return
		end
		battle.cinematicUnit = nil
	end
	battle.elapsed += dt

	-- 1. Einwechseln
	for _, unit in battle.units do
		if not unit.defeated and unit.enterAt ~= nil and now >= unit.enterAt then
			unit.enterAt = nil
			enterFighter(battle, unit)
		end
	end

	-- Reihenfolge der Seiten pro Schritt zufällig (keine Seite ist dauerhaft "zuerst dran").
	local firstSide = battle.rng:NextInteger(1, 2)
	local order: { Unit } = {}
	for _, unit in battle.sides[firstSide].units do
		table.insert(order, unit)
	end
	for _, unit in battle.sides[3 - firstSide].units do
		table.insert(order, unit)
	end

	-- 2. Zustände
	for _, unit in order do
		local fighter = fieldFighter(unit)
		if fighter ~= nil then
			tickFighter(battle, unit, fighter, dt)
			if battle.ended then
				return
			end
		end
	end

	-- 3. Eröffnungstreffer
	for _, unit in order do
		local fighter = fieldFighter(unit)
		if fighter ~= nil and fighter.openingPending ~= nil and fighter.stun <= 0 then
			local targetUnit = pickTarget(battle, unit, true)
			if targetUnit ~= nil then
				local mult: number = fighter.openingPending
				fighter.openingPending = nil
				normalAttack(battle, unit, fighter, targetUnit, mult, true)
				if battle.ended then
					return
				end
			end
		end
	end

	-- Let existing patterns finish if a full Godly super is queued.
	local queuedScene = false
	for _, u in order do
		if u.superQueued and u.super >= BattleConfig.super.maxCharge then
			local actor = fieldFighter(u)
			if battle.mode ~= "BossRaid" and actor and actor.spec.rarity == "Godly" then
				queuedScene = true
				break
			end
		end
	end

	-- 4. Normale Angriffe und Ladung
	for _, unit in order do
		local fighter = fieldFighter(unit)
		if fighter ~= nil then
			attackPhase(battle, unit, fighter, dt)
			if battle.ended then
				return
			end
		end
		fighter = fieldFighter(unit) -- kann durch Rückschaden K.O. gegangen sein
		if fighter ~= nil and not queuedScene then
			chargePhase(battle, unit, fighter, dt)
		end
	end

	-- 5. Laufende Spezial/Super
	for _, unit in order do
		if unit.pending ~= nil then
			processPending(battle, unit)
			if battle.ended then
				return
			end
		end
		autoSuper(battle, unit)
		if battle.cinematicUnit then return end
	end

	-- 6. Ladebalken-Abgleich
	battle.syncTimer += dt
	if battle.syncTimer >= BattleConfig.syncIntervalSeconds then
		battle.syncTimer = 0
		for _, unit in battle.units do
			local fighter = fieldFighter(unit)
			if fighter ~= nil then
				emitCharge(battle, unit, fighter)
			end
		end
	end

	-- Raserei ankündigen
	if not battle.enrageAnnounced and battle.elapsed >= battle.enrageStart then
		battle.enrageAnnounced = true
		emit(battle, { T.Enrage, now })
	end

	-- Zeitlimit: die Seite mit dem grösseren Anteil verbleibender HP gewinnt (Raid: der Boss).
	if battle.elapsed >= BattleConfig.maxDurationSeconds then
		local share = { 0, 0 }
		for sideIndex = 1, 2 do
			local sum = 0
			local count = 0
			for _, unit in battle.sides[sideIndex].units do
				for _, fighter in unit.fighters do
					sum += fighter.hp / fighter.maxHp
					count += 1
				end
			end
			share[sideIndex] = if count > 0 then sum / count else 0
		end
		local winner: number
		if battle.mode == "BossRaid" then
			winner = 2
		elseif share[1] > share[2] then
			winner = 1
		elseif share[2] > share[1] then
			winner = 2
		else
			winner = battle.rng:NextInteger(1, 2)
		end
		endBattle(battle, winner, Events.EndReason.Timeout)
	end
end

--[[
	Ein Spieler meldet einen Tipp auf Kreis `circleIndex` des Musters `patternId`.
	tapTime = die Zeit, die der Server gelten lässt (Combo.effectiveTime).

	Rückgabe: (Bewertung oder nil wenn die Meldung nicht zählt, Abstand zum idealen Moment oder nil,
	zuFrüh). zuFrüh = Tipp vor dem Erscheinen des Kreises (unmöglich für einen ehrlichen Client).
]]
function Engine.tap(
	battle: Battle,
	unit: Unit,
	patternId: number,
	circleIndex: number,
	tapTime: number,
	now: number
): (number?, number?, boolean)
	if battle.ended or not battle.started or unit.defeated then
		return nil, nil, false
	end
	battle.now = now
	local action: Action? = unit.pending
	if action == nil or action.kind ~= "combo" or action.complete or action.id ~= patternId or action.plan ~= nil then
		return nil, nil, false
	end
	local circles = action.circles
	if circleIndex ~= math.floor(circleIndex) or circleIndex < action.nextIndex or circleIndex > #circles then
		return nil, nil, false
	end

	-- Übersprungene Kreise sind verpasst (die Kreise werden der Reihe nach getippt).
	for index = action.nextIndex, circleIndex - 1 do
		registerRating(battle, unit, action, index, Rules.RATING_MISSED)
	end

	local circle = circles[circleIndex]
	if tapTime < circle.appearAt then
		registerRating(battle, unit, action, circleIndex, Rules.RATING_MISSED)
		return Rules.RATING_MISSED, nil, true
	end

	local offset = tapTime - circle.hitAt
	local rating = Rules.rateOffset(offset, action.windowScale)
	registerRating(battle, unit, action, circleIndex, rating)
	return action.results[circleIndex], offset, false
end

--[[
	Ein Spieler meldet eine Block-Eingabe. pressTime = die Zeit, die der Server gelten lässt.
	Pro angekündigter Spezial zählt nur der erste Versuch. Ohne Ankündigung: Sperre.
	Rückgabe: (Events.BlockCode, Abstand zum Einschlag oder nil).
]]
function Engine.block(battle: Battle, unit: Unit, pressTime: number, now: number): (number, number?)
	if battle.ended or not battle.started or unit.defeated then
		return BC.Locked, nil
	end
	battle.now = now
	if now < unit.blockLockedUntil then
		emitTo(battle, unit, { T.BlockResult, false, BC.Locked })
		return BC.Locked, nil
	end

	local best: Action? = nil
	for _, enemy in enemyUnits(battle, unit) do
		local action: Action? = enemy.pending
		if action ~= nil and action.warned[unit.ref] and action.blocks[unit.ref] == nil then
			if best == nil or action.impactAt < best.impactAt then
				best = action
			end
		end
	end

	local block = BattleConfig.block
	if best == nil then
		unit.blockLockedUntil = now + block.whiffLockSeconds
		emitTo(battle, unit, { T.BlockResult, false, BC.Whiff })
		return BC.Whiff, nil
	end

	unit.blockLockedUntil = now + block.cooldownSeconds
	local from, to = Rules.blockWindow(best.impactAt, unit.traitBlockWindow)
	local code = BC.Ok
	if pressTime < from then
		code = BC.TooEarly
	elseif pressTime > to then
		code = BC.TooLate
	elseif math.abs(pressTime - best.impactAt) <= (tonumber(block.perfectSeconds) or 0) then
		code = BC.Perfect
	end
	local blocked = code == BC.Ok or code == BC.Perfect
	best.blocks[unit.ref] = if code == BC.Perfect then "perfect" else blocked
	if not blocked then
		unit.stats.blockFails += 1
	end
	if battle.mode == "Trainer" and blocked then
		local max = BattleConfig.super.maxCharge
		local gain = max * BLOCK_CHARGE * (if code == BC.Perfect then 2 else 1)
		local before = unit.super
		unit.super = math.min(max, before + gain)
		if unit.super > before then
			emit(battle, { T.Super, unit.ref, unit.super })
		end
		emitTo(battle, unit, { T.BlockResult, true, code, unit.super - before })
	else
		emitTo(battle, unit, { T.BlockResult, blocked, code })
	end
	return code, pressTime - best.impactAt
end

--- Ein Spieler löst die Super-Fähigkeit aus. Rückgabe: true, wenn sie startet.
function Engine.useSuper(battle: Battle, unit: Unit, now: number): boolean
	battle.now = now
	local fighter = canUseSuper(battle, unit)
	if fighter == nil then
		-- 13.12.2026: Leiste voll, aber gerade blockiert (eigene Spezial-Kombo, Betäubung, Wechsel): merken,
		-- autoSuper löst aus, sobald es geht (statt den Klick zu verwerfen)
		local pendingIsSuper = unit.pending ~= nil and unit.pending.kind == "super"
		if battle.started and not battle.ended and not unit.defeated and not pendingIsSuper
			and unit.super >= BattleConfig.super.maxCharge then
			unit.superQueued = true
			return true
		end
		return false
	end
	unit.superQueued = nil
	startSuper(battle, unit, fighter)
	return true
end

--- Eine Einheit verlässt den Kampf (Spieler geht oder gibt auf). Ihre Dinos gelten als K.O.
function Engine.removeUnit(battle: Battle, unit: Unit, now: number)
	battle.now = now
	unit.left = true
	if battle.cinematicUnit == unit then battle.cinematicUnit = nil end
	if battle.ended or unit.defeated then
		return
	end
	if unit.pending ~= nil then
		unit.pending = nil
		emit(battle, { T.ComboCancel, unit.ref })
	end
	for _, fighter in unit.fighters do
		fighter.alive = false
		fighter.onField = false
		fighter.hp = 0
	end
	unit.defeated = true
	unit.enterAt = nil
	emit(battle, { T.Left, unit.ref })
	checkSideDefeated(battle, unit.side, Events.EndReason.Forfeit)
end

--[[
	21.12.2026 Event-Boss mit EINEM Lebensbalken für mehrere Kämpfe (ChristmasBossService): zieht dem Boss den Schaden der
	anderen Gruppen ab. amount in HP dieses Kampfs. Bei 0 HP endet der Kampf als Sieg. Rückgabe: HP danach.
]]
function Engine.allyDamage(battle: Battle, unit: Unit, amount: number, now: number): number
	local fighter = unit.fighters[unit.active]
	if battle.ended or unit.defeated or fighter == nil or not fighter.alive then
		return 0
	end
	local whole = math.min(math.floor(amount), fighter.hp)
	if whole < 1 then
		return fighter.hp
	end
	battle.now = now
	fighter.hp -= whole
	emit(battle, { T.Hit, 0, unit.ref, whole, fighter.hp, HK.Dot, 0 })
	if fighter.hp <= 0 then
		knockOut(battle, unit, fighter, nil, nil)
		return 0
	end
	return fighter.hp
end

--- Bricht den Kampf ohne Sieger ab (z. B. Server fährt herunter).
function Engine.abort(battle: Battle)
	if not battle.ended then
		battle.ended = true
		battle.winnerSide = 0
		battle.endReason = Events.EndReason.Aborted
	end
end

--- Makro-Schutz: ab jetzt zählt jeder Kreis dieser Einheit höchstens als `ratingIndex` (nil = keine Grenze).
function Engine.setRatingCap(unit: Unit, ratingIndex: number?)
	unit.ratingCap = ratingIndex
end

--- 13.12.2026: Faktor auf die Super-Ladung pro bewertetem Kreis (1 = normal, gedeckelt 1..10).
function Engine.setSuperGain(unit: Unit, factor: number)
	unit.superGain = if type(factor) == "number" and factor == factor then math.clamp(factor, 1, 10) else 1
end

--- Zustand aller Einheiten für die Start-Nachricht und für einen Abgleich nach Verbindungsproblemen.
function Engine.snapshot(battle: Battle): { any }
	local list = {}
	for _, unit in battle.units do
		local dinos = {}
		for index, fighter in unit.fighters do
			local spec = fighter.spec
			dinos[index] = {
				id = spec.dinoId,
				variant = spec.variant,
				level = spec.level,
				rarity = spec.rarity,
				hybrid = spec.isHybrid,
				fossil = spec.fossilized,
				special = spec.special.id,
				maxHp = fighter.maxHp,
				hp = fighter.hp,
				alive = fighter.alive,
				charge = round2(fighter.charge),
				boss = spec.boss,
			}
		end
		table.insert(list, {
			ref = unit.ref,
			active = unit.active,
			onField = fieldFighter(unit) ~= nil,
			enterAt = unit.enterAt or 0,
			defeated = unit.defeated,
			super = unit.super,
			dinos = dinos,
		})
	end
	return list
end

return Engine
