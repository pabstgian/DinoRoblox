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
	    BoostInfo.activeAll()                -- active() + Gratis-Zeit-Boosts der Spielzeit + Sitzungs-Gamepass (Phase 2 UI)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Monetization: any = require(ConfigFolder:WaitForChild("Monetization") :: ModuleScript)
local Luck: any = require(ConfigFolder:WaitForChild("Luck") :: ModuleScript)
-- 16.12.2026: Geld-Trank / Knochen-Trank (Symbol und Farbe aus der Config)
local IncomePotions: any = require(ConfigFolder:WaitForChild("IncomePotions") :: ModuleScript)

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
	luckBoostLabel = "2× luck free",
	potionLabel = "Luck Potion",
	maxLuckLabel = "Max Luck",
	serverLuckLabel = "Server Luck",
	afterglowLabel = "After the impact",
	serverEndsNote = "Only for this server, ends when the server closes.",
	pendingConfirmation = "Thank you! {name} becomes active as soon as Roblox confirms the purchase (usually after a few seconds).",
	nukeCooldown = "The next meteor is ready in {time}.",
	nukeBusy = "A meteor is already on its way. Please wait a moment.",
	serverLuckFull = "Server luck is already bought for more than {minutes} min. Please try again later.",
	rebirthSkipFull = "You already have {count} rebirth skips. Use one first.",
	serverLuckAnnounce = "{name} bought server luck {multiplier}!",
	serverLuckAnnounceSub = "Everyone on the server: {multiplier} luck for {minutes} min.",
	meteorAnnounce = "{name} launched a Meteor Nuke!",
	meteorAnnounceSub = "All dinos turn to stone for a moment. Then: {multiplier} luck for everyone for {minutes} min.",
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
		return `Boost cap reached: all boosts together at most {BoostInfo.mult(maxProduct)}.`
	end
	return "Boost cap reached: more boosts won't raise your luck right now."
end

---------------------------------------------------------------------------
-- Phase 2 UI 09.12.2026: alle laufenden Boosts für die Boost-Leiste oben im HUD
---------------------------------------------------------------------------
local playtimeController: any = nil

--- Stand des PlaytimeController (nil, solange keiner da ist). Verzögert geladen (kein Kreis beim Start).
local function playtimeState(): any
	if playtimeController == nil then
		local menuFolder = script.Parent
		local controllers = if menuFolder then menuFolder.Parent else nil
		local module = if controllers then controllers:FindFirstChild("PlaytimeController") else nil
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local ok, result = pcall(require, module)
		playtimeController = if ok and type(result) == "table" then result else false
	end
	if playtimeController == false or type(playtimeController.getState) ~= "function" then
		return nil
	end
	local ok, s = pcall(playtimeController.getState)
	return if ok and type(s) == "table" then s else nil
end

--- Wie active(), dazu die Gratis-Zeit-Boosts aus der Spielzeit (Triple Open, Auto Open, Fast Open; Playtime-Stand
--- `timeBoosts`, ids "pass_<Key>", Faktor-Text leer) und der Sitzungs-Gamepass der 60-Min-Belohnung (id "session",
--- remaining = -1: gilt bis zum Verlassen des Servers). Glück-Boosts zuerst, danach nach Restzeit.
function BoostInfo.activeAll(): { Boost }
	local list = BoostInfo.active()
	local s = playtimeState()
	if s == nil then
		return list
	end
	if type(s.timeBoosts) == "table" then
		for _, entry in s.timeBoosts do
			if type(entry) == "table" and type(entry.id) == "string" and not has(list, entry.id) then
				local before = #list
				push(list, entry.id, entry.label, 1, nil, entry.expiresAt, nil)
				local added = list[#list]
				if #list > before and added then
					added.multiplierText = ""
				end
			end
		end
	end
	local pass = s.sessionPass
	if type(pass) == "table" and type(pass.key) == "string" and not has(list, "session") then
		table.insert(list, {
			id = "session",
			label = if type(pass.name) == "string" then pass.name else pass.key,
			multiplier = 1,
			multiplierText = "",
			expiresAt = 0,
			remaining = -1,
		})
	end
	return list
end

--- UI-Stil-Runde 08.12.2026 (nur Anzeige): Icon-Name (Config/UiIcons) und Farb-Schlüssel (Theme.colors) je Boost-Art.
--- Phase 2 UI 09.12.2026: Gratis-Zeit-Boosts (pass_*) und Sitzungs-Gamepass (session) dazu.
local LOOKS: { [string]: { icon: string, color: string } } = {
	luckBoost = { icon = "luck", color = "luck" },
	potion = { icon = "luckPotion", color = "purple" },
	maxLuck = { icon = "star", color = "accent" },
	server = { icon = "boost", color = "info" },
	pass_TripleOpen = { icon = "tripleOpen", color = "accent" },
	pass_AutoOpen = { icon = "draw", color = "info" },
	pass_FastOpen = { icon = "speed", color = "info" },
	session = { icon = "pass", color = "accent" },
}

--- Aussehen eines Boosts: (Icon-Name, Theme.colors-Schlüssel). Unbekannt: Blitz in Blau.
function BoostInfo.look(id: string): (string, string)
	if string.find(id, "^potion:") then -- 20.12.2026: weitere aktive Tränke ("potion:LuckPotionX5")
		id = "potion"
	end
	local entry = LOOKS[id]
	if entry then
		return entry.icon, entry.color
	end
	-- 16.12.2026: Geld-Trank (Münzen, gold) / Knochen-Trank (Knochen, blau), Config/IncomePotions
	local income = IncomePotions.byId[id]
	if income then
		return income.icon, income.color
	end
	return "boost", "info"
end

return BoostInfo
