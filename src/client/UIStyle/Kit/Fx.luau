--!strict
--[[
	UIStyle/Kit/Fx.luau – Bewegung und Gefühl (Auftrag "Bewegung und Gefühl"):
	  - Glanz-Sweep: schräger weisser Lichtstreifen von links nach rechts (Theme.anim.sweepTime 0,35 s)
	  - Hover +4 %, Drücken 94 %, Loslassen mit Federeffekt; auf dem Handy beim Antippen
	  - Menü öffnen 85 % -> 100 % mit Überschwingen, Abdunkeln + Blur; Schliessen schneller
	  - Dauer-Effekte (Puls, Drehen, Regenbogen, Funken) über EINEN gemeinsamen Takt, nur für sichtbare Objekte

	Der Sweep ist ein UIGradient auf einem weissen Overlay (respektiert UICorner, keine CanvasGroup nötig) und
	läuft über UIGradient.Offset. Damit bleibt er auch in Rastern mit vielen Karten billig.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Aura = require(script.Parent.Parent.Aura)
local Base = require(script.Parent.Base)
local Theme = Base.Theme

local Fx = {}

---------------------------------------------------------------------------
-- Gemeinsamer Takt
---------------------------------------------------------------------------
type Animator = {
	owner: Instance,
	step: (now: number, dt: number) -> (),
	shown: boolean,
	dead: boolean,
}

local animators: { Animator } = {}
local connection: RBXScriptConnection? = nil
local checkAccumulator = 0

--- true, wenn das Objekt und alle Vorfahren sichtbar sind und es in einem aktiven ScreenGui liegt.
function Fx.isShown(obj: Instance): boolean
	local node: Instance? = obj
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

local function tick(dt: number)
	local now = os.clock()
	checkAccumulator += dt
	local check = checkAccumulator >= 0.1
	if check then
		checkAccumulator = 0
	end
	local i = 1
	while i <= #animators do
		local a = animators[i]
		if a.dead or (check and not a.owner:IsDescendantOf(game)) then
			a.dead = true
			table.remove(animators, i)
		else
			if check then
				a.shown = Fx.isShown(a.owner)
			end
			if a.shown and Base.Settings.effects then
				a.step(now, dt)
			end
			i += 1
		end
	end
	if #animators == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

--- Meldet eine Dauer-Animation an. `step(now, dt)` läuft jedes Frame, solange `owner` sichtbar ist.
--- Endet von selbst, wenn `owner` zerstört wird. Rückgabe: Stopp-Funktion.
function Fx.animate(owner: Instance, step: (now: number, dt: number) -> ()): () -> ()
	local a: Animator = { owner = owner, step = step, shown = Fx.isShown(owner), dead = false }
	table.insert(animators, a)
	if connection == nil then
		connection = RunService.Heartbeat:Connect(tick)
	end
	return function()
		a.dead = true
	end
end

--- Anzahl laufender Dauer-Animationen (Leistung prüfen).
function Fx.count(): number
	return #animators
end

---------------------------------------------------------------------------
-- Glanz-Sweep
---------------------------------------------------------------------------

--- Transparenz-Verlauf des Lichtstreifens (schmal, in der Mitte am hellsten).
function Fx.sweepSequence(): NumberSequence
	local a = Theme.anim
	local w = a.sweepWidth / 2
	local trail = a.sweepTrail or 1
	local points = { NumberSequenceKeypoint.new(0, 1) }
	if trail < 1 then
		-- schmaler zweiter Streifen vor dem Hauptstreifen (wirkt wie Glas)
		local c = 0.5 - w - 0.06
		table.insert(points, NumberSequenceKeypoint.new(c - 0.025, 1))
		table.insert(points, NumberSequenceKeypoint.new(c, trail))
		table.insert(points, NumberSequenceKeypoint.new(c + 0.025, 1))
	end
	table.insert(points, NumberSequenceKeypoint.new(0.5 - w, 1))
	table.insert(points, NumberSequenceKeypoint.new(0.5, a.sweepTransparency))
	table.insert(points, NumberSequenceKeypoint.new(0.5 + w, 1))
	table.insert(points, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(points)
end

--- Legt einen Sweep-Overlay in `target` an (volle Grösse, gleiche Ecken). Rückgabe: play(duration?).
function Fx.sweep(target: GuiObject, cornerRadius: number?, zIndex: number?): (number?) -> ()
	local overlay: Frame = Base.new("Frame", {
		Name = "Sweep",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = zIndex or 20,
		Active = false,
		corner = cornerRadius,
	}, target)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = Fx.sweepSequence()
	gradient.Rotation = Theme.anim.sweepAngle
	gradient.Offset = Vector2.new(-1, 0)
	gradient.Parent = overlay
	local playing: Tween? = nil
	return function(duration: number?)
		if playing then
			playing:Cancel()
		end
		gradient.Offset = Vector2.new(-1, 0)
		local tween = TweenService:Create(
			gradient,
			TweenInfo.new(duration or Theme.anim.sweepTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Offset = Vector2.new(1, 0) }
		)
		playing = tween
		tween:Play()
	end
end

---------------------------------------------------------------------------
-- Hover, Drücken, Feder
---------------------------------------------------------------------------

--- Macht `button` lebendig: Hover = Sweep + Pop (+7 %, Back) + Icon kippt, Drücken = 94 %, Loslassen = Feder.
--- `visual` = das Objekt, das wächst (Standard: button). `play` = Sweep-Funktion (oder nil).
--- Auf dem Handy: Sweep beim Antippen. Attribut Disabled = true: keine Bewegung.
function Fx.interactive(button: GuiButton, visual: GuiObject?, play: ((number?) -> ())?)
	if button:GetAttribute("UIStyleInteractive") then
		return
	end
	button:SetAttribute("UIStyleInteractive", true)
	local a = Theme.anim
	local scale = Base.uiScale(visual or button, "Motion")
	local hover = false
	local down = false
	-- Icon (falls vorhanden) kippt und wächst beim Drüberfahren
	local icon = (visual or button):FindFirstChild("Icon", true)
	local iconBase = if icon and icon:IsA("GuiObject") then icon.Rotation else 0
	local iconScale = if icon and icon:IsA("GuiObject") then Base.uiScale(icon, "HoverPop") else nil
	local function iconTo(on: boolean)
		if not iconScale or not icon then
			return
		end
		local info = if on
			then TweenInfo.new(a.hoverPopTime or a.hoverTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			else TweenInfo.new(a.hoverTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(iconScale, info, { Scale = if on then a.iconHoverScale or 1 else 1 }):Play()
		TweenService:Create(icon, info, { Rotation = if on then iconBase + (a.iconHoverTilt or 0) else iconBase }):Play()
	end
	local function go(time: number, style: Enum.EasingStyle)
		local target = 1
		if button:GetAttribute("Disabled") == true then
			target = 1
		elseif down then
			target = a.pressScale
		elseif hover then
			target = a.hoverScale
		end
		TweenService:Create(scale, TweenInfo.new(time, style, Enum.EasingDirection.Out), { Scale = target }):Play()
	end
	button.MouseEnter:Connect(function()
		if Base.isTouch() then
			return -- Handy: MouseEnter kommt beim Tippen, MouseLeave oft nie
		end
		hover = true
		if button:GetAttribute("Disabled") ~= true then
			if play then
				play()
			end
			iconTo(true)
		end
		go(a.hoverPopTime or a.hoverTime, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		hover = false
		down = false
		iconTo(false)
		go(a.hoverTime, Enum.EasingStyle.Quad)
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		if Base.isTouch() and play and button:GetAttribute("Disabled") ~= true then
			play()
		end
		go(a.pressTime, Enum.EasingStyle.Quad)
	end)
	local function release()
		if not down then
			return
		end
		down = false
		go(a.releaseTime, Enum.EasingStyle.Back)
	end
	button.MouseButton1Up:Connect(release)
	button.Activated:Connect(function()
		down = true -- Activated ohne Down (Tastatur/Gamepad): trotzdem federn
		release()
	end)
end

--- Kurzes Aufspringen (z. B. neuer roter Punkt).
function Fx.pop(obj: GuiObject, from: number?, time: number?)
	local s = Base.uiScale(obj, "Pop")
	s.Scale = from or 0.4
	TweenService:Create(s, TweenInfo.new(time or Theme.anim.badgePop, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

---------------------------------------------------------------------------
-- Öffnen und Schliessen mit Abdunkeln und Blur
---------------------------------------------------------------------------
local openModals = 0
local DeviceMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DeviceMode") :: ModuleScript) :: any
local blur: BlurEffect? = nil

local function getBlur(): BlurEffect
	local b = blur
	if b and b.Parent then
		return b
	end
	local created = Instance.new("BlurEffect")
	created.Name = "UIStyleBlur"
	created.Size = 0
	created.Enabled = false -- 19.12.2026: nur an, solange ein Fenster offen ist (spart am Handy einen Bild-Durchgang)
	created.Archivable = false -- nie im Place speichern (Vorschau im Edit-Modus)
	created.Parent = Lighting
	blur = created
	return created
end

-- 19.12.2026: Aus Vorschauen gespeicherte Reste (Grösse 21, immer an) machten die ganze Welt unscharf
if RunService:IsRunning() then
	for _, child in Lighting:GetChildren() do
		if child:IsA("BlurEffect") and child.Name == "UIStyleBlur" then
			child:Destroy()
		end
	end
end

local blurToken = 0

local function setBlur(on: boolean, time: number)
	-- STUDIO-TEST: Blur nur auf der Welt (Roblox blurt keine GUIs); auf schwachen Handys ggf. Theme.anim.blurSize = 0
	if Theme.anim.blurSize <= 0 or (on and DeviceMode.isPhone()) then
		return -- 20.12.2026: im Handy-Modus kein Weichzeichner hinter Fenstern (ganzer Bild-Durchgang)
	end
	local b = getBlur()
	blurToken += 1
	local token = blurToken
	if on then
		b.Enabled = true
	end
	TweenService:Create(b, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = if on then Theme.anim.blurSize else 0,
	}):Play()
	if not on then
		task.delay(time + 0.05, function()
			if blurToken == token then
				b.Enabled = false
			end
		end)
	end
end

--- Abdunkel-Fläche im Root eines Bandes (deckt per Offset auch die Roblox-Leiste ab). ZIndex unter der Tafel.
function Fx.dim(root: Instance, zIndex: number?): TextButton
	return Base.new("TextButton", {
		Name = "Dim",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.new(0, -2000, 0, -2000),
		Size = UDim2.new(1, 4000, 1, 4000),
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = 1,
		ZIndex = zIndex or 1,
		Visible = false,
		textStroke = false,
	}, root)
end

--- Öffnet `frame` mit Federsprung; `dim` (aus Fx.dim) wird eingeblendet, Blur an.
function Fx.open(frame: GuiObject, dim: GuiObject?)
	local a = Theme.anim
	local s = Base.uiScale(frame, "Open")
	local full = tonumber(frame:GetAttribute("OpenScale")) or 1 -- Tafeln am Handy sind kleiner (Kit/Panel)
	frame.Visible = true
	s.Scale = a.openFrom * full
	TweenService:Create(s, TweenInfo.new(a.openTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = full }):Play()
	if dim then
		local d: any = dim
		d.Visible = true
		d.BackgroundTransparency = 1
		TweenService:Create(d, TweenInfo.new(a.openTime * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = a.dimTransparency,
		}):Play()
	end
	openModals += 1
	if openModals == 1 then
		setBlur(true, a.openTime)
	end
	Base.sound("open")
end

--- Ein offenes Modal ohne Fx.close verlassen (Fenster direkt versteckt oder zerstört). Zählt den Blur-Zähler
--- zurück; sonst bliebe die Welt nach dem Kampf dauerhaft unscharf.
function Fx.release()
	if openModals > 0 then
		openModals -= 1
		if openModals == 0 then
			setBlur(false, Theme.anim.closeTime)
		end
	end
end

--- Schliesst `frame` (schneller als Öffnen). `onDone` nach dem Ausblenden.
function Fx.close(frame: GuiObject, dim: GuiObject?, onDone: (() -> ())?)
	local a = Theme.anim
	local s = Base.uiScale(frame, "Open")
	local full = tonumber(frame:GetAttribute("OpenScale")) or 1
	local tween =
		TweenService:Create(s, TweenInfo.new(a.closeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = a.closeTo * full })
	tween.Completed:Connect(function()
		frame.Visible = false
		s.Scale = full
		if onDone then
			onDone()
		end
	end)
	tween:Play()
	if dim then
		local d: any = dim
		local fade = TweenService:Create(d, TweenInfo.new(a.closeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
		})
		fade.Completed:Connect(function()
			d.Visible = false
		end)
		fade:Play()
	end
	openModals = math.max(0, openModals - 1)
	if openModals == 0 then
		setBlur(false, a.closeTime)
	end
	Base.sound("close")
end

---------------------------------------------------------------------------
-- Dauer-Effekte
---------------------------------------------------------------------------

-- Sanftes Licht. Die einzelnen Kacheln funkeln zeitversetzt und pausieren mit ihrem Fenster.
local phase = 0
function Fx.aura(parent: GuiObject, options: Aura.Options): Frame
	local holder, update = Aura.build(parent, options)
	phase = (phase + 0.73) % 7
	local seconds = phase
	Fx.animate(holder, function(_, dt)
		seconds += dt
		update(seconds)
	end)
	return holder
end

--- Pulsiert eine Zahl-Eigenschaft zwischen `a` und `b` (Sinus). `half` = halbe Periode in Sekunden.
function Fx.pulse(obj: Instance, prop: string, a: number, b: number, half: number, phase: number?): () -> ()
	local target: any = obj
	local p = phase or 0
	return Fx.animate(obj, function(now)
		local t = (math.sin((now / half + p) * math.pi) + 1) / 2
		target[prop] = a + (b - a) * t
	end)
end

--- Dreht ein GuiObject oder UIGradient (Eigenschaft Rotation) mit `speed` Grad pro Sekunde.
function Fx.spin(obj: Instance, speed: number, owner: Instance?): () -> ()
	local target: any = obj
	return Fx.animate(owner or obj, function(now)
		target.Rotation = (now * speed) % 360
	end)
end

--- Regenbogen-Rand: UIGradient mit Regenbogen auf einem UIStroke (oder Frame), dreht sich.
function Fx.rainbow(strokeOrFrame: Instance, owner: Instance?): () -> ()
	local g = Instance.new("UIGradient")
	g.Name = "Rainbow"
	g.Color = Theme.rainbowSequence()
	g.Parent = strokeOrFrame
	local stop = Fx.spin(g, Theme.card.rainbowSpeed * 360, owner or strokeOrFrame.Parent or strokeOrFrame)
	return function()
		stop()
		g:Destroy()
	end
end

--- Farbe im Regenbogen laufen lassen (z. B. ImageColor3 der Rainbow-Variante, TextColor3).
function Fx.rainbowColor(obj: Instance, prop: string, offset: number?): () -> ()
	local target: any = obj
	return Fx.animate(obj, function(now)
		target[prop] = Theme.rainbowColor(now, offset)
	end)
end

return Fx
