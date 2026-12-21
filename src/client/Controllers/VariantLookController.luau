--!strict
--[[
	VariantLookController – 12.12.2026 (Wunsch des Nutzers): Varianten-Aura in der Welt.

	DinoBuilder.applyVariant -> VariantLook.decorate legt an jeden Varianten-Dino Funkel-Punkte, Partikel-Aura,
	Licht und ein (ausgeschaltetes) Highlight und setzt den Tag "VariantLook". Dieser Controller kümmert sich um
	alle so markierten Modelle in workspace (Begleiter, Arena, Park, Lobby):
	  - Aura (Partikel + Licht) nur bis VariantLook.auraDistance Studs von der Kamera an
	  - Highlight nur für die nächsten VariantLook.maxHighlights Modelle (Roblox zeigt max. 31 Highlights),
	    nicht, wenn das Modell schon ein eigenes Highlight hat (z. B. Treffer-Highlight in der Arena)
	  - Rainbow/Neon/Galaxy/Shadow/Gold/Shiny-Highlight animiert (VariantLook.step)
	Modelle in ViewportFrames (Karten, Ei-Show) lässt er in Ruhe: dort wirken nur Farben und Funkel-Punkte,
	die 2D-Aura kommt aus UIStyle.Kit.VariantFrame bzw. DrawUIController.VariantFx.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VariantLookController = {}

local VariantLook: any = nil
local tracked: { [Model]: boolean } = {}
local lit: { [Model]: string } = {}
local cullTimer = 0
local stepTimer = 0

local CULL_SECONDS = 0.3
-- 20.12.2026: Handy-Modus: jedes Highlight ist ein eigener Bild-Durchgang, Auren sind teure Partikel
local PHONE_HIGHLIGHTS = 5
local PHONE_AURA_FACTOR = 0.6
local DeviceMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
-- 17.12.2026 (Wunsch des Nutzers: Performance ohne Qualitätsverlust): Funkel-Tweens erst so weit weg pausieren
-- (andere Zeitalter liegen 4000 Studs entfernt), in Sichtweite laufen sie wie bisher.
local SPECK_PAUSE_DISTANCE = 1000

local function hasForeignHighlight(model: Model): boolean
	for _, child in model:GetChildren() do
		if child:IsA("Highlight") and child.Name ~= VariantLook.HIGHLIGHT and child.Enabled then
			return true
		end
	end
	return false
end

local function setHighlight(model: Model, on: boolean)
	local hl = model:FindFirstChild(VariantLook.HIGHLIGHT)
	if hl and hl:IsA("Highlight") and hl.Enabled ~= on then
		hl.Enabled = on
	end
end

local function cull()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local camPos = camera.CFrame.Position
	local list: { { model: Model, dist: number } } = {}
	for model in tracked do
		if model.Parent == nil then
			tracked[model] = nil
			lit[model] = nil
		elseif model:IsDescendantOf(workspace) then
			local ok, pivot = pcall(model.GetPivot, model)
			local dist = if ok then (pivot.Position - camPos).Magnitude else math.huge
			table.insert(list, { model = model, dist = dist })
		end
	end
	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	table.clear(lit)
	local shown = 0
	local phone = DeviceMode.isPhone()
	local maxHighlights = if phone then math.min(PHONE_HIGHLIGHTS, VariantLook.maxHighlights) else VariantLook.maxHighlights
	local auraDistance = VariantLook.auraDistance * (if phone then PHONE_AURA_FACTOR else 1)
	for _, entry in list do
		local model = entry.model
		local near = entry.dist <= auraDistance
		local specksOn = entry.dist <= SPECK_PAUSE_DISTANCE -- 17.12.2026
		if model:GetAttribute("VariantSpecksOn") ~= specksOn and type(VariantLook.setSpecks) == "function" then
			-- false = einige Tweens noch in ihrer Verzögerung: Attribut nicht setzen, beim nächsten Durchlauf erneut
			if VariantLook.setSpecks(model, specksOn) ~= false then
				model:SetAttribute("VariantSpecksOn", specksOn)
			end
		end
		local auraOn = model:GetAttribute("VariantAuraOn")
		if auraOn ~= near then
			VariantLook.setAura(model, near)
			model:SetAttribute("VariantAuraOn", near)
		end
		local want = near and shown < maxHighlights and not hasForeignHighlight(model)
		setHighlight(model, want)
		if want then
			shown += 1
			local variant = model:GetAttribute("VariantLook")
			if type(variant) == "string" then
				lit[model] = variant
			end
		end
	end
end

local function track(instance: Instance)
	if instance:IsA("Model") then
		tracked[instance] = true
	end
end

function VariantLookController:Start()
	local shared = ReplicatedStorage:WaitForChild("Shared")
	local modules = shared:WaitForChild("Modules")
	local module = modules:WaitForChild("VariantLook", 10)
	if module == nil then
		warn("[VariantLook] Modul fehlt")
		return
	end
	VariantLook = require(module :: ModuleScript)
	for _, instance in CollectionService:GetTagged(VariantLook.TAG) do
		track(instance)
	end
	CollectionService:GetInstanceAddedSignal(VariantLook.TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(VariantLook.TAG):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			tracked[instance] = nil
			lit[instance] = nil
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		cullTimer += dt
		if cullTimer >= CULL_SECONDS then
			cullTimer = 0
			cull()
		end
		-- 19.12.2026: Farbwechsel der Highlights 30-mal je Sekunde, mehr sieht man nicht
		stepTimer += dt
		if stepTimer < 1 / 31 then
			return
		end
		stepTimer = 0
		local t = os.clock()
		for model, variant in lit do
			VariantLook.step(model, variant, t)
		end
	end)
end

return VariantLookController
