--!strict
--[[
	MenuController/BoostInfo.luau – aktive Glück-Boosts mit Restzeit (Shop-Ausbau 08.12.2026).

	Gemeinsam für den Shop-Reiter "Tränke & Boosts" (Windows/Shop.luau), die HUD-Leiste "aktive Boosts"
	(BoostHud.luau) und den Glück-Tooltip im HUD (Hud.luau). Der Client zeigt nur an.

	Quelle ist die Glück-Aufschlüsselung des Servers (State "luck" = Draw.LuckUpdate / Draw.GetLuck), Feld
	`activeBoosts` = { { id = "luckBoost"|"potion"|"maxLuck"|"server", label, multiplier, multiplierText, expiresAt } }
	(fertig sortiert, nur Laufendes; Server-Glück gilt für alle und steht dort auch drin).
	Fehlt das Feld (Server-Teil noch alt), baut BoostInfo die Liste aus den einzelnen Feldern der Aufschlüsselung
	(luckBoostActive, potionActive, maxLuckActive, server) und aus dem Monetization-Status (luckPotion, maxLuck).

	    local list = BoostInfo.active()      -- { { id, label, multiplier, multiplierText, expiresAt, remaining } }
	    BoostInfo.capped()                   -- true, wenn der Deckel Luck.stacking.maxBoostProduct griff
	    BoostInfo.cappedText()               -- "Boost-Deckel erreicht: zusammen höchstens ×100"
	    BoostInfo.text("serverEndsNote")     -- Text aus Config/Monetization.texts (mit Ersatz)
	    BoostInfo.mult(5)                    -- "×5"
	    BoostInfo.look("potion")             -- "potion", "purple" (Icon-Name, Theme.colors-Schlüssel; UI-Stil 08.12.2026)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Monetization: any = require(ConfigFolder:WaitForChild("Monetization") :: ModuleScript)
local Luck: any = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)

local State = require(script.Parent.State)
local Util = require(script.Parent.Util)

local BoostInfo = {}

export type Boost = {
	id: string,
	label: string,
	multiplier: number,
	multiplierText: string,
	expiresAt: number,
	remaining: number,
}

local texts: { [string]: any } = if type(Monetization.texts) == "table" then Monetization.texts else {}

--- Ersatztexte, falls Config/Monetization.texts einen Schlüssel nicht hat (lokaler Standard).
local FALLBACK_TEXTS: { [string]: string } = {
	luckBoostLabel = "2× Glück gratis",
	potionLabel = "Glückstrank",
	maxLuckLabel = "Max-Glück",
	serverLuckLabel = "Server-Glück",
	afterglowLabel = "Nach dem Einschlag",
	serverEndsNote = "Gilt nur für diesen Server und endet, wenn der Server schliesst.",
	pendingConfirmation = "Danke! {name} wird aktiv, sobald Roblox den Kauf bestätigt (meist nach wenigen Sekunden).",
	nukeCooldown = "Der nächste Meteor ist in {time} bereit.",
	nukeBusy = "Ein Meteor ist schon unterwegs. Bitte warte kurz.",
	serverLuckFull = "Server-Glück ist schon für mehr als {minutes} Min. gekauft. Bitte später nochmal.",
	rebirthSkipFull = "Du hast schon {count} Rebirth-Skips. Benutze zuerst einen.",
	serverLuckAnnounce = "{name} hat Server-Glück {multiplier} gekauft!",
	serverLuckAnnounceSub = "Alle im Server: {multiplier} Glück für {minutes} Min.",
	meteorAnnounce = "{name} hat eine Meteor-Nuke gezündet!",
	meteorAnnounceSub = "Alle Dinos sind kurz versteinert. Danach: {multiplier} Glück für alle für {minutes} Min.",
}

--- Boost-Art -> Text-Schlüssel der Standard-Bezeichnung (der Server schickt normalerweise `label` mit).
local DEFAULT_LABELS: { [string]: string } = {
	luckBoost = "luckBoostLabel",
	potion = "potionLabel",
	maxLuck = "maxLuckLabel",
	server = "serverLuckLabel",
}

--- Text aus Config/Monetization.texts (oder Ersatz), {Platzhalter} gefüllt.
function BoostInfo.text(key: string, values: { [string]: any }?): string
	local template = texts[key]
	if type(template) ~= "string" or template == "" then
		template = FALLBACK_TEXTS[key] or key
	end
	local map = values or {}
	return (string.gsub(template :: string, "{(%w+)}", function(name: string): string
		local value = map[name]
		if value == nil then
			return "{" .. name .. "}"
		end
		return tostring(value)
	end))
end

--- Faktor als Text ("×5"), wie überall über Config.Luck formatiert.
function BoostInfo.mult(value: any): string
	local n = tonumber(value)
	if n == nil then
		return ""
	end
	local ok, text = pcall(Luck.formatMultiplier, n)
	if ok and type(text) == "string" then
		return text
	end
	return "×" .. tostring(n)
end

local function defaultLabel(id: string, luck: any): string
	if id == "server" and type(luck) == "table" and luck.serverSource == "afterglow" then
		return BoostInfo.text("afterglowLabel")
	end
	local key = DEFAULT_LABELS[id]
	return if key then BoostInfo.text(key) else id
end

local function push(list: { Boost }, id: string, label: any, multiplier: any, multiplierText: any, expiresAt: any, luck: any)
	local expires = tonumber(expiresAt)
	if expires == nil then
		return
	end
	local remaining = Util.secondsUntil(expires)
	if remaining <= 0 then
		return
	end
	local mult = tonumber(multiplier) or 1
	table.insert(list, {
		id = id,
		label = if type(label) == "string" and label ~= "" then label else defaultLabel(id, luck),
		multiplier = mult,
		multiplierText = if type(multiplierText) == "string" and multiplierText ~= ""
			then multiplierText
			else BoostInfo.mult(mult),
		expiresAt = expires,
		remaining = remaining,
	})
end

local function has(list: { Boost }, id: string): boolean
	for _, entry in list do
		if entry.id == id then
			return true
		end
	end
	return false
end

--- Laufende Boosts mit Restzeit (Sekunden > 0), in Server-Reihenfolge.
function BoostInfo.active(): { Boost }
	local list: { Boost } = {}
	local luck = State.get("luck")
	if type(luck) == "table" and type(luck.activeBoosts) == "table" then
		for _, entry in luck.activeBoosts do
			if type(entry) == "table" then
				push(list, tostring(entry.id or "?"), entry.label, entry.multiplier, entry.multiplierText, entry.expiresAt, luck)
			end
		end
		return list
	end

	-- Ersatz: Server ohne `activeBoosts` (alte Aufschlüsselung)
	if type(luck) == "table" then
		if luck.luckBoostActive then
			push(list, "luckBoost", nil, 2, nil, luck.luckBoostExpiresAt, luck)
		end
		if luck.potionActive then
			push(list, "potion", nil, luck.potion or 2, nil, luck.potionExpiresAt, luck)
		end
		if luck.maxLuckActive then
			push(list, "maxLuck", nil, luck.maxLuck or 2, nil, luck.maxLuckExpiresAt, luck)
		end
		if (tonumber(luck.server) or 1) > 1 then
			push(list, "server", nil, luck.server, nil, luck.serverExpiresAt, luck)
		end
	end
	local status = State.get("monetization")
	if type(status) == "table" then
		local potion = status.luckPotion
		if not has(list, "potion") and type(potion) == "table" and potion.active then
			push(list, "potion", nil, potion.multiplier or 2, nil, potion.expiresAt, luck)
		end
		local maxLuck = status.maxLuck
		if not has(list, "maxLuck") and type(maxLuck) == "table" and maxLuck.active then
			push(list, "maxLuck", nil, maxLuck.multiplier or 2, nil, maxLuck.expiresAt, luck)
		end
	end
	return list
end

--- true, wenn der Deckel für alle gekauften Faktoren zusammen gegriffen hat (Luck.stacking.maxBoostProduct).
function BoostInfo.capped(): boolean
	local luck = State.get("luck")
	return type(luck) == "table" and luck.boostCapped == true
end

--- Hinweis-Text zum Deckel.
function BoostInfo.cappedText(): string
	local stacking = if type(Luck.stacking) == "table" then Luck.stacking else {}
	local maxProduct = tonumber(stacking.maxBoostProduct)
	if maxProduct then
		return `Boost-Deckel erreicht: alle Boosts zusammen höchstens {BoostInfo.mult(maxProduct)}.`
	end
	return "Boost-Deckel erreicht: mehr Boosts erhöhen dein Glück gerade nicht weiter."
end

--- UI-Stil-Runde 08.12.2026 (nur Anzeige): Icon-Name (Config/UiIcons) und Farb-Schlüssel (Theme.colors) je Boost-Art.
local LOOKS: { [string]: { icon: string, color: string } } = {
	luckBoost = { icon = "luck", color = "luck" },
	potion = { icon = "potion", color = "purple" },
	maxLuck = { icon = "star", color = "accent" },
	server = { icon = "boost", color = "info" },
}

--- Aussehen eines Boosts: (Icon-Name, Theme.colors-Schlüssel). Unbekannt: Blitz in Blau.
function BoostInfo.look(id: string): (string, string)
	local entry = LOOKS[id]
	if entry then
		return entry.icon, entry.color
	end
	return "boost", "info"
end

return BoostInfo
