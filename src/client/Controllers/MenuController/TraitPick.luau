--!nonstrict
--[[
	MenuController/TraitPick.luau – Trait-Wahl nach einem Rebirth (Welle D 08.12.2026, Config/Traits.luau),
	Neubau Phase 2 UI 09.12.2026 (Referenz 01_Trait-Auswahl, Neubau-Prompt "1. Trait-Auswahl").

	Neuer Baukasten (UIStyle/Kit), Band "menus" (DisplayOrder 16), eigene Ebene mit ZIndex 50 über allen Tafeln,
	mit Abdunkeln und Blur (Kit.fx.open). Unter Welten-Effekt (17), Rebirth-Effekt (18), Dialogen (19), Zieh-UI,
	Kampf-UI und Toasts.

	    local pick = TraitPick.new(ctx)
	    pick.show()        -- zeigt das offene Angebot aus State "rebirth" (state.traitOffer); ohne Angebot: nichts
	    pick.hide()
	    pick.isOpen()
	    pick.refresh()     -- neu zeichnen, falls offen (nach State "rebirth", z. B. nach "Neu würfeln")
	    pick.offerKey()    -- "index:id,..." des offenen Angebots ("" = keins)
	    pick.onPicked = function(result, offerKey) end
	    pick.onLater = function() end

	Aufbau (wie Referenz 01):
	  Titel "WÄHLE DEINEN TRAIT!" (gold, LuckiestGuy), darunter "Belohnung für Rebirth N · gehört dir für immer",
	  oben rechts der rote X-Knopf (= "Später": das Angebot bleibt offen, Rebirth-Fenster "Trait wählen").
	  Drei grosse Karten in der Farbe ihrer Seltenheit (Theme.traitRarity: Gewöhnlich grau, Selten blau, Episch lila,
	  Legendär gold):
	    oben links "LV n" (goldene Pille, Stufe nach der Wahl), oben rechts die Seltenheit (Pille)
	    Bildfeld: weicher Lichtschein, Maskottchen (3D-Dino passend zum Trait, SETTINGS.mascots, Attribut "MascotSlot" für ein
	              späteres eigenes Bild) und das Trait-Icon als Requisit
	    Eingerücktes Namensband, dunkles Feld mit der Wirkung (+ "Hast du: …"), unten 3 Sterne
	    (gefüllt nach Seltenheit). Episch: Glanz-Sweep, Legendär: pulsierende Aura.
	  Die ganze Karte ist der Knopf: Tippen wählt (Rebirth.ChooseTrait(index, id)). Erfolg: die Karte wächst, die
	  anderen fliegen weg, Glitzer, dann zu. Unten Mitte "Neu würfeln" (Robux, Welle E: Rebirth.RerollTraits; mit
	  gespeichertem Guthaben gratis). Verlangt der Server zuerst die Chancen ("oddsRequired"), erscheint der
	  Chancen-Dialog der Menüs (altes Kit, DisplayOrder 10): solange ist die Trait-Wahl ausgeblendet.
	Der SERVER prüft alles (Index gehört zum gespeicherten Angebot, ID passt). Nur Anzeige und Wunsch an den Server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Aura = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Aura") :: ModuleScript)

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Traits = require(ConfigFolder:WaitForChild("Traits") :: ModuleScript)
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)

-- Offene Werte (Standard, leicht änderbar). Masse in virtuellen Pixeln.
local SETTINGS = {
	--- Karten: Wunschgrösse (PC) und Abstand; auf kleinem Platz kleiner (Seitenverhältnis bleibt höchstens cardRatio).
	cardWidth = 330,
	cardHeight = 440,
	cardGap = 32,
	cardGapCompact = 20,
	cardRatio = 0.75,
	--- Titel und Untertitel
	titleSize = 54,
	titleSizeCompact = 30,
	subtitleSize = 19,
	subtitleSizeCompact = 13,
	--- Knopf "Neu würfeln"
	rerollSize = Vector2.new(300, 58),
	rerollSizeCompact = Vector2.new(230, 42),
	--- Ebene über allen Tafeln im Band "menus"
	zIndex = 50,
	--- Karten fliegen nacheinander ein (Sekunden Abstand).
	cardStagger = 0.08,
	--- Schutz, falls der Server nie antwortet: danach darf wieder geklickt werden (Sekunden).
	busyTimeoutSeconds = 15,
	--- Maskottchen im Bildfeld: passender Dino je Trait (22.12.2026, Wunsch des Nutzers: nicht immer der T-Rex).
	--- { Dino-ID, Variante? }. "Species_<DinoId>" zeigt genau diesen Dino.
	mascots = {
		Carnivore = { "Carnotaurus" },
		Herbivore = { "Triceratops" },
		Flyer = { "Quetzalcoatlus" },
		Aquatic = { "Mosasaurus" },
		TriasTeam = { "Postosuchus" },
		KreideTeam = { "Ankylosaurus" },
		Lexicon = { "Parasaurolophus" },
		HybridPower = { "Rexatops" },
		HybridCrit = { "Stegorex" },
		HybridCharge = { "Spinorex" },
		LuckGold = { "Stegosaurus", "Gold" },
		LuckShadow = { "Velociraptor", "Shadow" },
		LuckLegendary = { "Spinosaurus" },
		LuckMythic = { "Therizinosaurus" },
		LuckSecret = { "Giganotosaurus" },
		PackDiscount = { "Oviraptor" },
		PetCoins = { "Dodo" },
		KoHeal = { "Yutyrannus" },
		ComboWindow = { "Pachycephalosaurus" },
		FossilsPerWin = { "Dilophosaurus" },
		BlockWindow = { "Euoplocephalus" },
		FusionDiscount = { "Dimetrodon" },
		XpBoost = { "Allosaurus" },
	} :: { [string]: { string } },
	--- Neue Traits ohne Eintrag: Dino nach der Position der Karte
	mascotFallback = { "Allosaurus", "Triceratops", "Baryonyx" },
	--- Sterne je Seltenheit (gefüllt von 3).
	stars = { Common = 1, Rare = 2, Epic = 3, Legendary = 3 },
	--- Gewählt: so lange läuft die Freude-Animation, bevor die Wahl zugeht (Sekunden).
	celebrateSeconds = 1.0,
}

--- Farben der "LV"-Pille (Gold).
local LEVEL_PAIR = { top = Color3.fromRGB(255, 226, 122), bottom = Color3.fromRGB(255, 176, 32) }

local TraitPick = {}

local dinoBuilder: any = nil
local function builder(): any
	if dinoBuilder == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local modules = shared and shared:FindFirstChild("Modules")
		local module = modules and modules:FindFirstChild("DinoBuilder")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			dinoBuilder = if ok and type(result) == "table" then result else false
		else
			dinoBuilder = false
		end
	end
	return if dinoBuilder == false then nil else dinoBuilder
end

--- Maskottchen in den ViewportFrame setzen (wie Kit/Card: Modell, Kamera schräg von vorn).
--- Der Dino füllt das Feld genau aus, egal wie lang oder hoch er ist.
local function buildMascot(viewport: ViewportFrame, traitId: string, order: number)
	if not viewport:IsDescendantOf(game) then
		return
	end
	local DB = builder()
	if DB == nil or type(DB.build) ~= "function" then
		return
	end
	local fallback = SETTINGS.mascotFallback[(order - 1) % #SETTINGS.mascotFallback + 1]
	local species = string.match(traitId, "^Species_(.+)$")
	local look = if species then { species } else SETTINGS.mascots[traitId] or { fallback }
	local function build(dinoId: string, variant: string?): Model?
		local ok, result = pcall(DB.build, dinoId, {
			variant = variant or "None",
			scale = 1,
			detail = "low",
			animated = false,
			anchored = true,
			castShadow = false,
		})
		return if ok and typeof(result) == "Instance" then result :: Model else nil
	end
	local model = build(look[1], look[2]) or build(fallback)
	if model == nil then
		return
	end
	pcall(function()
		CollectionService:RemoveTag(model, DB.Settings.tag)
	end)
	model:PivotTo(CFrame.new())
	model.Parent = viewport
	local camera = viewport.CurrentCamera
	if camera == nil then
		return
	end
	-- Ecken aller sichtbaren Teile im Blick der Kamera (z zeigt zur Kamera), daraus Mitte und kleinster Abstand
	local turn = CFrame.lookAt(Vector3.new(-0.8, 0.3, -1).Unit, Vector3.zero).Rotation
	local points: { Vector3 } = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			for _, x in { -0.5, 0.5 } do
				for _, y in { -0.5, 0.5 } do
					for _, z in { -0.5, 0.5 } do
						table.insert(points, turn:PointToObjectSpace(p.CFrame * (p.Size * Vector3.new(x, y, z))))
					end
				end
			end
		end
	end
	local abs = viewport.AbsoluteSize
	local ty = math.tan(math.rad(camera.FieldOfView / 2)) * 0.9
	local tx = ty * (if abs.Y > 1 then abs.X / abs.Y else 2)
	local cx, cy, distance = 0, 0, 1
	for _ = 1, 6 do
		distance = 1
		for _, p in points do
			distance = math.max(distance, p.Z + math.abs(p.X - cx) / tx, p.Z + math.abs(p.Y - cy) / ty)
		end
		local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in points do
			local depth = distance - p.Z
			local x, y = (p.X - cx) / depth, (p.Y - cy) / depth
			x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
		end
		if x1 >= x0 then
			cx += (x0 + x1) / 2 * distance
			cy += (y0 + y1) / 2 * distance
		end
	end
	camera.CFrame = turn * CFrame.new(cx, cy, distance)
end

function TraitPick.new(ctx)
	local OldKit = ctx.Kit -- Meldungen (toast) und Chancen-Dialog-Ebene des alten Kits
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Theme = UIKit.Theme
	local C = Theme.colors
	local localPlayer = Players.LocalPlayer

	local handle = {}
	local open = false -- Wahl gilt als offen (auch während der Chancen-Dialog sie verdeckt)
	local fxOpen = false -- Kit.fx.open lief (Blur-Zähler): genau ein Kit.fx.close dazu
	local suspended = false
	local busy = false
	local busyToken = 0
	local rerolling = false
	local shownKey = ""
	local layoutKey = ""
	local cards = {} -- { { card, button, scale, frame } }

	local root = UIKit.screen("menus")
	local holder: Frame = UIKit.new("Frame", {
		Name = "TraitPick",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = SETTINGS.zIndex,
	}, root)
	local dim = UIKit.fx.dim(holder, 1) -- fängt Klicks ab (kein Schliessen durch Daneben-Tippen)
	local content: Frame = UIKit.new("Frame", { Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 2 }, holder)

	local function playSound(key: string)
		local sound = ctx.getController("SoundController")
		if sound ~= nil and type(sound.play) == "function" then
			pcall(sound.play, key)
		end
	end

	local function toast(text: string, kind: string?, seconds: number?)
		pcall(OldKit.toast, text, kind, seconds)
	end

	local function textOr(value: any, fallback: string): string
		if type(value) == "string" and value ~= "" then
			return value
		end
		return fallback
	end

	local function fill(template: string, values: { [string]: any }): string
		return (string.gsub(template, "{(%w+)}", function(key: string): string
			local value = values[key]
			return if value == nil then "{" .. key .. "}" else tostring(value)
		end))
	end

	local function offerOf(): ({ any }, any)
		local state = State.get("rebirth")
		if type(state) ~= "table" or type(state.traitOffer) ~= "table" then
			return {}, state
		end
		local list = {}
		for _, card in state.traitOffer do
			if type(card) == "table" and type(card.id) == "string" and type(card.index) == "number" then
				table.insert(list, card)
			end
		end
		return list, state
	end

	--- Kennung des offenen Angebots ("" = keins): die IDs der Karten.
	function handle.offerKey(): string
		local list = offerOf()
		local ids = {}
		for _, card in list do
			table.insert(ids, `{card.index}:{card.id}`)
		end
		return table.concat(ids, ",")
	end

	function handle.isOpen(): boolean
		return open
	end

	---------------------------------------------------------------------------
	-- Karte
	---------------------------------------------------------------------------
	local function buildCard(parent: Frame, card, order: number, w: number, h: number, position: UDim2)
		local style = Theme.traitRarity(card.tier)
		local color: Color3 = style.color
		local s = w / SETTINGS.cardWidth
		local compact = w < 220
		local pad = math.clamp(math.round(w * 0.045), 7, 13)
		local gap = math.clamp(math.round(h * 0.026), 6, 11)
		local border = if compact then 2 else 3
		local radius = math.floor(16 * s) + 2

		local button: TextButton = UIKit.new("TextButton", {
			Name = "Card" .. tostring(order),
			Text = "",
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Size = UDim2.fromOffset(w, h),
			ZIndex = 3,
			textStroke = false,
		}, parent)
		button:SetAttribute("AutoClickSound", false)
		button:SetAttribute("TraitId", card.id)
		local enter = UIKit.new("UIScale", { Name = "Enter", Scale = 0.6 }, button)

		-- Legendär: Aura hinter der Karte (pulsiert)
		if style.effect == "goldPulse" then
			local aura = math.min(Theme.card.auraSize, gap)
			local glow: Frame = UIKit.new("Frame", {
				Name = "Aura",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, aura * 2, 1, aura * 2),
				BackgroundColor3 = color,
				BackgroundTransparency = Theme.card.auraMax,
				ZIndex = 2,
				corner = radius + aura,
			}, button)
			UIKit.fx.pulse(glow, "BackgroundTransparency", Theme.card.auraMin, Theme.card.auraMax, Theme.card.pulseTime)
		end

		-- Kartenfläche: Seltenheitsfarbe (oben heller, unten dunkler), Kontur, heller Innenrand
		local face: Frame = UIKit.new("Frame", {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 3,
			corner = radius,
			stroke = { color = C.outline, thickness = border + 1 },
			gradient = { top = Theme.shade(color, 1.12), bottom = Theme.shade(color, 0.68) },
		}, button)
		UIKit.studs(face, w, h, 0.88, 3)
		UIKit.new("Frame", {
			Name = "Inner",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -7, 1, -7),
			ZIndex = 4,
			corner = radius - 3,
			stroke = { color = C.white, thickness = if compact then 1 else 2, transparency = 0.55 },
		}, face)

		-- Oben: "LV n" (gold) und Seltenheit
		local rowH = math.max(20, math.round(h * 0.094))
		local innerW = w - 2 * pad
		local levelW = math.floor((innerW - gap) * 0.36)
		local lv: Frame = UIKit.new("Frame", {
			Name = "Level",
			Position = UDim2.fromOffset(pad, pad),
			Size = UDim2.fromOffset(levelW, rowH),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 6,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = border },
			gradient = LEVEL_PAIR,
		}, face)
		local level = tonumber(card.level) or ((tonumber(card.stacks) or 0) + 1)
		UIKit.text({
			Name = "Text",
			text = `LV {level}`,
			font = "title",
			size = math.floor(rowH * 0.62),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 7,
		}, lv)
		local tierPill: Frame = UIKit.new("Frame", {
			Name = "Tier",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -pad, 0, pad),
			Size = UDim2.fromOffset(innerW - levelW - gap, rowH),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 6,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = border },
			gradient = { top = Theme.shade(color, 0.95), bottom = Theme.shade(color, 0.62) },
		}, face)
		local tierText: TextLabel = UIKit.text({
			Name = "Text",
			text = textOr(card.tierName, Traits.tierName(card.tier)),
			font = "title",
			size = math.floor(rowH * 0.6),
			Size = UDim2.new(1, -8, 1, 0),
			Position = UDim2.fromOffset(4, 0),
			TextScaled = true,
			ZIndex = 7,
		}, tierPill)
		local tierLimit = Instance.new("UITextSizeConstraint")
		tierLimit.MaxTextSize = math.floor(rowH * 0.6)
		tierLimit.MinTextSize = 9
		tierLimit.Parent = tierText

		-- Das Licht greift die Seltenheitsfarbe auf und lässt Platz für das Trait-Icon.
		local imageY = pad + rowH + gap
		local imageH = math.floor(h * 0.34)
		local image: Frame = UIKit.new("Frame", {
			Name = "Image",
			Position = UDim2.fromOffset(pad, imageY),
			Size = UDim2.fromOffset(innerW, imageH),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ClipsDescendants = true,
			ZIndex = 5,
			corner = math.max(8, radius - 4),
			stroke = { color = C.outline, thickness = border },
			gradient = { top = color:Lerp(C.white, 0.32), bottom = color:Lerp(C.field, 0.46) },
		}, face)
		image:SetAttribute("MascotSlot", true) -- STUDIO-TEST: späteres Maskottchen-Bild hier einsetzen
		local light = UIKit.rays(image, false, 5, color:Lerp(C.white, 0.7), if compact then 2 else 3)
		light.SizeConstraint = Enum.SizeConstraint.RelativeXY
		light.Position = UDim2.fromScale(0.47, 0.5)
		light.Size = UDim2.fromScale(1, 1.15)
		local shadow = Aura.glow(image, C.outline, 0.36, 5)
		shadow.Name = "Shadow"
		shadow.Position = UDim2.fromScale(0.5, 0.913)
		shadow.Size = UDim2.fromScale(0.54, 0.13)
		local viewport: ViewportFrame = UIKit.new("ViewportFrame", {
			Name = "Mascot",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(200, 200, 210),
			LightColor = Color3.fromRGB(255, 255, 255),
			LightDirection = Vector3.new(-1, -1, -0.5),
			ZIndex = 6,
		}, image)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		task.delay(0.05 * order, buildMascot, viewport, card.id, order)
		local propSize = math.floor(imageH * 0.42)
		UIKit.icon(textOr(card.icon, "star"), propSize, image, {
			Name = "Prop",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -math.floor(propSize * 0.55), 1, -math.floor(propSize * 0.5)),
			Rotation = 14,
			ZIndex = 8,
		})

		-- Eingerücktes Namensband
		local bannerY = imageY + imageH + gap
		local bannerH = math.max(24, math.round(h * 0.114))
		local banner: Frame = UIKit.new("Frame", {
			Name = "Banner",
			Position = UDim2.fromOffset(pad, bannerY),
			Size = UDim2.fromOffset(innerW, bannerH),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 8,
			corner = math.max(8, radius - 6),
			stroke = { color = C.outline, thickness = border },
			gradient = { top = Theme.shade(color, 1.02), bottom = Theme.shade(color, 0.7) },
		}, face)
		UIKit.studs(banner, innerW, bannerH, 0.86, 8)
		local nameLabel: TextLabel = UIKit.text({
			Name = "Name",
			text = textOr(card.name, card.id),
			font = "title",
			size = math.floor(bannerH * 0.6),
			Position = UDim2.fromOffset(6, 0),
			Size = UDim2.new(1, -12, 1, 0),
			TextScaled = true,
			ZIndex = 9,
		}, banner)
		local nameLimit = Instance.new("UITextSizeConstraint")
		nameLimit.MaxTextSize = math.floor(bannerH * 0.6)
		nameLimit.MinTextSize = 10
		nameLimit.Parent = nameLabel

		-- Wirkung (dunkles Feld) und "Hast du: …"
		local boxY = bannerY + bannerH + gap
		local starSize = math.clamp(math.round(h * 0.07), 15, 28)
		local starY = h - gap - starSize / 2
		local boxH = h - boxY - starSize - 2 * gap
		local box: Frame = UIKit.new("Frame", {
			Name = "Effect",
			Position = UDim2.fromOffset(pad, boxY),
			Size = UDim2.fromOffset(innerW, boxH),
			BackgroundColor3 = C.field:Lerp(color, 0.2),
			BackgroundTransparency = 0,
			ZIndex = 5,
			corner = math.max(8, radius - 6),
			stroke = { color = C.outline, thickness = 2 },
			pad = { l = 6, r = 6, t = 3, b = 3 },
			list = { dir = "V", gap = 2, ha = "Center", va = "Center" },
		}, face)
		local owned = type(card.ownedText) == "string" and card.ownedText ~= ""
		local effectSize = math.clamp(math.round(21 * s), 13, 21)
		local effect: TextLabel = UIKit.text({
			Name = "Text",
			text = textOr(card.text, ""),
			font = "text",
			size = effectSize,
			Size = if owned then UDim2.new(1, 0, 0.68, -2) else UDim2.fromScale(1, 1),
			TextWrapped = true,
			TextScaled = true,
			LayoutOrder = 1,
			ZIndex = 6,
		}, box)
		UIKit.new("UITextSizeConstraint", { MaxTextSize = effectSize, MinTextSize = 8 }, effect)
		if owned then
			local ownedLabel: TextLabel = UIKit.text({
				Name = "Owned",
				text = card.ownedText,
				font = "text",
				size = math.max(10, effectSize - 4),
				color = C.textDim,
				Size = UDim2.new(1, 0, 0.32, 0),
				TextScaled = true,
				LayoutOrder = 2,
				ZIndex = 6,
			}, box)
			local ownedLimit = Instance.new("UITextSizeConstraint")
			ownedLimit.MaxTextSize = math.max(10, effectSize - 4)
			ownedLimit.MinTextSize = 8
			ownedLimit.Parent = ownedLabel
		end

		-- Die Sternreihe bleibt innerhalb der Karte.
		local filled = SETTINGS.stars[card.tier] or 1
		for i = 1, 3 do
			UIKit.text({
				Name = "Star" .. i,
				text = "★",
				font = "title",
				size = starSize,
				color = if i <= filled then C.level else Theme.shade(color, 0.45),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, (i - 2) * math.round(starSize * 1.55), 0, starY),
				Size = UDim2.fromOffset(starSize, starSize),
				ZIndex = 10,
			}, face)
		end

		-- Episch: Glanz-Sweep in Abständen; Hover/Antippen: Sweep + Federn
		local sweep = UIKit.fx.sweep(face, radius, 11)
		if style.effect == "sweep" or style.effect == "goldPulse" then
			local last = os.clock() + order * 0.4
			UIKit.fx.animate(button, function(now: number)
				if now - last >= Theme.card.sweepEvery then
					last = now
					sweep()
				end
			end)
		end
		UIKit.fx.interactive(button, button, sweep)

		local entry = { card = card, button = button, enter = enter, face = face }
		button.Activated:Connect(function()
			handle._choose(entry)
		end)
		return entry
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local rerollButton: any = nil
	local rerollChip: Frame? = nil
	local rerollPrice: TextLabel? = nil

	local function rerollState(): any
		local state = State.get("rebirth")
		return if type(state) == "table" and type(state.traitReroll) == "table" then state.traitReroll else nil
	end

	local function paintReroll()
		local button = rerollButton
		if button == nil then
			return
		end
		local r = rerollState()
		local enabled = r ~= nil and r.enabled == true
		button.button.Visible = enabled
		if not enabled then
			return
		end
		local stored = tonumber(r.stored) or 0
		button.setText(textOr(r.label, Traits.texts.rerollButton))
		button.setColor(if stored > 0 then "confirm" else "robux")
		if rerollPrice then
			if stored > 0 then
				rerollPrice.Text = `free ×{stored}`
			else
				local price = tonumber(r.price) or 0
				rerollPrice.Text = if price > 0 then `R$ {Theme.integer(price)}` else "R$"
			end
		end
		if not rerolling then
			button.setEnabled(not busy)
		end
	end

	--- Ordnet alles neu (Titel, Karten, Knopf). Karten werden neu gebaut (flipIn = Einflug-Animation).
	local function render(flipIn: boolean)
		local list = offerOf()
		UIKit.clear(content)
		table.clear(cards)
		rerollButton = nil
		rerollChip = nil
		rerollPrice = nil

		local vp = UIKit.getViewport()
		local compact = UIKit.isCompact()
		local margin = Theme.device.margin
		local titleSize = if compact then SETTINGS.titleSizeCompact else SETTINGS.titleSize
		local subSize = if compact then SETTINGS.subtitleSizeCompact else SETTINGS.subtitleSize
		local rerollSize = if compact then SETTINGS.rerollSizeCompact else SETTINGS.rerollSize
		local gap = if compact then SETTINGS.cardGapCompact else SETTINGS.cardGap
		local titleH = titleSize + 2
		local subH = subSize + 2
		local headerH = titleH + subH + (if compact then 14 else 22)
		local afterCards = if compact then 16 else 30
		local reroll = rerollState()
		local footerH = if reroll and reroll.enabled == true then afterCards + rerollSize.Y else 0
		local fixed = headerH + footerH
		local n = math.max(#list, 1)
		local cardH = math.min(SETTINGS.cardHeight, vp.Y - fixed - 2 * margin)
		local cardW = math.min(SETTINGS.cardWidth, math.floor((vp.X - 2 * margin - (n - 1) * gap) / n))
		cardW = math.min(cardW, math.floor(cardH * SETTINGS.cardRatio))
		cardH = math.min(cardH, math.max(210, math.floor(cardW / SETTINGS.cardRatio)))
		local total = fixed + cardH
		local top = math.floor(math.max(margin, (vp.Y - total) / 2))

		-- Titel und Untertitel
		UIKit.text({
			Name = "Title",
			text = Traits.texts.pickTitle .. "!",
			font = "title",
			size = titleSize,
			color = C.level,
			textStroke = math.max(3, math.floor(titleSize * 0.09)),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top),
			Size = UDim2.new(1, -2 * (Theme.sizes.closeButton + margin), 0, titleH),
			ZIndex = 3,
		}, content)
		local rebirths = tonumber(localPlayer:GetAttribute("Rebirths"))
		local subtitle = if rebirths and rebirths > 0
			then `Reward for rebirth {rebirths} · yours forever`
			else Traits.texts.pickSubtitle
		UIKit.text({
			Name = "Subtitle",
			text = subtitle,
			font = "text",
			size = subSize,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top + titleH),
			Size = UDim2.new(1, -2 * (Theme.sizes.closeButton + margin), 0, subH),
			ZIndex = 3,
		}, content)

		-- X = "Später"
		UIKit.closeButton({
			parent = content,
			anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -margin, 0, margin),
			zIndex = 20,
			onClick = function()
				handle._later()
			end,
		})

		-- Karten
		local cardsTop = top + headerH
		local rowW = n * cardW + (n - 1) * gap
		for index, card in list do
			local x = -rowW / 2 + (index - 1) * (cardW + gap) + cardW / 2
			local entry =
				buildCard(content, card, index, cardW, cardH, UDim2.new(0.5, x, 0, cardsTop + cardH / 2))
			table.insert(cards, entry)
			if flipIn then
				task.delay((index - 1) * SETTINGS.cardStagger, function()
					if entry.enter.Parent ~= nil then
						TweenService:Create(entry.enter, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
							Scale = 1,
						}):Play()
					end
				end)
			else
				entry.enter.Scale = 1
			end
		end

		-- "Neu würfeln" (Robux) mit Preis-Schild im Knopf
		local button = UIKit.button({
			parent = content,
			name = "Reroll",
			text = Traits.texts.rerollButton,
			icon = "🎲",
			color = "robux",
			size = rerollSize,
			anchor = Vector2.new(0.5, 0),
			position = UDim2.new(0.5, 0, 0, cardsTop + cardH + afterCards),
			textSize = if compact then 17 else 24,
			zIndex = 6,
			sound = "buy",
			onClick = function()
				handle._reroll(false)
			end,
		})
		local inner = button.body:FindFirstChild("Content")
		local chip: Frame = UIKit.new("Frame", {
			Name = "Price",
			Size = UDim2.fromOffset(0, rerollSize.Y - Theme.candy.lipHeight - (if compact then 12 else 18)),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 3,
			BackgroundColor3 = C.field,
			BackgroundTransparency = 0.1,
			ZIndex = 10,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			pad = { l = 8, r = 8 },
		}, inner)
		rerollPrice = UIKit.text({
			Name = "Text",
			text = "R$",
			font = "number",
			size = if compact then 14 else 19,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 11,
		}, chip)
		rerollChip = chip
		rerollButton = button
		paintReroll()

		shownKey = handle.offerKey()
		layoutKey = `{math.floor(vp.X)}x{math.floor(vp.Y)}`
	end

	---------------------------------------------------------------------------
	-- Öffnen / Schliessen
	---------------------------------------------------------------------------
	function handle.hide()
		if not open then
			return
		end
		open = false
		suspended = false
		busy = false
		busyToken += 1
		if fxOpen then
			fxOpen = false
			UIKit.fx.close(content, dim, function()
				if not open then
					holder.Visible = false
					UIKit.clear(content)
					table.clear(cards)
				else
					-- schon wieder geöffnet (neues Angebot während des Ausblendens): Fx.close hat versteckt
					content.Visible = true
					task.defer(function()
						if open then
							dim.Visible = true
							dim.BackgroundTransparency = Theme.anim.dimTransparency
						end
					end)
				end
			end)
		else
			holder.Visible = false
			UIKit.clear(content)
			table.clear(cards)
		end
	end

	--- Zeigt das offene Angebot (aus State "rebirth"). Ohne Angebot: nichts. Rückgabe: true, wenn sichtbar.
	-- STUDIO-TEST: Handy quer: 3 Karten, Titel und "Neu würfeln" ohne Überlappung; Doppeltipp wählt nur einmal.
	function handle.show(): boolean
		local list = offerOf()
		if #list == 0 then
			handle.hide()
			return false
		end
		if open then
			handle.refresh()
			return true
		end
		local ok, err = pcall(render, true)
		if not ok then
			warn(`[Menü] Trait-Wahl konnte nicht gezeigt werden: {err}`)
			UIKit.clear(content)
			return false
		end
		open = true
		suspended = false
		holder.Visible = true
		if not fxOpen then
			fxOpen = true
			UIKit.fx.open(content, dim)
		end
		playSound("flip")
		return true
	end

	--- Neu zeichnen, falls offen (neues Angebot nach "Neu würfeln") oder schliessen (kein Angebot mehr).
	--- Während einer Anfrage nicht.
	function handle.refresh()
		if not open or busy then
			return
		end
		local list = offerOf()
		if #list == 0 then
			handle.hide()
			return
		end
		if handle.offerKey() ~= shownKey then
			local ok, err = pcall(render, true)
			if not ok then
				warn(`[Menü] Trait-Wahl: {err}`)
			end
			playSound("flip")
		else
			local reroll = rerollState()
			local enabled = reroll ~= nil and reroll.enabled == true
			if rerollButton and rerollButton.button.Visible ~= enabled then
				render(false)
			else
				paintReroll()
			end
		end
	end

	---------------------------------------------------------------------------
	-- Wählen, Später, Neu würfeln (Server prüft und entscheidet)
	---------------------------------------------------------------------------
	local function setBusy(on: boolean)
		busy = on
		busyToken += 1
		local mine = busyToken
		for _, entry in cards do
			entry.button:SetAttribute("Disabled", on)
		end
		paintReroll()
		if on then
			task.delay(SETTINGS.busyTimeoutSeconds, function()
				if mine == busyToken and busy then
					setBusy(false)
					handle.refresh()
				end
			end)
		end
	end

	--- Freude-Animation: gewählte Karte wächst, die anderen fliegen weg, Glitzer.
	local function celebrate(chosen)
		local quick = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, entry in cards do
			if entry ~= chosen then
				local position = entry.button.Position
				TweenService:Create(entry.button, quick, {
					Position = position + UDim2.fromOffset(0, 260),
					Rotation = if entry.card.index < chosen.card.index then -20 else 20,
				}):Play()
				TweenService:Create(entry.enter, quick, { Scale = 0.3 }):Play()
			end
		end
		local grow = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(chosen.enter, grow, { Scale = 1.12 }):Play()
		TweenService:Create(chosen.button, grow, {
			Position = UDim2.new(0.5, 0, chosen.button.Position.Y.Scale, chosen.button.Position.Y.Offset),
		}):Play()
		if rerollButton then
			rerollButton.button.Visible = false
		end
		-- Glitzer um die Karte
		local size = chosen.button.AbsoluteSize / math.max(UIKit.getScale(), 0.01)
		for i = 1, 10 do
			local angle = (i / 10) * math.pi * 2
			local spark: TextLabel = UIKit.text({
				Name = "Glitter",
				text = "★",
				font = "title",
				size = 26 + (i % 3) * 6,
				color = if i % 3 == 0 then C.white else C.level,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(40, 40),
				ZIndex = 30,
			}, chosen.button)
			local target = UDim2.new(
				0.5,
				math.cos(angle) * size.X * 0.62,
				0.5,
				math.sin(angle) * size.Y * 0.58
			)
			TweenService:Create(spark, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = target,
				Rotation = 90,
			}):Play()
			task.delay(0.45, function()
				if spark.Parent then
					TweenService:Create(spark, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
					local stroke = spark:FindFirstChildOfClass("UIStroke")
					if stroke then
						TweenService:Create(stroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
					end
				end
			end)
		end
	end

	--- Wählt die Karte `entry` (Server prüft). Erfolg: Freude, Meldung, zu; kommt ein weiteres Angebot (Nachholen),
	--- erscheint es nach dem nächsten State "rebirth" (MenuController).
	function handle._choose(entry)
		if busy or rerolling or not open then
			return
		end
		UIKit.sound("click")
		setBusy(true)
		local card = entry.card
		local key = handle.offerKey()
		task.spawn(function()
			local ok, result = Remotes.invoke("Rebirth", "ChooseTrait", card.index, card.id)
			if ok and type(result) == "table" and result.ok == true then
				playSound("reward")
				pcall(celebrate, entry)
				toast(textOr(result.toast, Traits.texts.pickedToast), "success", 6)
				task.wait(SETTINGS.celebrateSeconds)
				busy = false
				handle.hide()
				if type(handle.onPicked) == "function" then
					pcall(handle.onPicked, result, key)
				end
				task.spawn(State.refreshRebirth)
				return
			end
			setBusy(false)
			local text = if ok and type(result) == "table"
				then textOr(result.message, Traits.messages.failed)
				else "No answer from the server. Please try again."
			toast(text, "warning", 5)
			playSound("error")
			-- Neuer Stand (z. B. ersetztes Angebot) kommt mit State "rebirth" -> refresh()
			task.spawn(State.refreshRebirth)
		end)
	end

	--- X-Knopf: schliesst nur, das Angebot bleibt offen (Rebirth-Fenster "Trait wählen").
	function handle._later()
		if busy then
			return
		end
		handle.hide()
		toast(Traits.texts.pendingHint, "info", 5)
		if type(handle.onLater) == "function" then
			pcall(handle.onLater)
		end
	end

	--- true, solange im alten Kit (ScreenGui "DinoMenus") ein Fenster oder Dialog sichtbar ist.
	local function oldDialogOpen(): boolean
		local ok, result = pcall(function(): boolean
			for _, layerName in { "overlay", "windows" } do
				for _, child in OldKit.getLayer(layerName):GetChildren() do
					if child:IsA("GuiObject") and child.Visible then
						return true
					end
				end
			end
			return false
		end)
		return ok and result == true
	end

	--- Der Chancen-Dialog liegt im alten Kit (DisplayOrder 10) unter dem Menü-Band (16): so lange ausblenden.
	-- STUDIO-TEST: Chancen-Dialog erscheint sichtbar, nach "Zurück"/"Weiter zum Kauf" kommt die Wahl zurück.
	local function suspendForDialog()
		suspended = true
		holder.Visible = false
		task.spawn(function()
			local started = os.clock()
			local seen = false
			while os.clock() - started < 1.5 do
				if oldDialogOpen() then
					seen = true
					break
				end
				task.wait(0.05)
			end
			while seen and open and suspended and oldDialogOpen() do
				task.wait(0.2)
			end
			if open and suspended then
				suspended = false
				holder.Visible = true
				handle.refresh()
			end
		end)
	end

	--- "Neu würfeln": mit gespeichertem Guthaben sofort, sonst Robux-Kauf (zuerst die Chancen).
	function handle._reroll(retried: boolean)
		if busy or rerolling or not open then
			return
		end
		rerolling = true
		if rerollButton then
			rerollButton.setEnabled(false)
		end
		task.spawn(function()
			local ok, result = Remotes.invoke("Rebirth", "RerollTraits")
			rerolling = false
			paintReroll()
			if not ok or type(result) ~= "table" then
				toast(Traits.messages.failed, "warning", 5)
				playSound("error")
				return
			end
			local code = result.code
			if code == "rerolled" then
				toast(textOr(result.message, Traits.messages.rerolled), "success", 3)
				task.spawn(State.refreshRebirth)
			elseif code == "oddsRequired" and not retried then
				local purchase = ctx.purchase
				if type(result.odds) == "table" and type(purchase) == "table" and type(purchase.showDialog) == "function" then
					suspendForDialog()
					local shown = pcall(purchase.showDialog, result.odds, function()
						handle._reroll(true)
					end)
					if not shown then
						suspended = false
						holder.Visible = open
					end
				else
					toast("The odds could not be loaded. Please try again.", "warning", 5)
				end
			elseif code == "prompted" or (result.ok == true and code == nil) then
				-- Roblox-Kauffenster offen; nach dem Kauf kommt das neue Angebot mit State "rebirth" (refresh)
				toast("The Roblox purchase window was opened.", "info", 4)
			elseif code == "simulated" then
				toast("Purchase simulated (Studio test only).", "info", 4)
				task.spawn(State.refreshRebirth)
			elseif result.ok ~= true then
				toast(textOr(result.message, Traits.messages.failed), "warning", 5)
				playSound("error")
			end
		end)
	end

	-- Neuer Platz (Handy gedreht): neu anordnen, ohne Einflug
	UIKit.onViewport(function(vp: Vector2)
		if open and not busy and layoutKey ~= `{math.floor(vp.X)}x{math.floor(vp.Y)}` then
			pcall(render, false)
		end
	end)

	return handle
end

return TraitPick
