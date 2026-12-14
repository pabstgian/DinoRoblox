--!strict
--[[
	BattleUIController/Anim.luau – Anbindung an Shared.Animations (Agent 34).

	Vertrag (docs/SCHNITTSTELLEN.md, Welle 3; docs/systeme/Animations.md):
	    Animations.play(model, name, opts?) -> Track?   name = "Idle", "Walk", "Attack", "Special",
	                                          "Super", "Hit", "KO", "Victory", "Roar"
	                                          opts u. a. style (Victory: Id der Siegesanimation),
	                                          side (Hit/KO: -1 links, +1 rechts), impactTime
	    Animations.stop(model, name?)

	Das Modul wird VERZÖGERT und mit pcall geladen: fehlt es (oder wirft es), liefert Anim.play false
	und die Arena spielt ihre einfachen Ersatz-Bewegungen (Arena.luau, Bewegungen am Wurzelteil).
	Fehlt es beim ersten Versuch, wird alle RETRY_SECONDS erneut nachgesehen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RETRY_SECONDS = 5

local Anim = {}

local provider: any = nil
local lastTry = -math.huge
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(message)
	end
end

local function getProvider(): any
	if provider ~= nil then
		return provider
	end
	local now = os.clock()
	if now - lastTry < RETRY_SECONDS then
		return nil
	end
	lastTry = now
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local module = if shared ~= nil then shared:FindFirstChild("Animations") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type((result :: any).play) == "function" then
			provider = result
		elseif not ok then
			warnOnce("load", `[BattleUI] Shared.Animations konnte nicht geladen werden: {tostring(result)}`)
		end
	end
	return provider
end

--- true, wenn Shared.Animations da ist.
function Anim.hasProvider(): boolean
	return getProvider() ~= nil
end

--- Spielt eine Animation über Shared.Animations. Rückgabe false, wenn es das Modul nicht gibt oder es
--- einen Fehler wirft (dann übernimmt die Ersatz-Bewegung der Arena).
function Anim.play(model: Model, name: string, opts: any?): boolean
	local p = getProvider()
	if p == nil then
		return false
	end
	local ok, result = pcall(p.play, model, name, opts)
	if not ok then
		warnOnce("play:" .. name, `[BattleUI] Animations.play("{name}") fehlgeschlagen: {tostring(result)}`)
		return false
	end
	-- Shared.Animations gibt die Spur zurück oder nil (Modell ohne Gelenke, unbekannter Name).
	return result ~= nil and result ~= false
end

--- Angriffsanimationen 11.12.2026: wie Anim.play, gibt aber die Spur zurück (Marker "Impact" …, impactTime)
--- oder nil (kein Modul, Modell ohne Gelenke, Fehler).
function Anim.playTrack(model: Model, name: string, opts: any?): any?
	local p = getProvider()
	if p == nil then
		return nil
	end
	local ok, result = pcall(p.play, model, name, opts)
	if not ok then
		warnOnce("play:" .. name, `[BattleUI] Animations.play("{name}") fehlgeschlagen: {tostring(result)}`)
		return nil
	end
	return if type(result) == "table" then result else nil
end

function Anim.stop(model: Model, name: string?)
	local p = getProvider()
	if p == nil or type(p.stop) ~= "function" then
		return
	end
	pcall(p.stop, model, name)
end

return Anim
