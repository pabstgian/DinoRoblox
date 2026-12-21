--!nonstrict
--[[
	UIStyle/Screens/Inventar/DinoCards.luau – Dino-Karten für Inventar, Team und Handel (Phase 2 UI, Agent INVENTAR,
	09.12.2026).

	Hülle um Kit.card. Die Karte wird immer in Grundgrösse gebaut (Theme.sizes.cardWidth × cardHeight) und mit einem
	UIScale ("Fit") auf die Zellbreite gebracht: Level, Abzeichen, Haken und Schrift bleiben im Verhältnis, egal wie
	breit das Raster ist (grosse Karten auf dem PC wie in Referenz 04_Inventar, kleine auf dem Handy).

	Zusätze auf der Karte (Kinder des Karten-Knopfs, über der Kartenfläche):
	  Flags     kleine Marken links unter dem Level (⚔ Team, ⭐ Favorit, 🔒 Schutz, 🦴 Fossil)
	  Selected  grüner Schleier, dazu der grüne Haken der Karte (Handel: im Angebot, Team: im Team, Pets: ausgerüstet)
	  Dimmed    dunkler Schleier mit Grund-Icon (z. B. im Handel nicht erlaubt)
	  Hybrid    14.12.2026: Band „🧬 HYBRID“ und DNA-Rahmen (Kit.card, item.hybrid = DinoCards.isHybrid)
	Der grüne Haken ohne Schleier = als Pet ausgerüstet (Inventar).

	Bild: vorbereiteter Platz (ImageLabel "DinoImage", Attribut DinoImageSlot = true). Steht in
	Config/UiIcons.assetIds["dino_<DinoId>"] eine hochgeladene Bild-ID, zeigt die Karte das Bild (kein 3D). Sonst baut
	Kit.card das Klotz-Modell (ViewportFrame, Warteschlange mit Zeitbudget). Auf schwachen Handys (gemessen, siehe
	DinoCards.measure) und mit der Einstellung "3D-Vorschau aus" bleibt es beim Platzhalter: keine Viewports pro Karte.
	Die Raster bauen ohnehin nur so viele Karten, wie sichtbar sind (DinoGrid, Ring-Puffer).

	    local cell = DinoCards.cell({ parent = scroll, onClick = function(dino) end,
	        state = function(dino) return { selected = true, dimmed = false, dimIcon = "lock" } end,
	        showEquipped = true, flags = true, single = false })
	    cell.set(dino)        -- Inventar-Eintrag (State.getDinos) oder Handels-DinoView; nil = leer
	    cell.setWidth(w)      -- Zellbreite in virtuellen Pixeln (Höhe = Breite × DinoCards.ASPECT)
	    cell.refresh()        -- nur Zustand (gewählt, abgedunkelt, Marken) neu
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Leveling = require(ConfigFolder:WaitForChild("Leveling") :: ModuleScript)
local Dinos = require(ConfigFolder:WaitForChild("Dinos") :: ModuleScript)
local UiIcons = require(ConfigFolder:WaitForChild("UiIcons") :: ModuleScript)
local Hybrids = require(ConfigFolder:WaitForChild("Hybrids") :: ModuleScript)

local DinoCards = {}

--- Offene Werte (leicht änderbar).
DinoCards.SETTINGS = {
	--- Leistungs-Messung auf Touch-Geräten: Wartezeit nach dem Öffnen (Aufbau zählt nicht), dann so lange messen.
	perfDelay = 1.5,
	perfSeconds = 2.5,
	--- Unter so vielen Bildern pro Sekunde gilt das Handy als schwach: Raster-Karten ohne 3D (Platzhalter/Bild).
	--- STUDIO-TEST: auf einem schwachen und einem guten Handy prüfen (falsche Treffer beim Öffnen?).
	--- 19.12.2026 (Wunsch des Nutzers: keine Platzhalter-Dinos mehr): 0 = nie abschalten, immer echte Dinos. Die Karten
	--- bauen ihre Modelle ohnehin nacheinander mit Zeitbudget (Kit.card).
	lowFps = 0,
	--- Werte-Ablage (Leveling.getStats je Art/Level/Variante/Fossil): ab so vielen Einträgen geleert.
	statCacheMax = 3000,
	--- Schleier "gewählt" (grün) und "nicht möglich" (dunkel), Transparenz.
	selectedTransparency = 0.5,
	selectedStroke = 4,
	dimTransparency = 0.35,
	--- Marken links (Grösse, Abstand vom Rand).
	flagSize = 13,
	flagTop = 29,
}

DinoCards.BASE = Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
--- 13.12.2026 (Wunsch des Nutzers, Team-Fenster Variante B): flache Karte, Bild links, Name/Seltenheit/Werte rechts.
--- DinoCards.cell({ wide = true, ... }); Höhe = Breite × DinoCards.WIDE_ASPECT.
DinoCards.WIDE_BASE = Vector2.new(240, 110)
DinoCards.WIDE_ASPECT = DinoCards.WIDE_BASE.Y / DinoCards.WIDE_BASE.X
DinoCards.ASPECT = Theme.sizes.cardHeight / Theme.sizes.cardWidth

--- Zeitalter (Config/Portals) in Anzeige-Reihenfolge.
DinoCards.ERAS = { "Trias", "Jura", "Kreide", "Eiszeit" }
local ERA_ORDER = { Trias = 1, Jura = 2, Kreide = 3, Eiszeit = 4 }

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------

local function dinoDef(dinoId: string?): any
	if type(dinoId) ~= "string" then
		return nil
	end
	local ok, def = pcall(Dinos.get, dinoId)
	return if ok then def else nil
end

--- Anzeigename eines Dinos (Inventar-Eintrag oder DinoView).
function DinoCards.name(dino: any): string
	if type(dino.name) == "string" and dino.name ~= "" then
		return dino.name
	end
	local def = dinoDef(dino.dinoId)
	return (def and def.displayName) or dino.dinoId or "?"
end

--- Zeitalter eines Dinos ("Trias" ... "Eiszeit") oder nil (Hybride, unbekannt).
function DinoCards.era(dino: any): string?
	local def = dinoDef(dino.dinoId)
	return if def and type(def.portal) == "string" then def.portal else nil
end

--- 14.12.2026: true für Hybride (Inventar-Eintrag mit isHybrid oder Hybrid-Id, auch Handels-DinoView).
function DinoCards.isHybrid(dino: any): boolean
	if dino.isHybrid == true then
		return true
	end
	return type(dino.dinoId) == "string"
		and (Hybrids.isValidId(dino.dinoId) == true or (require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any).kindOf(dino.dinoId) == "Hybrid")
end

--- Sortier-Rang des Zeitalters (unbekannt zuletzt).
function DinoCards.eraOrder(dino: any): number
	return ERA_ORDER[DinoCards.era(dino) or ""] or 9
end

local statCache: { [string]: any } = {}
local statCount = 0

--- Schaden und Leben (Leveling.getStats, dieselbe Rechnung wie der Server). Rückgabe { attack, hp } oder nil.
function DinoCards.stats(dino: any): any
	if type(dino.dinoId) ~= "string" then
		return nil
	end
	local key = `{dino.dinoId}|{dino.level or 1}|{dino.variant or "None"}|{dino.fossilized == true}|{dino.egg}`
	local hit = statCache[key]
	if hit == nil then
		local ok, s = pcall(Leveling.getStats, {
			dinoId = dino.dinoId,
			level = dino.level or 1,
			variant = dino.variant or "None",
			fossilized = dino.fossilized == true,
			egg = dino.egg, -- 13.12.2026: Herkunfts-Ei
			playerOwned = true, -- 15.12.2026: +5 % auch auf den Inventar-Karten
		})
		hit = if ok and type(s) == "table" then { attack = tonumber(s.attack) or 0, hp = tonumber(s.hp) or 0 } else false
		if statCount >= DinoCards.SETTINGS.statCacheMax then
			table.clear(statCache)
			statCount = 0
		end
		statCache[key] = hit
		statCount += 1
	end
	return if hit == false then nil else hit
end

--- Vorbereiteter Bild-Platz: hochgeladenes Dino-Bild aus Config/UiIcons.assetIds["dino_<DinoId>"] (leer = keins).
function DinoCards.imageFor(dinoId: string?): string?
	if type(dinoId) ~= "string" then
		return nil
	end
	local ids = UiIcons.assetIds
	local id = if type(ids) == "table" then ids["dino_" .. dinoId] else nil
	if type(id) == "string" and id ~= "" then
		return id
	end
	return nil
end

--- 18.12.2026: true bei Limited-Dinos aus dem Shop-Paket (Config/Limited.luau).
local limitedModule: any = nil
function DinoCards.isLimited(dino: any): boolean
	if limitedModule == nil then
		local m = ConfigFolder:FindFirstChild("Limited")
		local ok, result = false, nil
		if m then
			ok, result = pcall(require, m)
		end
		limitedModule = if ok and type(result) == "table" and type(result.isShopDino) == "function" then result else false
	end
	return limitedModule ~= false and type(dino) == "table" and limitedModule.isShopDino(dino.dinoId) == true
end

--- Kit-Karten-Item aus einem Dino. use3D = false: kein 3D-Modell (Platzhalter). showEquipped: Haken = Pet.
function DinoCards.toItem(dino: any, use3D: boolean, showEquipped: boolean): { [string]: any }
	local s = DinoCards.stats(dino)
	return {
		uid = dino.uid,
		dinoId = if use3D then dino.dinoId else nil,
		name = DinoCards.name(dino),
		rarity = dino.rarity,
		variant = dino.variant or "None",
		level = dino.level or 1,
		damage = if s then s.attack else nil,
		health = if s then s.hp else nil,
		equipped = showEquipped and (dino.companion == true or dino.isCompanion == true),
		hybrid = DinoCards.isHybrid(dino), -- 14.12.2026: Band und DNA-Rahmen (Kit.card)
		limited = DinoCards.isLimited(dino), -- 18.12.2026: Schild "LIMITED" (Kit.card)
	}
end

---------------------------------------------------------------------------
-- 3D an/aus (Einstellung, schwache Handys)
---------------------------------------------------------------------------
local preview3D: (() -> boolean)? = nil
local lowPerformance = false
local measuring = false
local lowListeners: { () -> () } = {}

--- opts.preview3D = function() -> boolean (Einstellung "3D-Vorschau in Karten", State.getSetting("preview3D")).
function DinoCards.configure(opts: { [string]: any })
	if type(opts.preview3D) == "function" then
		preview3D = opts.preview3D
	end
end

--- 3D-Modelle in Karten? single = true: eine einzelne grosse Karte (Detail), auch auf schwachen Handys.
function DinoCards.use3D(single: boolean?): boolean
	if Kit.Settings.use3D == false then
		return false
	end
	if preview3D and preview3D() == false then
		return false
	end
	return single == true or not lowPerformance
end

--- true, wenn das Handy als schwach gemessen wurde (Raster ohne 3D).
function DinoCards.isLowPerformance(): boolean
	return lowPerformance
end

--- Wird gerufen, sobald das Gerät als schwach gilt (Raster neu befüllen).
function DinoCards.onLowPerformance(fn: () -> ())
	table.insert(lowListeners, fn)
end

--- Misst auf Touch-Geräten kurz die Bildrate (nach dem Öffnen eines Rasters). Einmal schwach = für die Sitzung.
function DinoCards.measure()
	if DinoCards.SETTINGS.lowFps <= 0 or lowPerformance or measuring or not Kit.isTouch() then
		return
	end
	measuring = true
	task.delay(DinoCards.SETTINGS.perfDelay, function()
		local frames = 0
		local started = os.clock()
		local connection: RBXScriptConnection? = nil
		connection = RunService.RenderStepped:Connect(function()
			frames += 1
			local elapsed = os.clock() - started
			if elapsed >= DinoCards.SETTINGS.perfSeconds then
				if connection then
					connection:Disconnect()
				end
				measuring = false
				if frames / elapsed < DinoCards.SETTINGS.lowFps then
					lowPerformance = true
					for _, fn in lowListeners do
						task.spawn(fn)
					end
				end
			end
		end)
	end)
end

---------------------------------------------------------------------------
-- Zelle
---------------------------------------------------------------------------

local function glyph(name: string): string
	local emoji = UiIcons.emoji
	return (if type(emoji) == "table" then emoji[name] else nil) or name
end

--- Eine Raster-Zelle mit Karte. opts: parent, onClick(dino), state(dino) -> { selected, dimmed, dimIcon },
--- showEquipped (true), flags (true), single (Detail: 3D auch auf schwachen Handys), zIndex, width,
--- frameOf() -> Rahmen-Id (Handel: Rahmen des Partners; ohne frameOf gilt der eigene Rahmen, UIStyle/Kit/CardFrame).
function DinoCards.cell(opts: { [string]: any })
	local S = DinoCards.SETTINGS
	local wide = opts.wide == true
	local base = if wide then DinoCards.WIDE_BASE else DinoCards.BASE
	local container: Frame = Kit.new("Frame", {
		Name = "Cell",
		Size = UDim2.fromOffset(base.X, base.Y),
		ZIndex = opts.zIndex or 1,
		LayoutOrder = opts.layoutOrder or 0,
	}, opts.parent)
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = container

	local current: any = nil
	local cardKey: string? = nil
	local card = Kit.card({
		parent = container,
		size = if wide then base else nil,
		onClick = function()
			if current ~= nil and opts.onClick then
				opts.onClick(current)
			end
		end,
	})
	local button = card.button
	local face = button:FindFirstChild("Face")
	local imageArea = face and face:FindFirstChild("ImageArea")
	local placeholder = imageArea and imageArea:FindFirstChild("Placeholder")

	-- 13.12.2026: flache Karte – Bild links, Text und Werte in der rechten Hälfte
	local function placeWide(name: string, anchor: Vector2, pos: UDim2, size: UDim2)
		local child = face and face:FindFirstChild(name)
		if child and child:IsA("GuiObject") then
			child.AnchorPoint = anchor
			child.Position = pos
			child.Size = size
		end
	end
	local function layoutWide()
		if not wide then
			return
		end
		placeWide("ImageArea", Vector2.new(0, 0.5), UDim2.fromScale(0.03, 0.55), UDim2.fromScale(0.42, 0.82))
		placeWide("Rays", Vector2.new(0.5, 0.5), UDim2.fromScale(0.24, 0.55), UDim2.fromScale(0.46, 1))
		-- Name etwas tiefer und schmaler: oben rechts sitzt der rote X-Knopf des Team-Platzes
		placeWide("DinoName", Vector2.new(0.5, 0), UDim2.fromScale(0.68, 0.24), UDim2.fromScale(0.46, 0.22))
		placeWide("Rarity", Vector2.new(0.5, 0), UDim2.fromScale(0.68, 0.47), UDim2.fromScale(0.46, 0.16))
		placeWide("Stats", Vector2.new(0.5, 0), UDim2.fromScale(0.68, 0.67), UDim2.fromScale(0.46, 0.19))
	end
	layoutWide()

	-- Der Haken bleibt in der Karte. Zahlen, Marken und Name erhalten getrennte Flächen.
	if face and not opts.wide then
		local check = button:FindFirstChild("Check")
		if check and check:IsA("Frame") then
			check.Size = UDim2.fromOffset(18, 18)
			check.Position = UDim2.new(1, -16, 0, 41)
			local mark = check:FindFirstChild("Mark")
			if mark and mark:IsA("TextLabel") then mark.TextSize = 12 end
		end
		local area = face:FindFirstChild("ImageArea")
		if area and area:IsA("Frame") then
			-- 18.12.2026 (Wunsch des Nutzers: "mache die dinos im inventar auf der karte grösser"): Bildfeld höher
			-- und breiter (vorher .18 / .82 x .385); füllt jetzt den Platz vom oberen Rand bis über die Werte.
			area.Position = UDim2.fromScale(.5, .06)
			area.Size = UDim2.fromScale(.9, .52)
		end
		local stats = face:FindFirstChild("Stats")
		if stats then
			for _, group in stats:GetChildren() do
				if group:IsA("Frame") then
					group.AutomaticSize = Enum.AutomaticSize.None
					group.Size = UDim2.new(.5, -5, 1, 0)
					local value = group:FindFirstChild("Value")
					if value and value:IsA("TextLabel") then
						value.AutomaticSize = Enum.AutomaticSize.None
						value.Size = UDim2.new(1, -16, 1, 0)
						value.TextScaled = true
						Kit.new("UITextSizeConstraint", { MaxTextSize = Theme.textSize.tiny }, value)
					end
				end
			end
		end
	end

	-- vorbereiteter Bild-Platz (hochgeladenes Dino-Bild statt 3D)
	local slotImage: ImageLabel? = nil
	if imageArea then
		local img: ImageLabel = Kit.new("ImageLabel", {
			Name = "DinoImage",
			Size = UDim2.fromScale(1, 1),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 6,
			Visible = false,
		}, imageArea)
		img:SetAttribute("DinoImageSlot", true)
		slotImage = img
	end

	-- Marken links (Team, Favorit, Schutz, Fossil)
	local flags: Frame = Kit.new("Frame", {
		Name = "Flags",
		Position = UDim2.fromOffset(5, S.flagTop),
		Size = UDim2.fromOffset(S.flagSize + 2, (S.flagSize + 2) * 4),
		ZIndex = 11,
		list = { dir = "V", gap = 2 },
	}, button)
	local flagIcons: { [string]: GuiObject } = {}
	for i, name in { "team", "star", "lock", "currency" } do
		flagIcons[name] = Kit.icon(name, S.flagSize, flags, { LayoutOrder = i, ZIndex = 11, Visible = false })
	end

	-- gewählt (grün) und nicht möglich (dunkel)
	local selectedFrame: Frame = Kit.new("Frame", {
		Name = "Selected",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.check,
		BackgroundTransparency = S.selectedTransparency,
		ZIndex = 10,
		corner = Theme.corner.card,
		stroke = { color = Theme.colors.check, thickness = S.selectedStroke },
		Visible = false,
	}, button)
	local dimFrame: Frame = Kit.new("Frame", {
		Name = "Dimmed",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = S.dimTransparency,
		ZIndex = 14,
		corner = Theme.corner.card,
		Visible = false,
	}, button)
	local dimIcon: TextLabel = Kit.text({
		Name = "Reason",
		text = glyph("lock"),
		size = 30,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromOffset(40, 40),
		ZIndex = 15,
		textStroke = false,
	}, dimFrame)

	-- 15.12.2026 Tresor: Schloss und "Ab <Zeitalter>" auf gesperrten Robux-Dinos
	local vaultLabel: TextLabel = Kit.text({
		Name = "Vault",
		text = "",
		size = 15,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.new(1, -6, 0, 20),
		ZIndex = 15,
	}, dimFrame)

	local function applyState()
		local dino = current
		if dino == nil then
			return
		end
		local st = (if opts.state then opts.state(dino) else nil) or {}
		selectedFrame.Visible = st.selected == true
		dimFrame.Visible = st.dimmed == true or dino.vault ~= nil
		vaultLabel.Text = if dino.vault then `From {dino.vault}` else ""
		dimIcon.Text = glyph(st.dimIcon or "lock")
		local showFlags = opts.flags ~= false
		flagIcons.team.Visible = showFlags and dino.inTeam == true
		flagIcons.star.Visible = showFlags and dino.favorite == true
		flagIcons.lock.Visible = showFlags and dino.locked == true
		flagIcons.currency.Visible = showFlags and dino.fossilized == true
		local equipped = opts.showEquipped ~= false and (dino.companion == true or dino.isCompanion == true)
		card.setEquipped(st.selected == true or equipped)
	end

	local function set(dino: any)
		current = dino
		if dino == nil then
			cardKey = nil
			card.set(nil)
			return
		end
		local image = DinoCards.imageFor(dino.dinoId)
		local use3D = image == nil and DinoCards.use3D(opts.single == true)
		local item = DinoCards.toItem(dino, use3D, opts.showEquipped ~= false)
		if opts.frameOf then
			item.frame = opts.frameOf() or false
		end
		local key = table.concat({
			tostring(item.frame),
			tostring(dino.uid),
			tostring(item.dinoId),
			item.name,
			tostring(item.rarity),
			item.variant,
			tostring(item.level),
			tostring(item.damage),
			tostring(item.health),
			tostring(item.equipped),
			tostring(image),
			tostring(item.hybrid),
		}, "|")
		if key ~= cardKey then
			cardKey = key
			card.set(item)
			layoutWide() -- Strahlen (Rays) entstehen erst beim Setzen
			local img = slotImage
			if img then
				img.Visible = image ~= nil
				img.Image = image or ""
				local v = Theme.variant(item.variant)
				img.ImageColor3 = if v then v.tint else Theme.colors.white
				if image ~= nil and placeholder and placeholder:IsA("GuiObject") then
					placeholder.Visible = false
				end
			end
		end
		applyState()
	end

	local function setWidth(w: number)
		fit.Scale = math.max(0.2, w / base.X)
	end
	if opts.width then
		setWidth(opts.width)
	end

	return {
		button = container,
		card = card,
		set = set,
		get = function()
			return current
		end,
		refresh = applyState,
		setWidth = setWidth,
		destroy = function()
			card.destroy()
			container:Destroy()
		end,
	}
end

return DinoCards
