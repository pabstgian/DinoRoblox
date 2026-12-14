--!strict
--[[
	BattleUIController/AttackLab.luau – Angriffs-Labor, NUR in Roblox Studio (Angriffsanimationen 11.12.2026).

	Knopf "Angriffe" unten links (nur Studio; während eines Kampfes gesperrt). Das Labor baut eine Test-Arena mit
	der echten Arena-Klasse: links der gewählte Dino (und auf Wunsch ein Vergleichs-Dino daneben), rechts ein Ziel.
	Normalangriff / Bubble / Super laufen über denselben Weg wie im Kampf (Strikes -> Arena:playAttack -> AttackFx),
	mit nachgestellten Server-Ereignissen (Hit, ComboStart + Pattern, Special).

	Liste: alle Arten und Hybride mit Seltenheit, Stufe (S1–S5, H = Hybrid) und Status. Status:
	  ok          Modell gebaut, alle drei Angriffe ohne Fehler, Marker-Zahl = Treffer, Einschlag pünktlich
	  !  …        Befund (z. B. "kein Modell", "Marker 2/3", "Einschlag 0.21 s zu früh", Fehlertext)
	Optionen: Treffer-Art (normal, Krit, Blockiert, Ausgewichen), Arena-Typ, Effekt-Qualität, als Boss.
	"Alle prüfen": Schnellprüfung aller Einträge ohne Warten (Animations.simulate) + jeder Effekt-Baustein einmal.

	Aus der Studio-Befehlszeile (Client): require(...AttackLab).checkAll() / .checkBlocks() liefern einen Bericht.
]]

local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Util = require(script.Parent:WaitForChild("Util") :: ModuleScript)

local AttackLab = {}

local HK_NORMAL, HK_SPECIAL, HK_SUPER = 1, 2, 3
local FLAGS = { { "normal", 0 }, { "Krit", 1 }, { "Blockiert", 2 }, { "Ausgewichen", 4 } }
local ARENAS = { "Land", "Wasser", "Luft" }
local QUALITY = { { "Auto", nil }, { "Q0", 0 }, { "Q1", 1 }, { "Q2", 2 } } :: { { any } }
local BUBBLE_IMPACT = 1.6 -- Sekunden Ausholen der Bubble-Attacke im Labor

local REF_A, REF_TARGET, REF_B = 1, 2, 3

local mounted = false
local gui: ScreenGui? = nil
local hidden: { ScreenGui } = {}

--- Andere Oberflächen ausblenden, solange das Labor offen ist (und danach wiederherstellen).
local function hideHud(on: boolean)
	if on then
		for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "AttackFxScreen" and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	else
		for _, g in hidden do
			if g.Parent ~= nil then
				g.Enabled = true
			end
		end
		table.clear(hidden)
	end
end
local status: { [string]: string } = {}

local function lazy(name: string): any
	local ok, m = pcall(function()
		return require(script.Parent:WaitForChild(name, 5) :: ModuleScript)
	end)
	return if ok then m else nil
end

local function anim(): any
	local ok, m = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Animations") :: ModuleScript)
	end)
	return if ok then m else nil
end

local function attacks(): any
	local A = anim()
	local ok, m = pcall(function()
		return require(game:GetService("ReplicatedStorage").Shared.Animations:WaitForChild("Attacks") :: ModuleScript)
	end)
	return if ok and A then m else nil
end

local function rulesNow(): number
	local ok, t = pcall(function()
		return Util.loadShared("Battle").Rules.now()
	end)
	return if ok and type(t) == "number" then t else Workspace:GetServerTimeNow()
end

local function superWindup(): number
	local ok, t = pcall(function()
		return Util.Config.Battle.super.windupSeconds
	end)
	return if ok and type(t) == "number" then t else 1.2
end

--------------------------------------------------------------------------------------------- Schnellprüfung
--[[
	Prüft einen Eintrag: Modell bauen, Attack / Special / Super durchrechnen. Rückgabe Statustext ("ok" oder Befund).
]]
function AttackLab.checkOne(id: string): string
	local A = attacks()
	local Anims = anim()
	if A == nil or Anims == nil or type(Anims.simulate) ~= "function" then
		return "! Animations/Attacks fehlen"
	end
	local DinoBuilder = Util.loadShared("Modules", "DinoBuilder")
	local ok, built = pcall(DinoBuilder.build, id, { variant = "None", scale = 1, animated = true, anchored = true, nameplate = false })
	if not ok or typeof(built) ~= "Instance" then
		return "! kein Modell: " .. tostring(built)
	end
	local model: Model = built
	local problems = {}
	for _, clip in { "Attack", "Special", "Super" } do
		local part = A.part(id, clip) or {}
		local want = math.clamp(math.floor(tonumber(part.hits) or 1), 1, 4)
		local impactAt = if clip == "Attack" then nil elseif clip == "Super" then superWindup() else BUBBLE_IMPACT
		local res = Anims.simulate(model, clip, { impactTime = impactAt }, 1 / 60)
		if not res.ok then
			table.insert(problems, clip .. ": " .. tostring(res.err))
			continue
		end
		local hits = {}
		for _, m in res.markers do
			if string.sub(m.name, 1, 6) == "Impact" then
				table.insert(hits, m)
			end
		end
		if A.has(id) and #hits ~= want then
			table.insert(problems, `{clip} Marker {#hits}/{want}`)
		end
		if impactAt and hits[1] and math.abs(hits[1].t - impactAt) > 0.05 then
			table.insert(problems, string.format("%s Einschlag %.2f statt %.2f s", clip, hits[1].t, impactAt))
		end
		if #hits == 0 then
			table.insert(problems, clip .. " ohne Impact")
		end
	end
	if not A.has(id) then
		table.insert(problems, "kein Rezept")
	end
	model:Destroy()
	return if #problems == 0 then "ok" else "! " .. table.concat(problems, "; ")
end

--- Alle Einträge prüfen. Rückgabe { total, ok, findings = { [id] = text } }.
function AttackLab.checkAll(onProgress: ((number, number, string, string) -> ())?): { [string]: any }
	local A = attacks()
	local report = { total = 0, ok = 0, findings = {} :: { [string]: string } }
	if A == nil then
		report.findings["*"] = "Attacks fehlt"
		return report
	end
	local ids = A.ids()
	for i, id in ids do
		local text = AttackLab.checkOne(id)
		status[id] = text
		report.total += 1
		if text == "ok" then
			report.ok += 1
		else
			report.findings[id] = text
		end
		if onProgress then
			pcall(onProgress, i, #ids, id, text)
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
	return report
end

--------------------------------------------------------------------------------------------- Test-Arena
local lab: any = nil -- { arena, state, strikeState, arenaType, ids = {a, b, target}, boss, flag }

local function closeArena()
	if lab and lab.arena then
		local Strikes = lazy("Strikes")
		if Strikes then
			pcall(Strikes.flushAll, lab)
		end
		pcall(lab.arena.destroy, lab.arena)
		lab.arena = nil
	end
end

local function unitsFor(): { any }
	local units = { { ref = REF_A, side = 1, slot = 1, isYou = true } }
	if lab.ids.b then
		table.insert(units, { ref = REF_B, side = 1, slot = 2, isYou = false })
	end
	table.insert(units, { ref = REF_TARGET, side = 2, slot = 1, isYou = false })
	return units
end

local function dinoEntry(id: string, boss: boolean): any
	local A = attacks()
	return {
		id = id,
		variant = "None",
		level = 30,
		rarity = if A then A.rarity(id) else nil,
		boss = if boss then {} else nil,
	}
end

local function rebuild()
	local Arena = lazy("Arena")
	if Arena == nil or lab == nil then
		return
	end
	closeArena()
	local ok, arena = pcall(Arena.new, { arenaType = lab.arenaType, yourSide = 1, yourRef = nil, lowQuality = false })
	if not ok then
		warn("[AttackLab] Arena: " .. tostring(arena))
		return
	end
	lab.arena = arena
	lab.strikeState = nil
	local units = unitsFor()
	arena:setUnits(units)
	lab.state = { units = {}, order = {} }
	for _, u in units do
		local unit = { ref = u.ref, side = u.side, onField = true, defeated = false }
		lab.state.units[u.ref] = unit
		table.insert(lab.state.order, unit)
	end
	arena:spawn(REF_A, 1, dinoEntry(lab.ids.a, lab.boss), 1)
	if lab.ids.b then
		arena:spawn(REF_B, 1, dinoEntry(lab.ids.b, lab.boss), 1)
	end
	arena:spawn(REF_TARGET, 2, dinoEntry(lab.ids.target, false), 1)
end

--- Spielt einen Angriff ("Attack", "Special", "Super") mit allen Angreifern im Labor. report(text) bekommt Zeiten.
local function playAction(clip: string, report: (string) -> ())
	local Strikes = lazy("Strikes")
	if lab == nil or lab.arena == nil or Strikes == nil then
		return
	end
	local arena = lab.arena
	local flags = lab.flag
	local dodged = bit32.band(flags, 4) ~= 0
	local started = os.clock()
	local attackers = { REF_A }
	if lab.ids.b then
		table.insert(attackers, REF_B)
	end
	for _, ref in attackers do
		local function show()
			if not dodged then
				pcall(arena.play, arena, REF_TARGET, "Hit")
			end
			report(string.format("%s: Treffer nach %.2f s", if ref == REF_A then lab.ids.a else lab.ids.b, os.clock() - started))
		end
		if clip == "Attack" then
			Strikes.onHit(lab, ref, REF_TARGET, HK_NORMAL, flags, show)
		else
			local isSuper = clip == "Super"
			local impactIn = if isSuper then superWindup() else BUBBLE_IMPACT
			local impactAt = rulesNow() + impactIn
			if isSuper then
				Strikes.onComboStart(lab, ref, true, impactAt)
			else
				-- wie im Kampf: ComboStart ohne Zeit, gleich danach Pattern/BlockWarning mit der Einschlag-Zeit
				Strikes.onComboStart(lab, ref, false, 0)
				Strikes.setImpact(lab, ref, impactAt)
			end
			task.delay(impactIn, function()
				if lab == nil or lab.arena ~= arena then
					return
				end
				Strikes.onSpecial(lab, ref, isSuper, function()
					pcall(arena.impact, arena, REF_TARGET, Color3.fromRGB(255, 220, 140), if isSuper then 1.4 else 1)
				end)
				Strikes.onHit(lab, ref, REF_TARGET, if isSuper then HK_SUPER else HK_SPECIAL, flags, show)
			end)
		end
	end
end

--- Jeden Effekt-Baustein einmal in der Labor-Arena spielen (Qualität 2 und 0). Rückgabe { ran, errors = { … } }.
function AttackLab.checkBlocks(): { [string]: any }
	local out = { ran = 0, errors = {} :: { string } }
	local Fx = lazy("AttackFx")
	local Blocks = lazy("AttackFxBlocks")
	if lab == nil or lab.arena == nil or Fx == nil or Blocks == nil then
		table.insert(out.errors, "Labor nicht offen oder Module fehlen")
		return out
	end
	local arena = lab.arena
	local fx = arena.fx
	local actor, target = arena.actors[REF_A], arena.actors[REF_TARGET]
	if fx == nil or actor == nil or target == nil then
		table.insert(out.errors, "keine Akteure / kein arena.fx")
		return out
	end
	local args = { missiles = "4", blades = "3", slash = "3", sparks = "3", beam = "energy", breath = "fire" }
	local names = {}
	for name in Blocks.GROUP do
		table.insert(names, name)
	end
	table.sort(names)
	local conn = LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
			if string.find(msg, "AttackFx", 1, true) then
				table.insert(out.errors, msg)
			end
		end
	end)
	for _, q in { 2, 0 } do
		Fx.forceQuality = q
		for _, name in names do
			local run = fx:_run(REF_A)
			local ctx = fx:_ctx(REF_A, actor, target, { color = "fire", color2 = "gold", source = "mouth" }, 5, 1, run)
			ctx.dur = 0.4
			local ok, err = pcall(Blocks[name], ctx, args[name])
			out.ran += 1
			if not ok then
				table.insert(out.errors, `{name} (Q{q}): {tostring(err)}`)
			end
			task.wait(0.12)
		end
		task.wait(0.8)
		fx:cancel(REF_A)
	end
	Fx.forceQuality = nil
	conn:Disconnect()
	return out
end

--------------------------------------------------------------------------------------------- Oberfläche
local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	return inst
end

local function corner(r: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function button(text: string, size: UDim2, onClick: () -> ()): TextButton
	local b: TextButton = make("TextButton", {
		Size = size,
		BackgroundColor3 = Color3.fromRGB(52, 58, 72),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		Text = text,
		AutoButtonColor = true,
	}, { corner(6) })
	b.Activated:Connect(onClick)
	return b
end

local function buildGui()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screen: ScreenGui = make("ScreenGui", {
		Name = "AttackLab",
		ResetOnSpawn = false,
		DisplayOrder = 12,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui = screen

	local panel: Frame = make("Frame", {
		Name = "Panel",
		Visible = false,
		Position = UDim2.new(0, 12, 0, 60),
		Size = UDim2.new(0, 380, 1, -120),
		BackgroundColor3 = Color3.fromRGB(24, 27, 34),
		BackgroundTransparency = 0.08,
		Parent = screen,
	}, { corner(10), make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })

	local layout = make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	layout.Parent = panel

	make("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Text = "Angriffs-Labor (nur Studio)",
		TextColor3 = Color3.fromRGB(255, 214, 120),
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})

	local search: TextBox = make("TextBox", {
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = Color3.fromRGB(38, 42, 52),
		TextColor3 = Color3.new(1, 1, 1),
		PlaceholderText = "Suchen …",
		Text = "",
		Font = Enum.Font.Gotham,
		TextSize = 14,
		ClearTextOnFocus = false,
		Parent = panel,
	}, { corner(6) })

	local function row(order: number): Frame
		return make("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			Parent = panel,
		}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
	end

	local info: TextLabel = make("TextLabel", {
		LayoutOrder = 7,
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundTransparency = 1,
		Text = "Dino wählen.",
		TextColor3 = Color3.fromRGB(210, 215, 225),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	local function say(text: string)
		info.Text = text
	end

	local r1 = row(3)
	local selected: string? = nil
	local function needLab(): boolean
		if lab == nil or lab.arena == nil then
			say("Erst einen Dino in der Liste wählen.")
			return false
		end
		return true
	end
	local lines = {}
	local function report(text: string)
		table.insert(lines, text)
		while #lines > 3 do
			table.remove(lines, 1)
		end
		say(table.concat(lines, "\n"))
	end
	for _, entry in { { "Normal", "Attack" }, { "Bubble", "Special" }, { "Super", "Super" } } do
		button(entry[1], UDim2.new(1 / 3, -4, 1, 0), function()
			if needLab() then
				table.clear(lines)
				playAction(entry[2], report)
			end
		end).Parent = r1
	end

	local flagIndex, arenaIndex, qualityIndex = 1, 1, 1
	local r2 = row(4)
	local flagBtn, arenaBtn, qualityBtn, bossBtn
	flagBtn = button("Treffer: normal", UDim2.new(0.32, -4, 1, 0), function()
		flagIndex = flagIndex % #FLAGS + 1
		flagBtn.Text = "Treffer: " .. FLAGS[flagIndex][1]
		if lab then
			lab.flag = FLAGS[flagIndex][2]
		end
	end)
	flagBtn.Parent = r2
	arenaBtn = button("Arena: Land", UDim2.new(0.26, -4, 1, 0), function()
		arenaIndex = arenaIndex % #ARENAS + 1
		arenaBtn.Text = "Arena: " .. ARENAS[arenaIndex]
		if lab then
			lab.arenaType = ARENAS[arenaIndex]
			rebuild()
		end
	end)
	arenaBtn.Parent = r2
	qualityBtn = button("Effekte: Auto", UDim2.new(0.24, -4, 1, 0), function()
		qualityIndex = qualityIndex % #QUALITY + 1
		qualityBtn.Text = "Effekte: " .. QUALITY[qualityIndex][1]
		local Fx = lazy("AttackFx")
		if Fx then
			Fx.forceQuality = QUALITY[qualityIndex][2]
		end
	end)
	qualityBtn.Parent = r2
	bossBtn = button("Boss: aus", UDim2.new(0.18, 0, 1, 0), function()
		if lab then
			lab.boss = not lab.boss
			bossBtn.Text = if lab.boss then "Boss: an" else "Boss: aus"
			rebuild()
		end
	end)
	bossBtn.Parent = r2

	local r3 = row(5)
	local compareBtn, targetBtn, checkBtn
	compareBtn = button("Vergleich: –", UDim2.new(0.36, -4, 1, 0), function()
		if not needLab() then
			return
		end
		if lab.ids.b == nil and selected and selected ~= lab.ids.a then
			lab.ids.b = selected
		elseif lab.ids.b == nil then
			say("Vergleich: zuerst Dino A wählen, dann einen zweiten in der Liste anklicken und hier drücken.")
			return
		else
			lab.ids.b = nil
		end
		compareBtn.Text = "Vergleich: " .. (lab.ids.b or "–")
		rebuild()
	end)
	compareBtn.Parent = r3
	targetBtn = button("Ziel: Iguanodon", UDim2.new(0.36, -4, 1, 0), function()
		if needLab() and selected then
			lab.ids.target = selected
			targetBtn.Text = "Ziel: " .. selected
			rebuild()
		end
	end)
	targetBtn.Parent = r3

	local list: ScrollingFrame = make("ScrollingFrame", {
		LayoutOrder = 8,
		Size = UDim2.new(1, 0, 1, -250),
		BackgroundColor3 = Color3.fromRGB(30, 33, 41),
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { corner(6), make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
	info.Parent = panel

	local rows: { [string]: TextButton } = {}
	local function label(id: string): string
		local A = attacks()
		local rar = if A then (A.rarity(id) or "?") else "?"
		local tier = if A then A.tier(id, false) else 0
		local hy = if A and A.isHybrid(id) then " H" else ""
		local st = status[id] or "–"
		return string.format("%-20s %-10s S%d%s   %s", id, rar, tier, hy, st)
	end
	local function refreshRow(id: string)
		local b = rows[id]
		if b then
			b.Text = label(id)
			local st = status[id]
			b.TextColor3 = if st == nil then Color3.fromRGB(220, 224, 232)
				elseif st == "ok" then Color3.fromRGB(140, 230, 150)
				else Color3.fromRGB(255, 150, 130)
		end
	end

	local function select(id: string)
		selected = id
		for other, b in rows do
			b.BackgroundColor3 = if other == id then Color3.fromRGB(70, 82, 110) else Color3.fromRGB(38, 42, 52)
		end
		if lab == nil then
			lab = { arenaType = ARENAS[arenaIndex], ids = { a = id, target = "Iguanodon" }, boss = false, flag = FLAGS[flagIndex][2] }
		elseif lab.ids.b ~= nil then
			-- im Vergleich: Klick wählt nur aus (Knopf "Vergleich" übernimmt)
			say(`Ausgewählt: {id}. "Vergleich" ersetzt B, "Ziel" setzt das Ziel.`)
			return
		else
			lab.ids.a = id
		end
		rebuild()
		local A = attacks()
		local rec = if A then A.get(id) else nil
		local text = id
		if rec and rec.bubble then
			text ..= "\nBubble: " .. table.concat(rec.bubble.fx or {}, ", ")
		end
		status[id] = status[id] or AttackLab.checkOne(id)
		refreshRow(id)
		say(text .. "\nStatus: " .. status[id])
	end

	local A = attacks()
	local ids = if A then A.ids() else {}
	for i, id in ids do
		local b: TextButton = make("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1, -8, 0, 22),
			BackgroundColor3 = Color3.fromRGB(38, 42, 52),
			BorderSizePixel = 0,
			Font = Enum.Font.Code,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			Parent = list,
		})
		rows[id] = b
		refreshRow(id)
		b.Activated:Connect(function()
			select(id)
		end)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(search.Text)
		for id, b in rows do
			b.Visible = q == "" or string.find(string.lower(id), q, 1, true) ~= nil
		end
	end)

	checkBtn = button("Alle prüfen", UDim2.new(0.28, 0, 1, 0), function()
		checkBtn.Active = false
		task.spawn(function()
			local rep = AttackLab.checkAll(function(i: number, n: number, id: string, _text: string)
				refreshRow(id)
				if i % 10 == 0 or i == n then
					say(string.format("Prüfe … %d/%d", i, n))
				end
			end)
			local text = string.format("Animationen: %d/%d ok.", rep.ok, rep.total)
			if lab and lab.arena then
				local b = AttackLab.checkBlocks()
				text ..= string.format(" Bausteine: %d gespielt, %d Fehler.", b.ran, #b.errors)
				for _, e in b.errors do
					warn("[AttackLab] " .. e)
				end
			end
			for id, f in rep.findings do
				warn(`[AttackLab] {id}: {f}`)
			end
			say(text)
			checkBtn.Active = true
		end)
	end)
	checkBtn.Parent = r3

	local toggle = button("Angriffe", UDim2.new(0, 96, 0, 30), function()
		local busy = AttackLab.isBusy and AttackLab.isBusy()
		if not panel.Visible and busy then
			say("Während eines Kampfes gesperrt.")
			return
		end
		panel.Visible = not panel.Visible
		screen.DisplayOrder = if panel.Visible then 60 else 12
		hideHud(panel.Visible)
		if not panel.Visible then
			closeArena()
			lab = nil
			local Fx = lazy("AttackFx")
			if Fx then
				Fx.forceQuality = nil
			end
		end
	end)
	-- unten rechts: dort liegt keine HUD
	toggle.Position = UDim2.new(1, -108, 1, -42)
	toggle.BackgroundColor3 = Color3.fromRGB(120, 70, 30)
	toggle.Parent = screen

	screen.Parent = playerGui
end

--[[
	Nur in Studio: Knopf und Labor einhängen. opts.isBusy() -> true, solange eine Kampf-Ansicht offen ist.
]]
function AttackLab.mount(opts: { isBusy: (() -> boolean)? }?)
	if mounted or not RunService:IsStudio() or Players.LocalPlayer == nil then
		return
	end
	mounted = true
	AttackLab.isBusy = if opts then opts.isBusy else nil
	local ok, err = pcall(buildGui)
	if not ok then
		warn("[AttackLab] " .. tostring(err))
	end
end

--- Öffentliche Helfer für Tests aus der Befehlszeile.
AttackLab.isBusy = nil :: (() -> boolean)?
AttackLab.status = status
function AttackLab.open(id: string, compareId: string?, arenaType: string?)
	closeArena() -- alte Test-Arena zuerst weg (sonst bleibt sie samt Kamera-Steuerung stehen)
	lab = { arenaType = arenaType or "Land", ids = { a = id, b = compareId, target = "Iguanodon" }, boss = false, flag = 0 }
	rebuild()
	return lab
end
function AttackLab.play(clip: string, flags: number?)
	if lab then
		lab.flag = flags or 0
		local out = {}
		playAction(clip, function(text: string)
			table.insert(out, text)
		end)
		return out
	end
	return nil
end
function AttackLab.close()
	closeArena()
	lab = nil
end
function AttackLab.current(): any
	return lab
end

return AttackLab
