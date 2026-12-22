--!strict
--[[
	DevConsoleController/SoundBoard – Reiter "Sounds" der Test-Konsole (16.12.2026, Wunsch des Nutzers).
	Alle Sound-Plätze aus Config/Sounds.list nacheinander anhören und dann sagen, welche getauscht werden
	("Nr. 12 ändern"). Nur sichtbar, wo die Test-Konsole sichtbar ist (Studio und Team-Test, siehe DevConsoleController).

	Abspielen nur lokal über einen eigenen Sound unter SoundService (ohne SoundGroup): Lautstärke und maxSeconds wie in
	der Config, unabhängig von den Lautstärke-Einstellungen. Solange hier etwas gehört wird, pausiert die Spiel-Musik
	(SoundService.GameSounds.Music, GameMusicGroup stumm); beim Verlassen des Reiters oder Schliessen läuft sie weiter.

	Reihenfolge und Beschreibungen stehen unten in ORDER (aus den Kommentaren in Config/Sounds.luau abgeschrieben;
	Kommentare kann man zur Laufzeit nicht lesen). Neue Plätze ohne Eintrag in ORDER erscheinen unter "Weitere".
	Zum Schluss die Standard-Sounds der Spielfigur (RbxCharacterSounds), die nicht in der Config stehen.
	Ändert nichts an den Sounds selbst.

	VERTRAG
	    SoundBoard.mount(page)   Seite (Frame) übergeben, gebaut wird erst beim ersten activate()
	    SoundBoard.activate()    Reiter wird gezeigt
	    SoundBoard.deactivate()  Reiter verlassen oder Konsole zu: Vorhören stoppen, Spiel-Musik weiter
	    SoundBoard.count()       Anzahl Einträge (nach dem ersten activate)
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundBoard = {}

local COLOR_PANEL = Color3.fromRGB(36, 40, 52)
local COLOR_ROW = Color3.fromRGB(30, 33, 44)
local COLOR_CURRENT = Color3.fromRGB(74, 62, 22)
local COLOR_GOLD = Color3.fromRGB(255, 197, 49)
local COLOR_BUTTON = Color3.fromRGB(58, 79, 224)
local COLOR_MINUS = Color3.fromRGB(150, 60, 60)
local COLOR_ON = Color3.fromRGB(62, 158, 37)
local COLOR_AUTO = Color3.fromRGB(255, 148, 14)
local COLOR_TEXT = Color3.fromRGB(240, 240, 245)
local COLOR_DIM = Color3.fromRGB(170, 175, 190)
local COLOR_WARN = Color3.fromRGB(255, 130, 115)
local COLOR_OK = Color3.fromRGB(155, 225, 90)
local FONT = Enum.Font.GothamBold
local FONT_BODY = Enum.Font.GothamMedium

--- Auto-Modus: Musik (Schleife) nach so vielen Sekunden ausblenden.
local AUTO_MUSIC_SECONDS = 15
--- Auto-Modus: Pause zwischen zwei Sounds.
local AUTO_PAUSE_SECONDS = 0.5
--- Auto-Modus: so lange bleibt ein stummer Platz stehen.
local AUTO_SILENT_SECONDS = 0.8
--- Lädt ein Sound so lange nicht, gilt er als kaputt (gesperrt, privat, gelöscht).
local LOAD_TIMEOUT_SECONDS = 6
--- Standard-Sounds der Spielfigur in Schleife (Schritte, Fallen, Schwimmen): nach so vielen Sekunden stoppen.
local BUILTIN_LOOP_SECONDS = 5
--- Breite der Spalte "Dauer / ID" in der Liste.
local INFO_W = 118
--- Unter dieser Seitenhöhe scrollt der Kopf mit (kleiner Bildschirm).
local COMPACT_BELOW = 340

---------------------------------------------------------------------------
-- Reihenfolge und Beschreibungen (aus den Kommentaren in Config/Sounds.luau)
---------------------------------------------------------------------------

type Section = {
	title: string,
	--- Zieh-UI: Plätze ohne volume spielen im Spiel mit drawUIVolume.
	drawUI: boolean?,
	--- Nicht in Config.Sounds: { key, Beschreibung, SoundId, Schleife }.
	builtin: boolean?,
	items: { { any } },
}

local ORDER: { Section } = {
	{
		title = "Music",
		items = {
			{ "lobbyMusic", "Lobby-Musik: Lobby, Menüs, Portale" },
			{ "battleMusic", "Kampf-Musik, solange der Kampf läuft" },
		},
	},
	{
		title = "Menü",
		items = {
			{ "click", "Klick auf jeden Knopf" },
			{ "menuOpen", "Reserve: leise Blase, wenn ein Fenster aufgeht" },
			{ "purchase", "Kauf erfolgreich" },
			{ "error", "Fehler, Kauf fehlgeschlagen, Hinweis «geht nicht»" },
			{ "levelUp", "Dino steigt ein Level auf" },
			{ "fossilize", "Dino wird fossilisiert" },
			{ "sell", "Dino verkauft" },
		},
	},
	{
		title = "Spielzeit-Belohnungen",
		items = {
			{ "playtimeReady", "Spielzeit-Belohnung ist bereit" },
			{ "playtimeClaim", "Spielzeit-Belohnung abgeholt" },
		},
	},
	{
		title = "Rebirth und Welten",
		items = {
			{ "rebirthOpen", "Rebirth-Fenster öffnet sich" },
			{ "rebirthCharge", "Rebirth-Knopf wird gehalten (Aufladen); noch nirgends benutzt" },
			{ "rebirthDone", "Rebirth ausgeführt (Vollbild-Effekt)" },
			{ "worldUnlock", "Neue Welt freigeschaltet" },
			{ "portalLocked", "Gesperrtes Portal benutzt" },
		},
	},
	{
		title = "Shop, Server und Events",
		items = {
			{ "shopOpen", "Shop-Fenster öffnet sich" },
			{ "serverLuckAnnounce", "Banner «X hat Server-Glück gekauft!» (alle im Server)" },
			{ "bossCountdown", "Boss-Countdown «3, 2, 1, Fight!»" },
			{ "meteorCountdown", "Meteor-Countdown (5 Pieptöne)" },
			{ "meteorFall", "Meteor im Anflug (Pfeifen, alle im Server)" },
			{ "meteorImpact", "Meteor-Einschlag (Explosion, Kamera wackelt)" },
			{ "dinoPetrify", "Dinos werden zu Stein / fallen um" },
			{ "dinoRevive", "Dinos stehen wieder auf" },
			{ "boostStart", "Eigener Boost beginnt (Trank, Max-Glück, Server-Glück)" },
			{ "boostEnd", "Eigener Boost ist abgelaufen" },
		},
	},
	{
		title = "Battle",
		items = {
			{ "hit", "Normaler Treffer" },
			{ "hitSpecial", "Spezial-/Super-Einschlag" },
			{ "ko", "Dino K.O." },
			{ "block", "Block gelungen" },
			{ "blockFail", "Block zu früh / zu spät" },
			{ "blockWarning", "Vorwarnung: gleich kommt eine Spezial" },
			{ "comboPerfect", "Kombo-Kreis «Perfekt»" },
			{ "comboGood", "Kombo-Kreis «Gut»" },
			{ "presentPickup", "Geschenk eingesammelt" },
			{ "comboMiss", "Kombo-Kreis «Verpasst»" },
			{ "superReady", "Eigene Super-Leiste ist voll" },
			{ "super", "Super wird ausgelöst" },
			{ "victory", "Sieg" },
			{ "defeat", "Niederlage (im Spiel auf 3 s gekürzt)" },
			{ "reward", "Ergebnisbildschirm mit Belohnung" },
		},
	},
	{
		title = "Kampf (weitere Plätze)",
		items = {
			{ "battleStart", "Kampfbeginn nach dem Countdown" },
			{ "dinoEnter", "Dino kommt ins Feld (Brüllen)" },
			{ "blockPerfect", "«Perfekt geblockt» (zusätzlich zu Block)" },
			{ "crit", "Kritischer Treffer (zusätzlich zum Treffer)" },
			{ "dodge", "Angriff ausgewichen" },
			{ "heal", "Heilung" },
			{ "statusBad", "Gift, Brand, Blutung, Betäubung, Schwächung" },
			{ "statusGood", "Schild, Stärkung, Wut, Team-Bonus" },
			{ "enrage", "Boss wird wütend (im Spiel tiefer abgespielt)" },
			{ "specialWindup", "Ausholen vor einer Spezial" },
			{ "comboAppear", "Kombo-Kreis erscheint" },
			{ "lowHp", "Herzschlag: eigener Dino hat kaum noch Leben" },
		},
	},
	{
		title = "Zieh-UI und Ei-Kino",
		drawUI = true,
		items = {
			{ "flip", "Karte dreht sich" },
			{ "eggCrack", "Riss im Ei" },
			{ "eggHatch", "Eierschale zerspringt" },
			{ "whoosh", "Kamera-Zoom «wusch»" },
			{ "eggImpact", "Ei platzt auf: Bass-Schlag mit Grollen" },
			{ "eggSparkle", "Funkeln nach dem Aufplatzen" },
			{ "bannerPop", "Name und Seltenheits-Band poppen auf" },
			{ "uncommon", "Ungewöhnlich: Leuchten" },
			{ "rareBeam", "Selten: blauer Strahl" },
			{ "epicThunder", "Episch: Donner" },
			{ "legendaryRoar", "Legendär: Brüllen" },
			{ "legendaryChoir", "Legendär: Chor / Goldstrahl" },
			{ "mythicRumble", "Mythisch: Grollen, Himmel wird rot" },
			{ "mythicImpact", "Mythisch: Meteor-Einschlag" },
			{ "secretRise", "Secret: Regenbogen steigt auf (nach der Stille)" },
			{ "variant", "Variante (Gold, Diamond, Shadow, Neon)" },
			{ "variantRare", "Seltene Variante (ab Episch)" },
			{ "announce", "Server-Ansage (Banner)" },
			{ "announceSecret", "Server-Ansage Secret" },
		},
	},
	{
		title = "Spielfigur (Roblox-Standard, nicht in Config.Sounds)",
		builtin = true,
		items = {
			{
				"charRunning",
				"Schritte beim Laufen und Klettern (gleich auf jedem Boden)",
				"rbxasset://sounds/action_footsteps_plastic.mp3",
				true,
			},
			{ "charJumping", "Springen", "rbxasset://sounds/action_jump.mp3" },
			{ "charLanding", "Landen nach einem Sprung", "rbxasset://sounds/action_jump_land.mp3" },
			{ "charFreeFalling", "Fallen (langer Sturz)", "rbxasset://sounds/action_falling.ogg", true },
			{ "charGettingUp", "Aufstehen", "rbxasset://sounds/action_get_up.mp3" },
			{ "charDied", "Spielfigur stirbt", "rbxasset://sounds/uuhhh.mp3" },
			{ "charSplash", "Ins Wasser fallen", "rbxasset://sounds/impact_water.mp3" },
			{ "charSwimming", "Schwimmen", "rbxasset://sounds/action_swim.mp3", true },
		},
	},
}

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local Config: any = nil
local configLoaded = false
local entries: { any } = {}

local page: Frame? = nil
local head: Frame? = nil
local listFrame: ScrollingFrame? = nil
local cardNumber: TextLabel? = nil
local cardSection: TextLabel? = nil
local cardKey: TextLabel? = nil
local cardDesc: TextLabel? = nil
local cardInfo: TextLabel? = nil
local cardState: TextLabel? = nil
local autoButton: TextButton? = nil
local built = false
local loadingStarted = false

local current = 1
local auto = false
local finishedAll = false
local token = 0
local preview: Sound? = nil

local ducked = false
local pausedMusic: { Sound } = {}
local savedGroupVolume: number? = nil
--- 16.12.2026 (Wunsch des Nutzers): Gesamtlautstärke des Vorhörers (0.2 = 20 % der Config-Lautstärke).
local MASTER_VOLUME = 0.2

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function loadConfig(): any
	local ok, result = pcall(function()
		local shared = ReplicatedStorage:WaitForChild("Shared", 10)
		local folder = shared and shared:WaitForChild("Config", 10)
		local module = folder and folder:WaitForChild("Sounds", 10)
		return require(module :: ModuleScript)
	end)
	if ok and type(result) == "table" and type(result.list) == "table" then
		return result
	end
	warn(`[DevConsole] Config/Sounds nicht geladen: {tostring(result)}`)
	return nil
end

local function normalize(id: any): string
	if Config ~= nil and type(Config.normalizeId) == "function" then
		return Config.normalizeId(id)
	end
	if type(id) == "number" then
		return if id >= 1 then "rbxassetid://" .. string.format("%d", math.floor(id)) else ""
	end
	return if type(id) == "string" then id else ""
end

--- 0.45 -> "0,45", 1 -> "1"
local function decimal(n: number): string
	local s = string.format("%.2f", n)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	s = string.gsub(s, "%.", ",")
	return s
end

local function seconds(n: number): string
	local s = string.gsub(string.format("%.1f", n), "%.", ",")
	return s .. " s"
end

local function idText(id: string): string
	local number = string.match(id, "^rbxassetid://(%d+)$")
	if number then
		return "ID " .. number
	end
	local file = string.match(id, "^rbxasset://sounds/(.+)$")
	if file then
		return "Roblox intern: " .. file
	end
	return id
end

local function collect()
	table.clear(entries)
	local list: { [string]: any } = (Config and Config.list) or {}
	local seen: { [string]: boolean } = {}
	local firstById: { [string]: number } = {}

	local function add(
		sectionTitle: string,
		key: string,
		desc: string,
		cfg: any,
		builtinId: string?,
		builtinLoop: boolean?,
		drawUI: boolean?
	)
		local e: any = {
			number = #entries + 1,
			key = key,
			desc = desc,
			section = sectionTitle,
			loadState = "loading",
		}
		if cfg ~= nil then
			local music = cfg.group == "music"
			local defaultVolume = if drawUI then tonumber(Config and Config.drawUIVolume) or 1 else 1
			e.id = normalize(cfg.id)
			e.volume = tonumber(cfg.volume) or defaultVolume
			e.music = music
			e.looped = music and cfg.looped ~= false
			e.maxSeconds = tonumber(cfg.maxSeconds)
			e.fadeSeconds = math.max(tonumber(cfg.fadeSeconds) or 0.5, 0)
			e.pitchVariation = tonumber(cfg.pitchVariation) or 0
			e.inConfig = true
		else
			e.id = builtinId or ""
			e.volume = 0.65
			e.music = false
			e.looped = builtinLoop == true
			e.previewLimit = if builtinLoop then BUILTIN_LOOP_SECONDS else nil
			e.fadeSeconds = 0.3
			e.pitchVariation = 0
			e.inConfig = false
		end
		if e.id == "" then
			e.loadState = "empty"
		else
			local first = firstById[e.id]
			if first ~= nil then
				e.sameAs = first
			else
				firstById[e.id] = e.number
			end
		end
		table.insert(entries, e)
	end

	for _, section in ORDER do
		for _, item in section.items do
			local key = tostring(item[1])
			if section.builtin then
				add(section.title, key, tostring(item[2]), nil, item[3], item[4] == true, false)
			else
				seen[key] = true
				local cfg = list[key]
				if cfg ~= nil then
					add(section.title, key, tostring(item[2]), cfg, nil, nil, section.drawUI)
				end
			end
		end
	end

	-- Neue Plätze in der Config, die ORDER noch nicht kennt: vor die Spielfigur-Sounds
	local extra: { string } = {}
	for key in list do
		if not seen[key] and list[key].hidden ~= true then
			table.insert(extra, key)
		end
	end
	if #extra > 0 then
		table.sort(extra)
		local builtinStart = #entries + 1
		for i, e in entries do
			if not e.inConfig then
				builtinStart = i
				break
			end
		end
		local builtins = {}
		for i = #entries, builtinStart, -1 do
			table.insert(builtins, 1, table.remove(entries, i))
		end
		for _, key in extra do
			add("Weitere in Config.Sounds", key, "(noch keine Beschreibung im Werkzeug)", list[key], nil, nil, false)
		end
		for _, e in builtins do
			e.number = #entries + 1
			table.insert(entries, e)
		end
		-- sameAs neu berechnen (Nummern haben sich verschoben)
		table.clear(firstById)
		for _, e in entries do
			e.sameAs = nil
			if e.id ~= "" then
				local first = firstById[e.id]
				if first ~= nil then
					e.sameAs = first
				else
					firstById[e.id] = e.number
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
end

local function text(parent: Instance, value: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or FONT
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = value
	l.Parent = parent
	return l
end

local function button(parent: Instance, value: string, color: Color3, width: number, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Size = UDim2.new(0, width, 0, 30)
	b.Font = FONT
	b.TextSize = 14
	b.TextColor3 = COLOR_TEXT
	b.Text = value
	-- kein Klick-Sound des SoundControllers über das Vorhören
	b:SetAttribute("AutoClickSound", false)
	corner(b)
	b.Parent = parent
	b.Activated:Connect(onClick)
	return b
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------

local function setState(value: string, color: Color3?)
	local l = cardState
	if l then
		l.Text = value
		l.TextColor3 = color or COLOR_DIM
	end
end

local function infoText(e: any): string
	local parts: { string } = {}
	if e.id == "" then
		table.insert(parts, "stumm: keine ID eingetragen")
	else
		table.insert(parts, idText(e.id))
		if e.loadState == "ok" and e.duration then
			table.insert(parts, "Dauer " .. seconds(e.duration))
		elseif e.loadState == "failed" then
			table.insert(parts, "⚠ lädt nicht (gesperrt, privat oder gelöscht?)")
		else
			table.insert(parts, "Dauer: lädt …")
		end
	end
	table.insert(parts, "Lautstärke " .. decimal(e.volume))
	if e.music then
		table.insert(parts, if e.looped then "Musik in Schleife" else "Music")
	end
	if e.maxSeconds then
		table.insert(parts, `im Spiel nach {seconds(e.maxSeconds)} ausgeblendet`)
	end
	if e.previewLimit then
		table.insert(parts, `Schleife, hier nach {seconds(e.previewLimit)} gestoppt`)
	end
	if e.pitchVariation > 0 then
		table.insert(parts, `Tonhöhe ±{math.floor(e.pitchVariation * 100 + 0.5)} % (hier ohne)`)
	end
	if e.sameAs then
		local other = entries[e.sameAs]
		table.insert(parts, `gleiche Datei wie Nr. {e.sameAs}{if other then " (" .. other.key .. ")" else ""}`)
	end
	if not e.inConfig then
		table.insert(parts, "nicht in Config.Sounds")
	end
	return table.concat(parts, "  ·  ")
end

local function refreshRow(e: any)
	local info1: TextLabel? = e.info1
	local info2: TextLabel? = e.info2
	if info1 == nil or info2 == nil then
		return
	end
	if e.id == "" then
		info1.Text = "stumm (leer)"
		info1.TextColor3 = COLOR_DIM
		info2.Text = "keine ID"
	else
		if e.loadState == "ok" and e.duration then
			info1.Text = seconds(e.duration) .. (if e.looped then "  ⟳" else "")
			info1.TextColor3 = COLOR_OK
		elseif e.loadState == "failed" then
			info1.Text = "⚠ lädt nicht"
			info1.TextColor3 = COLOR_WARN
		else
			info1.Text = "lädt …"
			info1.TextColor3 = COLOR_DIM
		end
		info2.Text = if e.inConfig then idText(e.id) else "Roblox intern"
	end
end

local function refreshCard()
	local e = entries[current]
	if e == nil then
		return
	end
	if cardNumber then
		cardNumber.Text = `Nr. {e.number} / {#entries}`
	end
	if cardSection then
		cardSection.Text = e.section
	end
	if cardKey then
		cardKey.Text = e.key
	end
	if cardDesc then
		cardDesc.Text = e.desc
	end
	if cardInfo then
		cardInfo.Text = infoText(e)
	end
end

local function updateAutoButton()
	local b = autoButton
	if b == nil then
		return
	end
	if auto then
		b.Text = "■ Auto aus"
		b.BackgroundColor3 = COLOR_AUTO
	else
		local from = if finishedAll and current >= #entries then 1 else current
		b.Text = `▶▶ Alle ab Nr. {from}`
		b.BackgroundColor3 = COLOR_BUTTON
	end
end

local function scrollTo(row: GuiObject)
	local l = listFrame
	if l == nil then
		return
	end
	local canvasY = l.CanvasPosition.Y
	local top = row.AbsolutePosition.Y - l.AbsolutePosition.Y + canvasY
	local view = l.AbsoluteWindowSize.Y
	if top < canvasY or top + row.AbsoluteSize.Y > canvasY + view then
		l.CanvasPosition = Vector2.new(0, math.max(0, top - view * 0.35))
	end
end

--- Wählt einen Eintrag aus (ohne abzuspielen).
local function selectEntry(index: number)
	if #entries == 0 then
		return
	end
	index = math.clamp(index, 1, #entries)
	local old = entries[current]
	if old and old.row then
		old.row.BackgroundColor3 = COLOR_ROW
		old.stroke.Enabled = false
	end
	current = index
	local e = entries[current]
	if e.row then
		e.row.BackgroundColor3 = COLOR_CURRENT
		e.stroke.Enabled = true
		scrollTo(e.row)
	end
	refreshCard()
	updateAutoButton()
end

---------------------------------------------------------------------------
-- Spiel-Musik pausieren
---------------------------------------------------------------------------

local function duckMusic()
	if ducked then
		return
	end
	ducked = true
	local root = SoundService:FindFirstChild("GameSounds")
	local folder = root and root:FindFirstChild("Music")
	if folder then
		for _, s in folder:GetDescendants() do
			if s:IsA("Sound") and s.IsPlaying then
				s:Pause()
				table.insert(pausedMusic, s)
			end
		end
	end
	-- neue Musik (z. B. Kampf/Lobby-Wechsel) bleibt über die stumme Gruppe still
	local group = SoundService:FindFirstChild("GameMusicGroup")
	if group and group:IsA("SoundGroup") then
		savedGroupVolume = group.Volume
		group.Volume = 0
	end
end

local function restoreMusic()
	if not ducked then
		return
	end
	ducked = false
	local group = SoundService:FindFirstChild("GameMusicGroup")
	if group and group:IsA("SoundGroup") and savedGroupVolume ~= nil and group.Volume == 0 then
		group.Volume = savedGroupVolume
	end
	savedGroupVolume = nil
	for _, s in pausedMusic do
		if s.Parent ~= nil then
			s:Resume()
		end
	end
	table.clear(pausedMusic)
end

---------------------------------------------------------------------------
-- Abspielen
---------------------------------------------------------------------------

local function stopSound(fade: number?)
	local s = preview
	preview = nil
	if s == nil then
		return
	end
	if fade ~= nil and fade > 0 and s.IsPlaying then
		local tween = TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 })
		tween.Completed:Connect(function()
			s:Destroy()
		end)
		tween:Play()
	else
		s:Destroy()
	end
end

local playIndex: (index: number) -> ()

--- Ende eines Sounds (natürlich, gekürzt, stumm oder lädt nicht). Im Auto-Modus folgt der nächste.
local function finished(my: number, note: string?, noteColor: Color3?)
	if my ~= token then
		return
	end
	token += 1
	local after = token
	stopSound()
	if not auto then
		setState(note or "■ zu Ende", noteColor)
		return
	end
	if current >= #entries then
		auto = false
		finishedAll = true
		updateAutoButton()
		setState("✓ Alle gehört. Sag einfach, welche Nummern du ändern willst.", COLOR_OK)
		return
	end
	setState(`{note or "■ zu Ende"}  –  gleich Nr. {current + 1}`, noteColor)
	task.delay(AUTO_PAUSE_SECONDS, function()
		if after == token and auto then
			playIndex(current + 1)
		end
	end)
end

function playIndex(index: number)
	token += 1
	local my = token
	stopSound()
	selectEntry(index)
	local e = entries[current]
	if e == nil then
		return
	end
	if e.id == "" then
		setState("stumm (leer): nichts zu hören", COLOR_DIM)
		if auto then
			task.delay(AUTO_SILENT_SECONDS, function()
				finished(my, "stumm (leer)", COLOR_DIM)
			end)
		end
		return
	end
	duckMusic()

	local s = Instance.new("Sound")
	s.Name = "DevSoundPreview"
	s.SoundId = e.id
	s.Volume = e.volume * MASTER_VOLUME -- 16.12.2026 (Wunsch des Nutzers): Vorhörer auf 20 %
	s.Looped = e.looped
	s.Parent = SoundService
	preview = s

	local function onLoaded()
		if s.TimeLength > 0 then
			e.duration = s.TimeLength
			e.loadState = "ok"
			refreshRow(e)
			if current == e.number then
				refreshCard()
			end
		end
	end
	if s.IsLoaded then
		onLoaded()
	else
		s.Loaded:Connect(onLoaded)
	end
	s.Ended:Connect(function()
		finished(my)
	end)

	local limit: number? = e.maxSeconds or e.previewLimit
	if auto and e.looped then
		limit = math.min(limit or AUTO_MUSIC_SECONDS, AUTO_MUSIC_SECONDS)
	end
	if limit ~= nil then
		local fade = if e.music then 1 else e.fadeSeconds
		task.delay(limit, function()
			if my ~= token or s.Parent == nil then
				return
			end
			if fade > 0 then
				TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 }):Play()
			end
			task.delay(fade, function()
				finished(my, `■ nach {seconds(limit :: number)} ausgeblendet`)
			end)
		end)
	end
	task.delay(LOAD_TIMEOUT_SECONDS, function()
		if my == token and not s.IsLoaded then
			e.loadState = "failed"
			refreshRow(e)
			refreshCard()
			finished(my, "⚠ lädt nicht (gesperrt, privat oder gelöscht?)", COLOR_WARN)
		end
	end)

	s:Play()
	setState(if e.looped and not auto then "▶ spielt (Schleife, ■ Stopp beendet)" else "▶ spielt …", COLOR_OK)
end

local function stopAll(showState: boolean)
	local wasAuto = auto
	auto = false
	token += 1
	stopSound(0.15)
	updateAutoButton()
	if showState then
		setState(if wasAuto then "■ Auto gestoppt" else "■ gestoppt")
	end
end

local function step(delta: number)
	playIndex(math.clamp(current + delta, 1, math.max(#entries, 1)))
end

local function toggleAuto()
	if auto then
		stopAll(true)
		return
	end
	if finishedAll and current >= #entries then
		current = 1
	end
	finishedAll = false
	auto = true
	updateAutoButton()
	playIndex(current)
end

---------------------------------------------------------------------------
-- Dauer aller Sounds laden
---------------------------------------------------------------------------

local function loadDurations()
	if loadingStarted then
		return
	end
	loadingStarted = true
	local folder = Instance.new("Folder")
	folder.Name = "DevSoundPreviewCache"
	local byId: { [string]: Sound } = {}
	local list: { Instance } = {}
	for _, e in entries do
		if e.id ~= "" and byId[e.id] == nil then
			local s = Instance.new("Sound")
			s.Name = e.key
			s.SoundId = e.id
			s.Volume = 0
			s.Parent = folder
			byId[e.id] = s
			table.insert(list, s)
		end
	end
	folder.Parent = SoundService
	task.spawn(function()
		local failed: { [string]: boolean } = {}
		pcall(function()
			ContentProvider:PreloadAsync(list, function(contentId: string, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Failure then
					failed[contentId] = true
				end
			end)
		end)
		local deadline = os.clock() + 8
		for id, s in byId do
			while not s.IsLoaded and not failed[id] and os.clock() < deadline do
				task.wait(0.1)
			end
		end
		for _, e in entries do
			local s = byId[e.id]
			if s ~= nil and e.loadState ~= "ok" then
				if s.IsLoaded and s.TimeLength > 0 then
					e.duration = s.TimeLength
					e.loadState = "ok"
				else
					e.loadState = "failed"
				end
				refreshRow(e)
			end
		end
		refreshCard()
		folder:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function relayout()
	local p = page
	local h = head
	local l = listFrame
	if p == nil or h == nil or l == nil then
		return
	end
	if p.AbsoluteSize.Y < COMPACT_BELOW then
		-- kleiner Bildschirm: Kopf scrollt mit der Liste
		if h.Parent ~= l then
			h.Parent = l
		end
		l.Position = UDim2.new()
		l.Size = UDim2.fromScale(1, 1)
	else
		if h.Parent ~= p then
			h.Parent = p
		end
		h.Position = UDim2.new()
		-- The window UIScale has already scaled AbsoluteSize. Convert back to page units.
		local height = math.round(h.AbsoluteSize.Y * p.Size.Y.Offset / p.AbsoluteSize.Y) + 6
		l.Position = UDim2.fromOffset(0, height)
		l.Size = UDim2.new(1, 0, 1, -height)
	end
end

local function makeRow(e: any, order: number)
	local r = Instance.new("TextButton")
	r.Name = "Row" .. e.number
	r.AutoButtonColor = false
	r.Text = ""
	r.BackgroundColor3 = COLOR_ROW
	r.Size = UDim2.new(1, 0, 0, 42)
	r.LayoutOrder = order
	r:SetAttribute("AutoClickSound", false)
	corner(r)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = COLOR_GOLD
	stroke.Thickness = 2
	stroke.Enabled = false
	stroke.Parent = r

	local num = text(r, tostring(e.number), 15, COLOR_GOLD)
	num.TextXAlignment = Enum.TextXAlignment.Center
	num.Position = UDim2.fromOffset(4, 0)
	num.Size = UDim2.new(0, 32, 1, 0)

	local textWidth = -(42 + INFO_W + 82)
	local key = text(r, e.key, 14, COLOR_TEXT)
	key.Position = UDim2.fromOffset(42, 3)
	key.Size = UDim2.new(1, textWidth, 0, 18)
	local desc = text(r, e.desc, 12, COLOR_DIM, FONT_BODY)
	desc.Position = UDim2.fromOffset(42, 21)
	desc.Size = UDim2.new(1, textWidth, 0, 17)

	local info1 = text(r, "", 13, COLOR_DIM)
	info1.Position = UDim2.new(1, -(INFO_W + 80), 0, 3)
	info1.Size = UDim2.new(0, INFO_W - 4, 0, 18)
	local info2 = text(r, "", 11, COLOR_DIM, FONT_BODY)
	info2.Position = UDim2.new(1, -(INFO_W + 80), 0, 21)
	info2.Size = UDim2.new(0, INFO_W - 4, 0, 17)

	local play = button(r, "▶", COLOR_ON, 34, function()
		playIndex(e.number)
	end)
	play.Position = UDim2.new(1, -76, 0.5, -15)
	local stop = button(r, "■", COLOR_MINUS, 34, function()
		selectEntry(e.number)
		stopAll(true)
	end)
	stop.Position = UDim2.new(1, -38, 0.5, -15)

	r.Activated:Connect(function()
		-- Zeile anklicken: auswählen, laufender Sound stoppt
		if preview ~= nil or auto then
			stopAll(true)
		end
		selectEntry(e.number)
	end)

	e.row = r
	e.stroke = stroke
	e.info1 = info1
	e.info2 = info2
	refreshRow(e)
	r.Parent = listFrame
end

local function buildUi()
	local p = page
	if p == nil or built then
		return
	end
	built = true

	if Config == nil then
		local l = text(p, "Config.Sounds nicht gefunden (ReplicatedStorage.Shared.Config.Sounds).", 14, COLOR_WARN)
		l.Size = UDim2.new(1, 0, 0, 30)
		return
	end

	local h = Instance.new("Frame")
	h.Name = "Head"
	h.BackgroundTransparency = 1
	h.Size = UDim2.new(1, 0, 0, 0)
	h.AutomaticSize = Enum.AutomaticSize.Y
	h.LayoutOrder = -1
	local hl = Instance.new("UIListLayout")
	hl.Padding = UDim.new(0, 6)
	hl.SortOrder = Enum.SortOrder.LayoutOrder
	hl.Parent = h
	head = h

	-- aktueller Eintrag, gross
	local card = Instance.new("Frame")
	card.Name = "Current"
	card.BackgroundColor3 = COLOR_PANEL
	card.Size = UDim2.new(1, 0, 0, 132)
	card.LayoutOrder = 1
	corner(card, 8)
	local cardStroke = Instance.new("UIStroke")
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Color = COLOR_GOLD
	cardStroke.Thickness = 1.5
	cardStroke.Parent = card
	card.Parent = h

	local number = text(card, "", 22, COLOR_GOLD)
	number.Position = UDim2.fromOffset(12, 6)
	number.Size = UDim2.new(0, 170, 0, 26)
	cardNumber = number
	local section = text(card, "", 13, COLOR_DIM, FONT_BODY)
	section.TextXAlignment = Enum.TextXAlignment.Right
	section.Position = UDim2.new(0, 186, 0, 8)
	section.Size = UDim2.new(1, -198, 0, 22)
	cardSection = section
	local key = text(card, "", 20, COLOR_TEXT)
	key.Position = UDim2.fromOffset(12, 32)
	key.Size = UDim2.new(1, -24, 0, 24)
	cardKey = key
	local desc = text(card, "", 14, COLOR_DIM, FONT_BODY)
	desc.Position = UDim2.fromOffset(12, 56)
	desc.Size = UDim2.new(1, -24, 0, 18)
	cardDesc = desc
	local info = text(card, "", 12, COLOR_DIM, FONT_BODY)
	info.TextWrapped = true
	info.TextTruncate = Enum.TextTruncate.None
	info.TextYAlignment = Enum.TextYAlignment.Top
	info.Position = UDim2.fromOffset(12, 77)
	info.Size = UDim2.new(1, -24, 0, 30)
	cardInfo = info
	local state = text(card, "Bereit. ▶ Abspielen oder «Alle» drücken.", 13, COLOR_DIM)
	state.Position = UDim2.fromOffset(12, 108)
	state.Size = UDim2.new(1, -24, 0, 18)
	cardState = state

	-- Steuerung
	local controls = Instance.new("Frame")
	controls.Name = "Controls"
	controls.BackgroundTransparency = 1
	controls.Size = UDim2.new(1, 0, 0, 0)
	controls.AutomaticSize = Enum.AutomaticSize.Y
	controls.LayoutOrder = 2
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.Wraps = true
	cl.Padding = UDim.new(0, 6)
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Parent = controls
	controls.Parent = h
	local prev = button(controls, "◀ Zurück", COLOR_BUTTON, 84, function()
		step(-1)
	end)
	prev.LayoutOrder = 1
	local play = button(controls, "▶ Abspielen", COLOR_ON, 104, function()
		playIndex(current)
	end)
	play.LayoutOrder = 2
	local stop = button(controls, "■ Stopp", COLOR_MINUS, 74, function()
		stopAll(true)
	end)
	stop.LayoutOrder = 3
	local nextButton = button(controls, "Weiter ▶", COLOR_BUTTON, 84, function()
		step(1)
	end)
	nextButton.LayoutOrder = 4
	local autoB = button(controls, "", COLOR_BUTTON, 150, toggleAuto)
	autoB.LayoutOrder = 5
	autoButton = autoB

	local note = text(
		h,
		"Spielt nur bei dir, mit der Lautstärke aus Config.Sounds (ohne Einstellungen). Die Spiel-Musik pausiert, "
			.. "solange du hier hörst. «Alle» spielt ab der gewählten Nummer, Musik höchstens 15 s.",
		11,
		COLOR_DIM,
		FONT_BODY
	)
	note.TextWrapped = true
	note.TextTruncate = Enum.TextTruncate.None
	note.Size = UDim2.new(1, 0, 0, 0)
	note.AutomaticSize = Enum.AutomaticSize.Y
	note.LayoutOrder = 3

	h.Parent = p

	-- Liste
	local l = Instance.new("ScrollingFrame")
	l.Name = "List"
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.ScrollBarThickness = 6
	l.CanvasSize = UDim2.new()
	l.AutomaticCanvasSize = Enum.AutomaticSize.Y
	l.Position = UDim2.fromOffset(0, 200)
	l.Size = UDim2.new(1, 0, 1, -200)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = l
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingLeft = UDim.new(0, 2)
	pad.Parent = l
	l.Parent = p
	listFrame = l

	local order = 0
	local lastSection: string? = nil
	for _, e in entries do
		if e.section ~= lastSection then
			lastSection = e.section
			local count = 0
			for _, other in entries do
				if other.section == e.section then
					count += 1
				end
			end
			order += 1
			local header = text(l, `{e.section}  ({count})`, 15, COLOR_GOLD)
			header.Size = UDim2.new(1, 0, 0, 26)
			header.TextYAlignment = Enum.TextYAlignment.Bottom
			header.LayoutOrder = order
		end
		order += 1
		makeRow(e, order)
	end

	p:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	h:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	relayout()
	selectEntry(current)
end

---------------------------------------------------------------------------
-- Vertrag
---------------------------------------------------------------------------

function SoundBoard.mount(target: Frame)
	page = target
end

function SoundBoard.activate()
	if page == nil then
		return
	end
	if not configLoaded then
		configLoaded = true
		Config = loadConfig()
		collect()
	end
	buildUi()
	task.defer(relayout)
	if #entries > 0 then
		loadDurations()
	end
end

function SoundBoard.deactivate()
	if built then
		stopAll(false)
		setState("Bereit. ▶ Abspielen oder «Alle» drücken.")
	end
	restoreMusic()
end

function SoundBoard.count(): number
	return #entries
end

return SoundBoard
