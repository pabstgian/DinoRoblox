--!strict
--[[
	ArenaFxController – Flutlicht, Arena-Typ und Tafel-Modus der Riesen-Arenen (Neubau Phase 2, Stufe B). Nur Anzeige.

	Tut NICHTS, solange Config/Map.luau `enabled` nicht true ist oder die Arena fehlt (MapNeu/<Zeitalter>/Arena).
	Findet die Arenen über Ereignisse (ChildAdded, kein Abfragen in Schleifen) und reagiert auf Attribute am
	Arena-Ordner (setzt der Server, Regions/Arena.luau):
	  Lights (bool)       an: Köpfe flackern nacheinander an (MapLook/Arena masts.warmup), Lampen Neon in lampOn,
	                      SpotLights FloodSpot/FillSpot blenden auf OnBrightness, Licht-Kegel FloodBeam an. aus: alles aus.
	  ArenaType (string)  "Land", "Wasser", "Luft". Der Server schaltet die Schichten selbst; der Client nur bei einem
	                      lokalen Vorrang (setArenaType unten).
	  ArenaScreen.ScreenMode  Tafel-Text "Status" aus MapLook/Arena board.modeText (Idle, Live, Replay).
	  LavaGlow (Teil-Attribut, Map-Polish 09.12.2026)  Kreide: glühende Lava-Teile (Risse, Bahnen, Becken, Krater-Kerne)
	                      pulsieren langsam heller und zurück (MapLook/Arena decor.Kreide.pulse). Endlos-Tween der
	                      Engine je Teil, Periode je Lage leicht versetzt; beim Abbau der Arena gestoppt.
	Teile, die später ankommen (StreamingEnabled), bekommen sofort den aktuellen Zustand (DescendantAdded).

	Öffentlich (mit PUNKT), für den Kampf-Client, solange Kämpfe client-seitig laufen:
	    ArenaFxController.setFightActive(ageId?, on?)   on = true/false: lokaler Vorrang für das Flutlicht,
	                                                    nil: wieder dem Server folgen. ageId nil = alle Arenen.
	    ArenaFxController.setArenaType(ageId?, kind?)   lokaler Vorrang "Land"/"Wasser"/"Luft", nil = Server
	    ArenaFxController.isLit(ageId?): boolean
	Aufrufen soll BattleUIController bei Kampf-Beginn und -Ende, sobald Kämpfe in die Arena ziehen
	(Map.arena.useForBattles). STUDIO-TEST: Flackern, Helligkeit bei Nacht, Streaming (Masten kommen spät an).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local function loadConfig(name: string, sub: string?): any
	local ok, result = pcall(function()
		local config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
		if sub then
			return require(config:WaitForChild(sub):WaitForChild(name) :: ModuleScript)
		end
		return require(config:WaitForChild(name) :: ModuleScript)
	end)
	if ok and type(result) == "table" then
		return result
	end
	warn(`[ArenaFx] Config {name} nicht geladen: {result}`)
	return nil
end

local Map = loadConfig("Map")
local ArenaLook = loadConfig("Arena", "MapLook")

local ArenaFxController = {}

type Entry = {
	age: string,
	folder: Instance,
	--- Lokaler Vorrang (nil = Attribut des Servers).
	lights: boolean?,
	kind: string?,
	--- Zuletzt angezeigter Licht-Zustand und Zähler gegen veraltete Flacker-Abläufe.
	shown: boolean,
	token: number,
	conns: { RBXScriptConnection },
	--- Lava-Pulsieren (Endlos-Tweens) je Teil.
	pulses: { [Instance]: Tween },
}

local entries: { [string]: Entry } = {}
local started = false

local masts: any = if ArenaLook then ArenaLook.masts else nil
local LAMP_ON: Color3 = if masts then masts.lampOn else Color3.fromRGB(255, 244, 214)
local LAMP_OFF: Color3 = if masts then masts.lampOff else Color3.fromRGB(140, 143, 158)
local WARMUP: number = if masts and type(masts.warmup) == "number" then masts.warmup else 1.2
local FADE = 0.6
local FLICKER = { true, false, true, false, true, false }
local DEFAULT_TYPE: string = if ArenaLook then ArenaLook.types.default else "Land"
local PULSE: any = if ArenaLook and ArenaLook.decor and ArenaLook.decor.Kreide then ArenaLook.decor.Kreide.pulse else nil
local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------------------
-- Lava pulsiert (Kreide)
---------------------------------------------------------------------------

local function pulse(e: Entry, d: Instance)
	if not d:IsA("BasePart") or d:GetAttribute("LavaGlow") ~= true or e.pulses[d] ~= nil then
		return
	end
	local period: number = if PULSE and type(PULSE.period) == "number" then PULSE.period else 2.4
	local brighten: number = if PULSE and type(PULSE.brighten) == "number" then PULSE.brighten else 0.35
	local part = d :: BasePart
	local p = part.Position
	local shift = ((p.X * 0.37 + p.Z * 0.11) % 1 + 1) % 1
	local info = TweenInfo.new(period * (0.8 + 0.4 * shift) / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local ok, tween = pcall(TweenService.Create, TweenService, part, info, { Color = part.Color:Lerp(WHITE, brighten) })
	if ok and tween then
		e.pulses[d] = tween
		tween:Play()
	end
end

---------------------------------------------------------------------------
-- Flutlicht
---------------------------------------------------------------------------

local function wantLights(e: Entry): boolean
	if e.lights ~= nil then
		return e.lights
	end
	return e.folder:GetAttribute("Lights") == true
end

--- Ein Licht-Teil (Lampe, SpotLight, Beam) in den Zustand `on` setzen. `fade` > 0: SpotLight blendet auf.
local function applyOne(d: Instance, on: boolean, fade: number)
	if d:IsA("BasePart") then
		if d.Name == "FloodLamp" then
			d.Material = if on then Enum.Material.Neon else Enum.Material.Glass
			-- 15.12.2026 (Wunsch des Nutzers: Lampen zu grell): Neon-Farbe gedämpft (wie MapService dimGlow 0.75)
			local h, s, v = LAMP_ON:ToHSV()
			d.Color = if on then Color3.fromHSV(h, s, v * 0.75) else LAMP_OFF
		end
	elseif d:IsA("SpotLight") then
		local target = d:GetAttribute("OnBrightness")
		local brightness = if type(target) == "number" then target else d.Brightness
		if on then
			d.Enabled = true
			if fade > 0 then
				d.Brightness = 0
				TweenService:Create(d, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = brightness }):Play()
			else
				d.Brightness = brightness
			end
		else
			d.Enabled = false
			d.Brightness = brightness
		end
	elseif d:IsA("Beam") and d.Name == "FloodBeam" then
		d.Enabled = on
	end
end

local function applyMast(mast: Instance, on: boolean, fade: number)
	for _, d in mast:GetDescendants() do
		applyOne(d, on, fade)
	end
end

local function mastList(e: Entry): { Instance }
	local folder = e.folder:FindFirstChild("Masts")
	local list = {}
	if folder == nil then
		return list
	end
	for _, mast in folder:GetChildren() do
		table.insert(list, mast)
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

local function refreshLights(e: Entry, animate: boolean)
	local on = wantLights(e)
	if on == e.shown and animate then
		return
	end
	e.shown = on
	e.token += 1
	local token = e.token
	local list = mastList(e)
	if not on or not animate then
		for _, mast in list do
			applyMast(mast, on, 0)
		end
		return
	end
	-- Anflackern: Mast für Mast, kurz an/aus, dann aufblenden
	for i, mast in list do
		task.delay((i - 1) * WARMUP / math.max(#list, 1), function()
			for _, state in FLICKER do
				if e.token ~= token then
					return
				end
				applyMast(mast, state, 0)
				task.wait(0.05 + 0.04 * math.random())
			end
			if e.token == token then
				applyMast(mast, true, FADE)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Arena-Typ (nur bei lokalem Vorrang)
---------------------------------------------------------------------------

local function applyTypePart(d: Instance, active: boolean)
	if d:IsA("BasePart") then
		local base = d:GetAttribute("BaseTransparency")
		d.Transparency = if active then (if type(base) == "number" then base else 0) else 1
	end
end

local function wantType(e: Entry): string
	if e.kind then
		return e.kind
	end
	local kind = e.folder:GetAttribute("ArenaType")
	return if type(kind) == "string" then kind else DEFAULT_TYPE
end

local function refreshType(e: Entry)
	local types = e.folder:FindFirstChild("Types")
	if types == nil then
		return
	end
	local kind = wantType(e)
	for _, layer in types:GetChildren() do
		local active = layer.Name == kind
		for _, d in layer:GetDescendants() do
			applyTypePart(d, active)
		end
	end
end

---------------------------------------------------------------------------
-- Anzeigetafel (nur Modus-Text, keine Daten)
---------------------------------------------------------------------------

local function applyScreen(screen: Instance)
	local mode = screen:GetAttribute("ScreenMode")
	local texts = if ArenaLook then ArenaLook.board.modeText else nil
	if type(mode) ~= "string" or texts == nil or texts[mode] == nil then
		return
	end
	local status = screen:FindFirstChild("Status", true)
	if status and status:IsA("TextLabel") then
		status.Text = texts[mode]
	end
end

local function watchScreen(e: Entry, screen: Instance)
	applyScreen(screen)
	table.insert(
		e.conns,
		screen:GetAttributeChangedSignal("ScreenMode"):Connect(function()
			applyScreen(screen)
		end)
	)
end

---------------------------------------------------------------------------
-- Arenen finden
---------------------------------------------------------------------------

local function detach(age: string)
	local e = entries[age]
	if e == nil then
		return
	end
	e.token += 1
	for _, conn in e.conns do
		conn:Disconnect()
	end
	for _, tween in e.pulses do
		tween:Cancel()
	end
	table.clear(e.pulses)
	entries[age] = nil
end

local function inside(e: Entry, d: Instance, name: string): boolean
	local folder = e.folder:FindFirstChild(name)
	return folder ~= nil and d:IsDescendantOf(folder)
end

local function attach(age: string, folder: Instance)
	local old = entries[age]
	if old and old.folder == folder then
		return
	end
	detach(age)
	local e: Entry = { age = age, folder = folder, lights = nil, kind = nil, shown = false, token = 0, conns = {}, pulses = {} }
	entries[age] = e

	table.insert(
		e.conns,
		folder:GetAttributeChangedSignal("Lights"):Connect(function()
			refreshLights(e, true)
		end)
	)
	table.insert(
		e.conns,
		folder:GetAttributeChangedSignal("ArenaType"):Connect(function()
			if e.kind then
				-- Der Server hat umgeschaltet; der lokale Vorrang gilt weiter.
				task.defer(refreshType, e)
			end
		end)
	)
	-- Später ankommende Teile (Streaming) bekommen sofort den aktuellen Zustand.
	table.insert(
		e.conns,
		folder.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") and d:GetAttribute("ArenaScreen") == true then
				watchScreen(e, d)
			end
			pulse(e, d)
			if e.shown and inside(e, d, "Masts") then
				applyOne(d, true, 0)
			elseif e.kind and d:IsA("BasePart") and inside(e, d, "Types") then
				local layer = d.Parent
				while layer and layer.Parent and layer.Parent.Name ~= "Types" do
					layer = layer.Parent
				end
				applyTypePart(d, layer ~= nil and layer.Name == e.kind)
			end
		end)
	)
	table.insert(
		e.conns,
		folder.AncestryChanged:Connect(function()
			if not folder:IsDescendantOf(Workspace) and entries[age] == e then
				detach(age)
			end
		end)
	)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("ArenaScreen") == true then
			watchScreen(e, d)
		end
		pulse(e, d)
	end
	refreshLights(e, false)
end

local function watchAge(ageFolder: Instance)
	local age = ageFolder:GetAttribute("Age")
	local id = if type(age) == "string" then age else ageFolder.Name
	local function try(child: Instance)
		if child.Name == "Arena" then
			attach(id, child)
		end
	end
	for _, child in ageFolder:GetChildren() do
		try(child)
	end
	ageFolder.ChildAdded:Connect(try)
end

local function watchRoot(root: Instance)
	for _, child in root:GetChildren() do
		watchAge(child)
	end
	root.ChildAdded:Connect(watchAge)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

local function each(ageId: string?, fn: (Entry) -> ())
	if ageId then
		local e = entries[ageId]
		if e then
			fn(e)
		end
		return
	end
	for _, e in entries do
		fn(e)
	end
end

--- Lokaler Vorrang für das Flutlicht (Kampf läuft client-seitig). on = nil: wieder dem Server folgen.
function ArenaFxController.setFightActive(ageId: string?, on: boolean?)
	each(ageId, function(e)
		e.lights = on
		refreshLights(e, true)
	end)
end

--- Lokaler Vorrang für den Arena-Typ ("Land", "Wasser", "Luft"). kind = nil: wieder dem Server folgen.
function ArenaFxController.setArenaType(ageId: string?, kind: string?)
	each(ageId, function(e)
		e.kind = kind
		refreshType(e)
	end)
end

function ArenaFxController.isLit(ageId: string?): boolean
	local lit = false
	each(ageId, function(e)
		lit = lit or e.shown
	end)
	return lit
end

function ArenaFxController:Start()
	if started or Map == nil or Map.enabled ~= true then
		return
	end
	started = true
	local name: string = Map.folderName or "MapNeu"
	local root = Workspace:FindFirstChild(name)
	if root then
		watchRoot(root)
	end
	Workspace.ChildAdded:Connect(function(child)
		if child.Name == name then
			watchRoot(child)
		end
	end)
end

return ArenaFxController
