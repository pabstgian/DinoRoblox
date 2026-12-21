--!strict
--[[
	BattleUIController/AttackFx.luau – Effekte der Angriffe in einer Arena (Angriffsanimationen 11.12.2026).

	Eine Instanz je Arena (Arena.new legt sie an: arena.fx). Liest die Rezepte aus Shared.Animations.Attacks
	(normal = Normalangriff, bubble = Bubble-Attacke, Super = bubble) und spielt die Bausteine aus
	AttackFxBlocks.luau in Phasen:
	  Aufladen (charge)  ab Start bis kurz vor dem Einschlag, folgt der Quelle (Maul, Schwanz, Fuss …)
	  Flug (travel)      startet TRAVEL_TIME vor dem Einschlag (Strahl, Geschoss, Bodenriss …)
	  Einschlag (impact) am Marker "Impact" (weitere Marker: kleinerer Einschlag), je Ziel
	  Nachglühen (after) kurz nach dem Einschlag
	Stufen (Attacks.fxTier): ab 3 Licht und Kamera-Wackeln, ab 4 Bildschirmblitz, grosse Schockwelle, Funkeln und
	Aufladen mit Aura, 5 (Secret, Bosse) zusätzlich Einschlag-Frame und Regenbogen-Glitzer. Hybride: Stufe ≥ 4.
	Treffer-Arten (Politur 14.12.2026): Krit = grösser + weisser Kreuz-Stern und Funkenkranz (Baustein "crit"),
	Blockiert = halb so gross + grünes Abprallen am Schild ("deflect"), Ausgewichen = kein Einschlag am Ziel, nur
	Luftzug-Linien, die vorbeischiessen ("whiff").
	Hit-Stop: bei Krit, Super und ab Stufe 4 halten Angreifer und Ziel am Haupt-Einschlag 2–4 Bilder an
	(Animations.hold), die Effekte laufen weiter. Rückstoss: das Ziel weicht nach Wucht zurück (Arena:recoil;
	Stufe, Krit und Super stossen stärker, Blockiert nur leicht, Ausgewichen gar nicht).
	Zeit: Verzögerungen und Bild-Schritte laufen über die Angriffs-Uhr (Shared.Animations.Clock), damit Zeitlupe,
	Pause und Bild-für-Bild im Angriffs-Labor alles gemeinsam anhalten. Im Spiel läuft die Uhr mit Tempo 1.
	Qualität: 0 (Handy / Grafik 1–3), 1 (Grafik 4–6 oder Handy mit Automatik), 2 (sonst). Zuschauer-Arenen eine
	Stufe tiefer, ohne Bildschirm-Effekte. Abbruch (K.O., Kampfende, Arena weg) räumt alles sofort weg.

	    local fx = AttackFx.new(arena)
	    fx:normalHit(ref, targetRef, markerIndex, flags)                      -- am Marker des Normalangriffs
	    fx:bubbleStart(ref, targetRefsFn, impactIn, isSuper)                   -- beim Ausholen der Bubble-Attacke
	    fx:bubbleHit(ref, targetRef, markerIndex, flags, isSuper)             -- am Marker der Bubble-Attacke
	    fx:cancel(ref)   fx:destroy()
]]

local UserInputService = game:GetService("UserInputService")

local Blocks = require(script.Parent:WaitForChild("AttackFxBlocks") :: ModuleScript)
local Sun = require(script.Parent:WaitForChild("AureonFx") :: ModuleScript)
-- 19.12.2026: Signatur-Angriffe aus echten 3D-Teilen (Daten: Shared.Animations.AttackSignatures)
local Impacts = require(script.Parent:WaitForChild("AttackImpacts") :: ModuleScript) :: any
local Clock: any = (Blocks :: any).Kit.Clock

local AttackFx = {}
AttackFx.__index = AttackFx

-- 18.12.2026: Limited-Dinos (Shop-Paket) spielen ihre eigenen Angriffe aus Shared.Modules.SpecialFx
local SpecialFxModule: any = nil
local function specialFx(): any
	if SpecialFxModule == nil then
		local ok, result = pcall(function()
			local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
			local modules = shared and shared:WaitForChild("Modules", 5)
			local m = modules and modules:FindFirstChild("SpecialFx")
			return if m then require(m :: ModuleScript) else nil
		 end)
		SpecialFxModule = if ok and type(result) == "table" then result else false
	end
	return if SpecialFxModule == false then nil else SpecialFxModule
end
-- 18.12.2026: + die 5 Secret-Ei-Dinos (Config/SecretEggs)
local LIMITED_FX = { Mechatyrann = true, Phantomraptor = true, Myzelosaurus = true, Bluetenhorn = true, Runenpanzer = true,
	Sternschwinge = true, Solarphoenix = true, Korallviathan = true, Chronodon = true, Aurorasaurus = true }

local V3 = Vector3.new
local CF = CFrame.new

local Attacks: any = nil
local function attacks(): any
	if Attacks == nil then
		local ok, result = pcall(function()
			local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
			local anim = shared and shared:WaitForChild("Animations", 5)
			local m = anim and anim:WaitForChild("Attacks", 5)
			return if m then require(m :: ModuleScript) else nil
		end)
		Attacks = if ok and type(result) == "table" then result else false
	end
	return if Attacks == false then nil else Attacks
end
AttackFx.attacks = attacks

local Animations: any = nil
--- Hit-Stop: Animation eines Akteurs kurz anhalten (Uhr-Sekunden).
local function hold(actor: any, seconds: number)
	if actor == nil or actor.model == nil or seconds <= 0 then
		return
	end
	if Animations == nil then
		local ok, result = pcall(function()
			local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
			local m = shared and shared:WaitForChild("Animations", 5)
			return if m then require(m :: ModuleScript) else nil
		end)
		Animations = if ok and type(result) == "table" then result else false
	end
	if Animations and type(Animations.hold) == "function" then
		pcall(Animations.hold, actor.model, seconds)
	end
end

--- Testansicht (Studio): Hit-Stop abschalten (Vergleich mit/ohne).
AttackFx.hitStop = true
--- Zähler für das Angriffs-Labor: gespielte Bausteine und Hit-Stops seit dem letzten Zurücksetzen.
AttackFx.stats = { blocks = 0, holds = 0 }

-------------------------------------------------------------------------------- Qualität
local qualityCache: number? = nil
local qualityAt = 0
--- Testansicht (Studio): Qualität fest einstellen (nil = automatisch).
AttackFx.forceQuality = nil :: number?
function AttackFx.quality(): number
	if AttackFx.forceQuality ~= nil then
		return AttackFx.forceQuality :: number
	end
	local now = os.clock()
	if qualityCache ~= nil and now - qualityAt < 5 then
		return qualityCache
	end
	qualityAt = now
	local level = 0 -- 0 = Automatik
	pcall(function()
		local gs = UserSettings():GetService("UserGameSettings")
		level = gs.SavedQualityLevel.Value
	end)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local q: number
	if level == 0 then
		q = if touch then 1 else 2
	elseif level <= 3 then
		q = 0
	elseif level <= 6 then
		q = 1
	else
		q = 2
	end
	if touch then
		q = math.min(q, 1)
	end
	qualityCache = q
	return q
end

local COUNT = { [0] = 0.35, [1] = 0.65, [2] = 1 }
local TIER_SCALE = { 0.8, 0.92, 1.05, 1.2, 1.35 }

-------------------------------------------------------------------------------- Punkte am Modell
local function partOf(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

--- Äusserster Punkt eines Teils in Richtung d (Stützfunktion des Quaders).
local function support(p: BasePart, d: Vector3): Vector3
	local cf = p.CFrame
	local h = p.Size * 0.5
	local ext = math.abs(cf.RightVector:Dot(d)) * h.X + math.abs(cf.UpVector:Dot(d)) * h.Y + math.abs(cf.LookVector:Dot(d)) * h.Z
	return p.Position + d * ext
end

local function lastTail(model: Model): BasePart?
	local best: BasePart? = nil
	local bestIndex = 0
	for _, c in model:GetChildren() do
		if c:IsA("BasePart") then
			local n = tonumber(string.match(c.Name, "^Tail(%d+)$"))
			if n and n > bestIndex then
				best, bestIndex = c, n
			end
		end
	end
	return best
end

--- Weltpunkt der Effekt-Quelle eines Akteurs (bewegt sich mit der Animation).
local function sourcePoint(actor: any, where: string?): Vector3
	local model: Model = actor.model
	local root: BasePart = actor.root
	local fwd = root.CFrame.LookVector
	local up = Vector3.yAxis
	local function first(...: string): BasePart?
		for _, n in { ... } do
			local p = partOf(model, n)
			if p then
				return p
			end
		end
		return nil
	end
	if where == "tail" then
		local t = lastTail(model)
		if t then
			return support(t, -fwd)
		end
	elseif where == "foot" then
		local f = first("FootR", "FrontFootR", "LegLowerR", "FrontLowerR")
		if f then
			return support(f, -up)
		end
	elseif where == "front" then
		local f = first("FrontFootR", "FrontLowerR", "HandR", "ArmLowerR")
		if f then
			return support(f, -up)
		end
	elseif where == "claw" then
		local f = first("HandR", "ArmLowerR", "FrontLowerR", "FrontFootR")
		if f then
			return support(f, fwd)
		end
	elseif where == "wing" then
		local f = first("WingTipR", "WingR", "WingTipL")
		if f then
			return f.Position
		end
	elseif where == "horn" or where == "head" then
		local h = first("Head", "Jaw")
		if h then
			return support(h, (fwd + up * 0.4).Unit)
		end
	elseif where == "body" then
		return root.Position + V3(0, actor.size.Y * 0.5, 0)
	elseif where == "ground" then
		return root.Position + fwd * math.max(actor.size.X, actor.size.Z) * 0.45 + V3(0, 0.3, 0)
	elseif where == "back" then
		local b = first("Body")
		if b then
			return support(b, up)
		end
	end
	-- Standard: Maul
	local jaw = first("Jaw", "Head")
	if jaw then
		local head = partOf(model, "Head")
		local p = support(jaw, fwd)
		if head and head ~= jaw then
			p = p:Lerp(support(head, fwd), 0.5)
		end
		return p
	end
	return root.Position + V3(0, actor.size.Y * 0.6, 0) + fwd * actor.size.Z * 0.4
end
AttackFx.sourcePoint = sourcePoint

local function centerOf(actor: any): Vector3
	return actor.root.Position + V3(0, actor.size.Y * 0.45, 0)
end

-------------------------------------------------------------------------------- Varianten-Farben
-- 12.12.2026 (Wunsch des Nutzers): Angriffe folgen der Farbvariante des Dinos (Attribut "Variant" am Modell):
-- Gold = goldene Strahlen, Shiny = eisblau/weiss, Rainbow = wechselnde Regenbogenfarbe, Neon = grün/pink,
-- Galaxy = violett/pink, Shadow = dunkler Kern mit violettem Rand (dunkle Teile leuchten nicht, Weiss wird violett).
local VARIANT_COLORS: { [string]: { any } } = {
	Gold = { Color3.fromRGB(255, 195, 40), Color3.fromRGB(255, 240, 170) },
	Diamond = { Color3.fromRGB(140, 230, 255), Color3.fromRGB(255, 255, 255) },
	Shadow = { Color3.fromRGB(28, 6, 48), Color3.fromRGB(165, 70, 255), true },
	Neon = { Color3.fromRGB(0, 255, 170), Color3.fromRGB(255, 40, 210) },
	Galaxy = { Color3.fromRGB(70, 125, 255), Color3.fromRGB(255, 110, 225) }, -- 21.12.2026: blau statt violett
}

local function variantOf(actor: any): string?
	local v = actor and actor.model and actor.model:GetAttribute("Variant")
	if type(v) == "string" and (VARIANT_COLORS[v] ~= nil or v == "Rainbow") then
		return v
	end
	return nil
end
AttackFx.variantOf = variantOf

local function isWhite(c: Color3): boolean
	return c.R > 0.93 and c.G > 0.93 and c.B > 0.93
end

local function seqToEdge(seq: ColorSequence, edge: Color3): ColorSequence
	local kps = {}
	for i, kp in seq.Keypoints do
		kps[i] = ColorSequenceKeypoint.new(kp.Time, if isWhite(kp.Value) then edge else kp.Value)
	end
	return ColorSequence.new(kps)
end

--- Shadow: dunkle Farben ohne Leuchten (sonst unsichtbar, weil additiv), weisse Kerne werden violett.
local function shadowize(inst: Instance, edge: Color3)
	if inst:IsA("BasePart") then
		if inst.Transparency < 1 and isWhite(inst.Color) then
			inst.Color = edge
		end
	elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
		local fx = inst :: any
		local first = fx.Color.Keypoints[1].Value
		local lum = first.R * 0.3 + first.G * 0.59 + first.B * 0.11
		if lum < 0.25 then
			fx.LightEmission = 0
			fx.LightInfluence = 0
		else
			fx.Color = seqToEdge(fx.Color, edge)
		end
	elseif inst:IsA("UIStroke") then
		if isWhite(inst.Color) then
			inst.Color = edge
		end
	elseif inst:IsA("PointLight") then
		inst.Color = edge
	end
end

-------------------------------------------------------------------------------- Aufbau
function AttackFx.new(arena: any): any
	local self = setmetatable({}, AttackFx)
	self.arena = arena
	self.runs = {} :: { [number]: any }
	self.destroyed = false
	return self
end

--- Lauf eines Angreifers (eine Bubble-Attacke oder ein Normalangriff samt Effekten).
function AttackFx:_run(ref: number): any
	local run = self.runs[ref]
	if run == nil or not run.alive then
		run = { alive = true, items = {}, stops = {} }
		self.runs[ref] = run
	end
	return run
end

--- Stoppt alle Effekte eines Angreifers sofort (K.O., Abbruch, Verlassen).
function AttackFx:cancel(ref: number)
	local run = self.runs[ref]
	if run == nil then
		return
	end
	self.runs[ref] = nil
	run.alive = false
	for stop in table.clone(run.stops) do
		stop()
	end
	for _, inst in run.items do
		if inst.Parent ~= nil then
			inst:Destroy()
		end
	end
	table.clear(run.items)
	table.clear(run.stops)
end

function AttackFx:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	for ref in self.runs do
		self:cancel(ref)
	end
	if not self.arena.spectator then
		Blocks.clearScreen()
	end
end

--[[
	Kontext für die Bausteine. extra = { scale, rec, tier, target (Akteur), flags }.
]]
function AttackFx:_ctx(ref: number, actor: any, target: any?, rec: any, tier: number, scaleK: number, run: any): any
	local arena = self.arena
	local q = AttackFx.quality()
	if arena.spectator or arena.lowQuality then
		q = math.max(q - 1, 0)
	end
	local A = attacks()
	local size: Vector3 = actor.size
	local lastTarget = if target then centerOf(target) else actor.root.Position + actor.root.CFrame.LookVector * 10
	local lastGround = if target then target.root.Position else lastTarget - V3(0, size.Y * 0.45, 0)
	local tgtSize: Vector3 = if target then target.size else size
	local base = math.clamp(size.Y / 6, 0.6, 3.2)
	local ctx: any = {
		folder = arena.folder,
		q = q,
		s = base * (tonumber(rec and rec.scale) or 1) * (TIER_SCALE[tier] or 1) * scaleK,
		c1 = if A then A.color(rec and rec.color or "white") else Color3.new(1, 1, 1),
		c2 = if A then A.color(rec and (rec.color2 or rec.color) or "white") else Color3.new(1, 1, 1),
		tier = tier,
		screen = not arena.spectator,
		height = size.Y,
		reach = math.max(size.X, size.Z) * 0.5,
		tgtHeight = tgtSize.Y,
		tgtReach = math.max(tgtSize.X, tgtSize.Z) * 0.5,
		dur = 0.5,
		arenaType = arena.arenaType,
	}
	-- 12.12.2026 (Wunsch des Nutzers): Farbvariante überschreibt die Angriffsfarben
	local variant = variantOf(actor)
	if variant == "Rainbow" then
		local hue = (os.clock() * 0.35) % 1
		ctx.c1 = Color3.fromHSV(hue, 0.85, 1)
		ctx.c2 = Color3.fromHSV((hue + 0.35) % 1, 0.85, 1)
	elseif variant then
		local pal = VARIANT_COLORS[variant]
		ctx.c1, ctx.c2 = pal[1], pal[2]
	end
	ctx.variant = variant
	local srcWhere = rec and rec.source
	local lastSrc = sourcePoint(actor, srcWhere)
	ctx.src = function(): Vector3
		if actor.model.Parent ~= nil then
			lastSrc = sourcePoint(actor, srcWhere)
		end
		return lastSrc
	end
	ctx.tgt = function(): Vector3
		if target and target.model.Parent ~= nil then
			lastTarget = centerOf(target)
		end
		return lastTarget
	end
	ctx.ground = function(): Vector3
		if target and target.model.Parent ~= nil then
			lastGround = target.root.Position
		end
		return lastGround
	end
	ctx.home = function(): Vector3
		return actor.root.Position
	end
	local d = lastTarget - actor.root.Position
	d = V3(d.X, 0, d.Z)
	ctx.dir = if d.Magnitude > 1e-3 then d.Unit else actor.root.CFrame.LookVector
	ctx.n = function(k: number): number
		return math.max(1, math.floor(k * (COUNT[q] or 1) + 0.5))
	end
	ctx.alive = function(): boolean
		return run.alive and not self.destroyed
	end
	ctx.add = function(inst: Instance)
		if variant ~= nil and VARIANT_COLORS[variant] and VARIANT_COLORS[variant][3] then
			-- 12.12.2026 (Wunsch des Nutzers): Shadow-Angriffe dunkel (auch später angehängte Beams/Partikel)
			local edge = ctx.c2
			task.defer(function()
				if inst.Parent ~= nil then
					shadowize(inst, edge)
					for _, d in inst:GetDescendants() do
						shadowize(d, edge)
					end
				end
			end)
			inst.DescendantAdded:Connect(function(d: Instance)
				task.defer(shadowize, d, edge)
			end)
		end
		table.insert(run.items, inst)
		if #run.items > 300 then
			-- lange Kämpfe: schon entfernte Objekte vergessen
			local keep = {}
			for _, it in run.items do
				if it.Parent ~= nil then
					table.insert(keep, it)
				end
			end
			run.items = keep
		end
	end
	-- 19.12.2026: Aufräumen für Gebilde aus wiederverwendeten Teilen (AttackForge)
	ctx.actorModel = actor.model
	ctx.onStop = function(fn: () -> ())
		run.stops[fn] = true
	end
	ctx.offStop = function(fn: () -> ())
		run.stops[fn] = nil
	end
	ctx.later = function(seconds: number, fn: () -> ())
		Clock.delay(seconds, function()
			if run.alive and not self.destroyed then
				local ok, err = pcall(fn)
				if not ok then
					warn(`[AttackFx] {tostring(err)}`)
				end
			end
		end)
	end
	ctx.step = function(fn: (number, number) -> boolean)
		local t = 0
		local stop: (() -> ())? = nil
		local function finish()
			if stop then
				stop()
				run.stops[stop] = nil
			end
		end
		stop = Clock.listen(function(dt: number)
			if not run.alive or self.destroyed then
				finish()
				return
			end
			t += dt
			local ok, keep = pcall(fn, dt, t)
			if not ok or not keep then
				finish()
				if not ok then
					warn(`[AttackFx] {tostring(keep)}`)
				end
			end
		end)
		run.stops[stop :: any] = true
	end
	return ctx
end

--- Baustein-Liste "name" / "name:arg" -> { { name, arg }, … } in einer Phase.
local function parse(list: any, group: string?): { { string } }
	local out = {}
	if type(list) ~= "table" then
		return out
	end
	for _, entry in list do
		if type(entry) == "string" then
			local name, arg = string.match(entry, "^([%w_]+):?(.*)$")
			if name and Blocks[name] and (group == nil or Blocks.GROUP[name] == group) then
				table.insert(out, { name, if arg ~= "" then arg else nil } :: any)
			end
		end
	end
	return out
end
AttackFx.parse = parse

local function play(ctx: any, entry: { any })
	local fn = Blocks[entry[1]]
	if type(fn) == "function" then
		AttackFx.stats.blocks += 1
		local ok, err = pcall(fn, ctx, entry[2])
		if not ok then
			warn(`[AttackFx] Baustein {tostring(entry[1])}: {tostring(err)}`)
		end
	end
end

local function hasFlag(flags: number?, flag: number): boolean
	return type(flags) == "number" and bit32.band(flags, flag) ~= 0
end

local FLAG_CRIT, FLAG_BLOCKED, FLAG_DODGED = 1, 2, 4

-------------------------------------------------------------------------------- Info zum Dino einer Einheit
function AttackFx:_info(ref: number): (any?, any, number, boolean)
	local actor = self.arena.actors[ref]
	if actor == nil then
		return nil, {}, 1, false
	end
	local id = actor.model:GetAttribute("DinoId")
	local isBoss = actor.isBoss == true
	local A = attacks()
	local rec = if A then A.get(id) else {}
	local tier = if A then A.fxTier(id, isBoss) else 1
	return actor, rec, tier, isBoss
end

--- Signatur-Angriff eines Akteurs (nil bei Aureon und allem ohne Eintrag).
function AttackFx.signatureOf(actor: any): any
	local id = actor and actor.model:GetAttribute("DinoId")
	if id == "Aureon" then
		return nil
	end
	local A = attacks()
	return if A and type(A.signature) == "function" then A.signature(id) else nil
end

--- Super in den Effekten eigens zeigen? Nein, solange Attacks.SUPER_WIE_SPEZIAL gilt (20.12.2026, Wunsch des Nutzers).
local function superLook(isSuper: boolean): boolean
	local A = attacks()
	return isSuper and not (A and A.SUPER_WIE_SPEZIAL)
end

--- Spannung beim Ausholen: anschwellendes Beben der Kamera (nur eigene Arena, ab Stufe 3 oder Super).
function AttackFx:_tension(impactIn: number, isSuper: boolean, tier: number, run: any)
	if self.arena.spectator or impactIn < 0.5 or not (isSuper or tier >= 3) then
		return
	end
	local span = math.min(impactIn, if isSuper then 1.2 else 0.7)
	local steps = math.floor(span / 0.14)
	for i = 1, steps do
		Clock.delay(impactIn - span + (i - 1) * 0.14, function()
			if run.alive and not self.destroyed then
				pcall(self.arena.shake, self.arena, (if isSuper then 0.2 else 0.09) * (i / steps) ^ 1.5, 0.16)
			end
		end)
	end
end

--- Einschlag-Bausteine mit Treffer-Art (Krit, Block, Ausweichen) spielen.
function AttackFx:_impact(ctx: any, list: { { any } }, flags: number?)
	if hasFlag(flags, FLAG_DODGED) then
		-- ins Leere: Luftzug neben dem Ziel, kein Einschlag
		local side = ctx.dir:Cross(Vector3.yAxis) * ctx.tgtReach * 1.1
		local miss = ctx.tgt() + side
		ctx.tgt = function()
			return miss
		end
		ctx.ground = function()
			return miss - V3(0, ctx.tgtHeight * 0.45, 0)
		end
		ctx.s *= 0.8
		play(ctx, { "whiff" })
		return
	end
	if hasFlag(flags, FLAG_BLOCKED) then
		ctx.s *= 0.5
		play(ctx, { "deflect" })
	end
	for _, entry in list do
		play(ctx, entry)
	end
	if hasFlag(flags, FLAG_CRIT) then
		ctx.s *= 1.35
		play(ctx, { "crit" })
	end
end

--- Rückstoss des Ziels nach Wucht (fehlt Arena:recoil, bleibt es bei der normalen Hit-Bewegung).
function AttackFx:_recoil(targetRef: number, power: number)
	local arena = self.arena
	if type(arena.recoil) == "function" then
		pcall(arena.recoil, arena, targetRef, power)
	end
end

--- Hit-Stop am Einschlag: Angreifer und Ziel halten `frames` Bilder (1/60 s) an.
function AttackFx:_hitStop(actor: any, target: any?, frames: number)
	if not AttackFx.hitStop or frames <= 0 then
		return
	end
	AttackFx.stats.holds += 1
	local seconds = frames / 60
	hold(actor, seconds)
	if target ~= nil then
		hold(target, seconds)
	end
end

-------------------------------------------------------------------------------- Normalangriff
--[[
	Am Marker `index` (1 = Impact, 2 = Impact2 …) eines Normalangriffs: kleine Effekte aus rec.normal.fx am Ziel,
	ab Stufe 3 Licht und Wackeln, ab 4 kleiner Ring, 5 Stern. Letzter Marker voll, frühere etwas kleiner.
]]
function AttackFx:normalHit(ref: number, targetRef: number, index: number, flags: number?, last: boolean?)
	if self.destroyed then
		return
	end
	local actor, rec, tier = self:_info(ref)
	if actor == nil then
		return
	end
	local target = self.arena.actors[targetRef]
	local part = rec.normal or {}
	local run = self:_run(ref)
	local ctx = self:_ctx(ref, actor, target, part, tier, if last == false then 0.75 else 1, run)
	if part.color == nil and rec.bubble and ctx.variant == nil then
		-- 19.12.2026: Normalangriff in den Farben der Art (vorher weiss, wenn das Rezept keine Farbe nennt)
		local A = attacks()
		if A then
			ctx.c1 = A.color(rec.bubble.color or "white")
			ctx.c2 = A.color(rec.bubble.color2 or rec.bubble.color or "white")
		end
	end
	local list = parse(part.fx, nil)
	if #list == 0 then
		list = { { "thud" } :: any }
	end
	local sig = AttackFx.signatureOf(actor)
	if sig and not hasFlag(flags, FLAG_DODGED) then
		-- 3D-Fassung des eigenen Angriffs; von den alten Bausteinen bleibt nur der erste als Schimmer
		list = { list[1] }
		Impacts.small(ctx, sig, (if last == false then 0.78 else 1) * (if hasFlag(flags, FLAG_BLOCKED) then 0.6 else 1))
	end
	if tier >= 3 then
		table.insert(list, { "light" } :: any)
	end
	if tier >= 4 and last ~= false then
		table.insert(list, { "ring" } :: any)
	end
	if tier >= 5 and last ~= false then
		table.insert(list, { "star" } :: any)
	end
	if actor.model:GetAttribute("DinoId") == "Aureon" and not hasFlag(flags, FLAG_DODGED) then
		Sun.strike(ctx, actor, index)
		list = {}
	end
	-- 18.12.2026: Runenpanzer zieht beim ersten Treffer Runen (SpecialFx.normal); andere Limited ohne Zusatz
	if index == 1 and target and actor.model:GetAttribute("DinoId") == "Runenpanzer" and not hasFlag(flags, FLAG_DODGED) then
		local Sfx = specialFx()
		if Sfx then
			pcall(Sfx.normal, Blocks.Kit, Sfx.ctx(Blocks.Kit, self.arena.folder, 1), "Runenpanzer", actor.model, target.model, 0)
		end
	end
	self:_impact(ctx, list, flags)
	if not hasFlag(flags, FLAG_DODGED) and last ~= false then
		-- Hit-Stop nur, wo es Gewicht braucht: Krit 3 Bilder, Stufe 5 zwei
		if hasFlag(flags, FLAG_CRIT) and not hasFlag(flags, FLAG_BLOCKED) then
			self:_hitStop(actor, target, 3)
		elseif tier >= 5 then
			self:_hitStop(actor, target, 2)
		end
	end
	if not hasFlag(flags, FLAG_DODGED) then
		local power = (0.5 + 0.15 * tier + (if hasFlag(flags, FLAG_CRIT) then 0.6 else 0)) * (if last == false then 0.6 else 1)
		self:_recoil(targetRef, if hasFlag(flags, FLAG_BLOCKED) then power * 0.4 else power)
	end
	if tier >= 3 and not hasFlag(flags, FLAG_DODGED) then
		pcall(self.arena.shake, self.arena, 0.12 + 0.08 * tier, 0.2)
	end
end

-------------------------------------------------------------------------------- Bubble-Attacke / Super
--[[
	Beim Ausholen: Aufladen und Flug planen. impactIn = Sekunden bis zum Einschlag (Marker "Impact").
	targetsFn() -> Akteure der Ziele (für den Flug zum ersten Ziel).
]]
function AttackFx:bubbleStart(ref: number, targetsFn: () -> { any }, impactIn: number, isSuper: boolean)
	if self.destroyed then
		return
	end
	isSuper = superLook(isSuper)
	self:cancel(ref)
	local actor, rec, tier = self:_info(ref)
	if actor == nil then
		return
	end
	local part = (if isSuper then rec.super or rec.bubble else rec.bubble) or {}
	local run = self:_run(ref)
	run.part = part
	run.tier = tier
	run.isSuper = isSuper
	run.impactAt = Clock.now() + impactIn
	local targets = targetsFn()
	local first = targets[1]
	if first and actor.model:GetAttribute("DinoId") == "Aureon" then
		local ctx = self:_ctx(ref, actor, first, part, tier, 1, run)
		Sun.cast(ctx, actor, impactIn, isSuper)
		return
	end
	-- 18.12.2026: Limited-Dinos: eigener Angriff aus SpecialFx, Einschlag (SpecialFx.IMPACT) auf impactIn gelegt
	local limitedId = actor.model:GetAttribute("DinoId")
	if first and LIMITED_FX[limitedId] then
		local Sfx = specialFx()
		if Sfx then
			local arenaFolder = self.arena.folder
			local wait = math.max(0, impactIn - ((Sfx.IMPACT or {})[limitedId] or impactIn))
			Clock.delay(wait, function()
				if self.destroyed or arenaFolder.Parent == nil or actor.model.Parent == nil or first.model.Parent == nil then
					return
				end
				local ok, err = pcall(Sfx.attack, Blocks.Kit, Sfx.ctx(Blocks.Kit, arenaFolder, 1), limitedId, actor.model, first.model)
				if not ok then
					warn("[AttackFx] Limited-Angriff " .. tostring(limitedId) .. ": " .. tostring(err))
				end
			end)
			return
		end
	end
	-- 19.12.2026: Signatur-Szenen je Ziel (höchstens zwei; weitere Ziele in einfacherer Fassung)
	local sig = AttackFx.signatureOf(actor)
	if sig then
		for i = 1, math.min(#targets, 2) do
			local ctx = self:_ctx(ref, actor, targets[i], part, tier, if isSuper then 1.15 else 1, run)
			ctx.dur = math.max(impactIn, 0.08)
			if i > 1 then
				ctx.q = math.max(ctx.q - 1, 0)
			end
			Impacts.cast(ctx, sig, isSuper and i == 1)
		end
		self:_tension(impactIn, isSuper, tier, run)
	end
	local charge = parse(part.fx, "charge")
	if #charge == 0 and tier >= 4 then
		charge = { { "aura" } :: any }
	end
	if tier >= 5 and #charge < 2 then
		table.insert(charge, { "suck" } :: any)
	end
	local travel = parse(part.fx, "travel")
	if sig then
		-- die alten Glüh-Bausteine nur noch als leiser Unterton an der Quelle
		travel = {}
		while #charge > 1 do
			table.remove(charge)
		end
	end
	local longest = 0
	for _, e in travel do
		longest = math.max(longest, Blocks.TRAVEL_TIME[e[1]] or 0.3)
	end
	local chargeDur = math.max(impactIn - longest - 0.03, 0.15)
	for _, e in charge do
		local ctx = self:_ctx(ref, actor, first, part, tier, if isSuper then 1.15 else 1, run)
		ctx.dur = chargeDur
		play(ctx, e)
	end
	for _, e in travel do
		local tt = math.min(Blocks.TRAVEL_TIME[e[1]] or 0.3, impactIn)
		local function launch()
			-- je Ziel ein Flug (Boss-Raid: mehrere Ziele), höchstens drei
			local list = targetsFn()
			if #list == 0 then
				list = { first }
			end
			for i = 1, math.min(#list, 3) do
				local tgt = list[i]
				local ctx = self:_ctx(ref, actor, tgt, part, tier, if isSuper then 1.15 else 1, run)
				ctx.dur = tt
				play(ctx, e)
			end
		end
		local startIn = impactIn - tt
		if startIn <= 0.01 then
			launch()
		else
			Clock.delay(startIn, function()
				if run.alive and not self.destroyed then
					launch()
				end
			end)
		end
	end
end

--[[
	Am Marker `index` der Bubble-Attacke für ein Ziel: Einschlag-Bausteine (erster Marker voll, weitere kleiner),
	Stufen-Extras, Nachglühen, Kamera-Wackeln.
]]
function AttackFx:bubbleHit(ref: number, targetRef: number, index: number, flags: number?, isSuper: boolean)
	if self.destroyed then
		return
	end
	isSuper = superLook(isSuper)
	local actor, rec, tier = self:_info(ref)
	if actor == nil then
		return
	end
	local target = self.arena.actors[targetRef]
	local run = self:_run(ref)
	local part = run.part or ((if isSuper then rec.super or rec.bubble else rec.bubble) or {})
	local main = index <= 1
	local ctx = self:_ctx(ref, actor, target, part, tier, (if isSuper then 1.15 else 1) * (if main then 1 else 0.7), run)
	local impact = parse(part.fx, "impact")
	if self.arena.arenaType == "Wasser" then
		for _, e in impact do
			if e[1] == "dust" then
				e[1] = "splash"
			end
		end
	end
	local sig = AttackFx.signatureOf(actor)
	if sig and not hasFlag(flags, FLAG_DODGED) then
		impact = { impact[1] }
		local hitCtx = if hasFlag(flags, FLAG_BLOCKED) then self:_ctx(ref, actor, target, part, tier, 0.55, run) else ctx
		if main then
			Impacts.hit(hitCtx, sig, isSuper)
		else
			Impacts.small(hitCtx, sig, 1.15)
		end
	end
	if not main then
		impact = { impact[1] or { "star" } :: any, { "spark" } :: any }
	else
		if tier >= 3 then
			table.insert(impact, { "light" } :: any)
		end
		if tier >= 4 then
			table.insert(impact, { "flash" } :: any)
			table.insert(impact, { "bigRing" } :: any)
		end
		if tier >= 5 then
			local hasFrame = false
			for _, e in impact do
				if e[1] == "frame" then
					hasFrame = true
				end
			end
			if not hasFrame then
				table.insert(impact, 1, { "frame" } :: any)
			end
		end
	end
	local solar = actor.model:GetAttribute("DinoId") == "Aureon"
	if solar then
		if main and not hasFlag(flags, FLAG_DODGED) then
			Sun.impact(ctx, actor, isSuper, hasFlag(flags, FLAG_BLOCKED))
		end
		impact = {}
	end
	self:_impact(ctx, impact, flags)
	if not hasFlag(flags, FLAG_DODGED) then
		local power = if main then (1 + 0.25 * tier) * (if isSuper then 1.3 else 1) + (if hasFlag(flags, FLAG_CRIT) then 0.5 else 0) else 0.6
		self:_recoil(targetRef, if hasFlag(flags, FLAG_BLOCKED) then power * 0.4 else power)
	end
	if main then
		local after = parse(part.fx, "after")
		if tier >= 4 then
			table.insert(after, { "sparkles" } :: any)
		end
		if tier >= 5 then
			table.insert(after, { "rainbow" } :: any)
		end
		-- 12.12.2026 (Wunsch des Nutzers): Extra-Nachglühen je Farbvariante
		if ctx.variant == "Rainbow" and tier < 5 then
			table.insert(after, { "rainbow" } :: any)
		elseif ctx.variant == "Shadow" then
			table.insert(after, { "mist" } :: any)
			table.insert(after, { "smoke" } :: any)
		elseif ctx.variant ~= nil and tier < 4 then
			table.insert(after, { "sparkles" } :: any)
		end
		if ctx.variant == "Galaxy" or ctx.variant == "Neon" then
			table.insert(after, { "star" } :: any)
		end
		if solar then table.clear(after) end
		ctx.later(0.1, function()
			for _, e in after do
				play(ctx, e)
			end
		end)
		if not hasFlag(flags, FLAG_DODGED) and not hasFlag(flags, FLAG_BLOCKED) then
			-- Hit-Stop: Super und Krit 4 Bilder, Stufe 4–5 drei, sonst keiner
			local frames = if isSuper or hasFlag(flags, FLAG_CRIT) then 4 elseif tier >= 4 then 3 else 0
			self:_hitStop(actor, target, frames)
		end
		pcall(self.arena.shake, self.arena, 0.3 + 0.18 * tier * (if isSuper then 1.3 else 1), 0.35 + 0.05 * tier)
	end
end

return AttackFx
