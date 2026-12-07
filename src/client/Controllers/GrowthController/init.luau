--!strict
--[[
	GrowthController – Live-Wachstum und Fossil-Zeremonie (Fehler-Runde B, 07.12.2026, ABGLEICH V1/V3).

	Hört auf die Level-Remotes des Servers (LevelingService):
	  - Leveling.XpGained  { uid, dinoId, gained, level, xp, xpNeeded, leveledUp }
	      Bei leveledUp wachsen die eigenen Kampf-Modelle (Attribut LiveGrowth, gesetzt von
	      BattleUIController/Arena.luau) sanft auf die neue Grösse (DinoBuilder.tweenScale), mit kurzem Leuchten.
	  - Leveling.Fossilized { uid, dinoId, variant, rarity, level, trophyId, trophyIsNew, modelScaleFrom/To, ... }
	      Kurzer Effekt (Partikel + Farbblitz) an allen sichtbaren eigenen Modellen dieses Dinos und eine Meldung.

	Begleiter und Park brauchen hier nichts: Der Server meldet Level und Fossil dort ohnehin an alle Spieler
	(Attribut "Companions", Park.SlotChanged). CompanionController und ParkController lassen das Modell dann
	selbst sanft wachsen. Dieser Controller findet die Modelle über den CollectionService-Tag "DinoModel"
	(DinoBuilder) und die Attribute DinoId, OwnerUserId, Level, Fossil, Rarity, Scale, ScaleMin/ScaleMax.

	Öffentlich:
	  GrowthController.playFossilFx(model)          Effekt an einem Modell
	  GrowthController.playLevelFx(model)           kurzes Leuchten
	  GrowthController.growModel(model, level, fossil?)  Modell auf neues Level wachsen lassen

	STUDIO-TEST: Partikel-Grösse und -Menge, Farbe des Blitzes, Lesbarkeit der Meldung.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net") :: ModuleScript)
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local Config = require(Shared:WaitForChild("Config") :: ModuleScript)

local GrowthController = {}

--- Einstellungen (alle offen, leicht änderbar).
GrowthController.Settings = {
	--- Leuchten beim Level-Up (Kampf-Modell).
	levelColor = Color3.fromRGB(255, 214, 92),
	levelFlashSeconds = 0.8,
	--- Fossil-Effekt: Farbe von Blitz und Partikeln (Knochen/Sand), Dauer, Partikelzahl.
	fossilColor = Color3.fromRGB(236, 220, 180),
	fossilFlashSeconds = 1.4,
	fossilParticles = 40,
	--- Meldung nach dem Fossilisieren (%s = Name). Die Bestätigung selbst meldet schon Actions.luau.
	fossilToast = "%s ist jetzt ein Fossil: +%d %% Kampfwerte, %d %% grösser.",
	fossilToastSeconds = 5,
	--- Höchstens so viele Modelle pro Ereignis bekommen einen Effekt (Leistung).
	maxModelsPerEvent = 8,
}

local localPlayer = Players.LocalPlayer

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local kitModule: any = nil
local function getKit(): any
	if kitModule == nil then
		local ok, result = pcall(function()
			local client = script.Parent.Parent
			return require(client:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
		end)
		kitModule = if ok then result else false
	end
	return if kitModule then kitModule else nil
end

local function toast(text: string, kind: string, seconds: number)
	local kit = getKit()
	if kit and kit.toast then
		pcall(kit.toast, text, kind, seconds)
	end
end

local function displayName(dinoId: string): string
	local dino = Config.Dinos.get(dinoId)
	if dino then
		return dino.displayName
	end
	local hybrid = Config.Hybrids.get(dinoId)
	if hybrid then
		return hybrid.displayName
	end
	return dinoId
end

--- Eigene, sichtbare Modelle eines Dinos (Tag "DinoModel", Attribut OwnerUserId = eigener Spieler).
--- onlyLive = true: nur Modelle, die hier wachsen sollen (Kampf, Attribut LiveGrowth).
local function findOwnModels(dinoId: string, uid: string?, onlyLive: boolean): { Model }
	local out: { Model } = {}
	for _, inst in CollectionService:GetTagged(DinoBuilder.Settings.tag) do
		if
			inst:IsA("Model")
			and inst:GetAttribute("DinoId") == dinoId
			and inst:GetAttribute("OwnerUserId") == localPlayer.UserId
			and (not onlyLive or inst:GetAttribute("LiveGrowth") == true)
		then
			local modelUid = inst:GetAttribute("Uid")
			if uid == nil or modelUid == nil or modelUid == uid then
				table.insert(out, inst)
				if #out >= GrowthController.Settings.maxModelsPerEvent then
					break
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Effekte
---------------------------------------------------------------------------

local function flash(model: Model, color: Color3, seconds: number)
	local highlight = Instance.new("Highlight")
	highlight.Name = "GrowthFlash"
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.3
	highlight.OutlineTransparency = 0
	highlight.Parent = model
	TweenService:Create(highlight, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(highlight, seconds + 0.2)
end

local function burst(model: Model, color: Color3, count: number)
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local extents = model:GetExtentsSize()
	local attachment = Instance.new("Attachment")
	attachment.Name = "GrowthBurst"
	attachment.Position = Vector3.new(0, extents.Y * 0.5, 0)
	attachment.Parent = root
	local size = math.clamp(extents.Y * 0.08, 0.3, 2.5)
	local emitter = Instance.new("ParticleEmitter")
	-- Standard-Textur von Roblox (keine erfundene Asset-ID)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.5
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.6, 1.3)
	emitter.Speed = NumberRange.new(extents.Y * 0.6, extents.Y * 1.4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -extents.Y * 0.8, 0)
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(count)
	Debris:AddItem(attachment, 2)
end

--- Kurzes Leuchten (Level-Up).
function GrowthController.playLevelFx(model: Model)
	local s = GrowthController.Settings
	pcall(flash, model, s.levelColor, s.levelFlashSeconds)
end

--- Fossil-Effekt: Farbblitz und Knochenstaub.
function GrowthController.playFossilFx(model: Model)
	local s = GrowthController.Settings
	pcall(flash, model, s.fossilColor, s.fossilFlashSeconds)
	pcall(burst, model, s.fossilColor, s.fossilParticles)
end

--- Lässt ein Modell auf ein neues Level (und optional Fossil) wachsen. Grenzen: Attribute ScaleMin/ScaleMax.
function GrowthController.growModel(model: Model, level: number, fossil: boolean?)
	local oldLevel = model:GetAttribute("Level")
	local oldFossil = model:GetAttribute("Fossil") == true
	local newFossil = if fossil == nil then oldFossil else fossil
	local currentAttr = model:GetAttribute("Scale")
	local current = if type(currentAttr) == "number" then currentAttr else 1
	local dinoId = model:GetAttribute("DinoId")
	local rarity = model:GetAttribute("Rarity")

	local target: number
	if type(dinoId) == "string" and type(rarity) == "string" then
		target = DinoBuilder.scaleFor(level, rarity, dinoId, newFossil)
	else
		-- Ohne Seltenheit: Verhältnis der Level-Faktoren auf die jetzige Grösse anwenden
		local before = Config.Leveling.getLevelScale(if type(oldLevel) == "number" then oldLevel else level, oldFossil)
		local after = Config.Leveling.getLevelScale(level, newFossil)
		target = current * after / math.max(before, 1e-3)
	end
	local minAttr = model:GetAttribute("ScaleMin")
	local maxAttr = model:GetAttribute("ScaleMax")
	if type(minAttr) == "number" then
		target = math.max(target, minAttr)
	end
	if type(maxAttr) == "number" then
		target = math.min(target, maxAttr)
	end

	model:SetAttribute("Level", level)
	model:SetAttribute("Fossil", newFossil)
	DinoBuilder.updateNameplate(model)
	if math.abs(target - current) > 1e-3 then
		DinoBuilder.tweenScale(model, target)
	end
end

---------------------------------------------------------------------------
-- Ereignisse vom Server
---------------------------------------------------------------------------

local function onXpGained(payload: any)
	if type(payload) ~= "table" or payload.leveledUp ~= true then
		return
	end
	local dinoId = payload.dinoId
	local level = payload.level
	if type(dinoId) ~= "string" or type(level) ~= "number" then
		return
	end
	local uid = if type(payload.uid) == "string" then payload.uid else nil
	for _, model in findOwnModels(dinoId, uid, true) do
		local oldLevel = model:GetAttribute("Level")
		if type(oldLevel) ~= "number" or oldLevel < level then
			GrowthController.growModel(model, level, nil)
			GrowthController.playLevelFx(model)
		end
	end
end

local function onFossilized(payload: any)
	if type(payload) ~= "table" or type(payload.dinoId) ~= "string" then
		return
	end
	local dinoId: string = payload.dinoId
	local uid = if type(payload.uid) == "string" then payload.uid else nil
	-- Begleiter und Park wachsen selbst (Server-Daten); hier nur der Effekt an allen eigenen Modellen.
	for _, model in findOwnModels(dinoId, uid, false) do
		GrowthController.playFossilFx(model)
		if model:GetAttribute("LiveGrowth") == true then
			GrowthController.growModel(model, if type(payload.level) == "number" then payload.level else 1, true)
		end
	end
	local fossilize = Config.Leveling.fossilize
	local statPercent = math.floor(((fossilize.statMultiplier or 1) - 1) * 100 + 0.5)
	local sizePercent = math.floor((fossilize.modelScaleBonus or 0) * 100 + 0.5)
	local s = GrowthController.Settings
	toast(string.format(s.fossilToast, displayName(dinoId), statPercent, sizePercent), "success", s.fossilToastSeconds)
end

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function GrowthController:Init() end

function GrowthController:Start()
	local okXp, xpRemote = pcall(Net.event, "Leveling", "XpGained")
	if okXp and xpRemote then
		xpRemote.OnClientEvent:Connect(function(payload: any)
			local ok, err = pcall(onXpGained, payload)
			if not ok then
				warn(`[GrowthController] XpGained: {err}`)
			end
		end)
	else
		warn("[GrowthController] Remote Leveling.XpGained fehlt.")
	end
	local okFossil, fossilRemote = pcall(Net.event, "Leveling", "Fossilized")
	if okFossil and fossilRemote then
		fossilRemote.OnClientEvent:Connect(function(payload: any)
			local ok, err = pcall(onFossilized, payload)
			if not ok then
				warn(`[GrowthController] Fossilized: {err}`)
			end
		end)
	else
		warn("[GrowthController] Remote Leveling.Fossilized fehlt.")
	end
end

return GrowthController
