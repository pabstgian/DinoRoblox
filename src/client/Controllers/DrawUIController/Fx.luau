--!strict
--[[
	DrawUIController/Fx.luau – 2D-Effekte für die Zieh-Animationen (Agent 25).

	ViewportFrames zeigen keine Partikel. Darum sind alle Effekte (Strahlen, Blitze, Funken, Rauch,
	Sterne, Meteor) GUI-Elemente in Effekt-Ebenen über bzw. unter der Karte.

	Ein einziger RenderStepped-Takt bewegt alle laufenden Effekte (Updater). Fx.timeScale < 1 verlangsamt
	Partikel und drehende Strahlen (Zeitlupe bei Legendär). Kamerawackeln läuft immer in Echtzeit.

	Alle Funktionen geben die erzeugte Instanz zurück; zerstört man sie (oder ihre Ebene), endet der Effekt.
]]

local RunService = game:GetService("RunService")

local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)

local Fx = {}

--- Zeitfaktor für Partikel und Drehungen (1 = normal, 0.25 = Zeitlupe).
Fx.timeScale = 1

---------------------------------------------------------------------------
-- Takt
---------------------------------------------------------------------------

type Updater = (dt: number, scaledDt: number) -> boolean

local updaters: { Updater } = {}
local connection: RBXScriptConnection? = nil

local function step(dt: number)
	local scaled = dt * Fx.timeScale
	local index = 1
	while index <= #updaters do
		local fn = updaters[index]
		local ok, keep = pcall(fn, dt, scaled)
		if ok and keep then
			index += 1
		else
			if not ok then
				warn(`[DrawUI] Effekt-Fehler: {keep}`)
			end
			table.remove(updaters, index)
		end
	end
	if #updaters == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

--- Fügt einen Updater hinzu. fn(dt, scaledDt) gibt true zurück, solange er laufen soll.
function Fx.addUpdater(fn: Updater)
	table.insert(updaters, fn)
	if connection == nil then
		connection = RunService.RenderStepped:Connect(step)
	end
end

local rng = Random.new()

local function range(r: any, default: number): number
	if type(r) == "number" then
		return r
	elseif type(r) == "table" then
		return rng:NextNumber(r[1], r[2])
	end
	return default
end

---------------------------------------------------------------------------
-- Partikel
---------------------------------------------------------------------------

export type EmitOptions = {
	count: number?,
	color: (Color3 | () -> Color3)?,
	--- Startbereich (Anteile des Eltern-Elements): { x0, y0, x1, y1 }
	area: { number }?,
	--- Richtung in Grad (0 = rechts, -90 = oben) als { min, max }, Geschwindigkeit in Höhen-Anteilen/s.
	angle: { number }?,
	speed: { number }?,
	life: { number }?,
	--- Grösse als Anteil der Eltern-Höhe { min, max }, Endgrösse = Start × grow.
	size: { number }?,
	grow: number?,
	gravity: Vector2?,
	shape: string?, -- "dot" | "diamond" | "square" | "streak"
	twinkle: number?, -- Funkeln (Frequenz), nil = aus
	alpha: number?, -- höchste Deckkraft 0..1
	fadeIn: number?, -- Anteil der Lebenszeit
	fadeOut: number?,
	spin: { number }?, -- Grad pro Sekunde
	zIndex: number?,
}

--- Sprüht Partikel in `parent`. Gibt nichts zurück; die Partikel räumen sich selbst weg.
function Fx.emit(parent: GuiObject, opts: EmitOptions)
	local count = opts.count or 10
	local area = opts.area or { 0.5, 0.5, 0.5, 0.5 }
	local shape = opts.shape or "dot"
	local grow = opts.grow or 1
	local gravity = opts.gravity or Vector2.zero
	local alphaMax = opts.alpha or 1
	local fadeIn = math.max(opts.fadeIn or 0.1, 0.001)
	local fadeOut = math.max(opts.fadeOut or 0.4, 0.001)
	for _ = 1, count do
		local color: Color3
		local c = opts.color
		if type(c) == "function" then
			color = c()
		elseif typeof(c) == "Color3" then
			color = c :: Color3
		else
			color = Color3.new(1, 1, 1)
		end
		local frame: Frame = Gui.new("Frame", {
			BackgroundColor3 = color,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = opts.zIndex or 1,
			Parent = parent,
		})
		if shape == "dot" then
			Gui.round(frame)
		end
		local pos = Vector2.new(rng:NextNumber(area[1], area[3]), rng:NextNumber(area[2], area[4]))
		local angle = math.rad(range(opts.angle, rng:NextNumber(0, 360)))
		local speed = range(opts.speed, 0.2)
		local vel = Vector2.new(math.cos(angle), math.sin(angle)) * speed
		local life = math.max(range(opts.life, 1), 0.05)
		local size0 = range(opts.size, 0.02)
		local spin = range(opts.spin, 0)
		local twinkle = opts.twinkle
		local phase = rng:NextNumber(0, math.pi * 2)
		local age = 0
		local rotation = if shape == "diamond" then 45 else rng:NextNumber(0, 360)
		if shape == "streak" then
			rotation = math.deg(angle)
		end
		Fx.addUpdater(function(_dt: number, sdt: number): boolean
			if frame.Parent == nil then
				return false
			end
			age += sdt
			if age >= life then
				frame:Destroy()
				return false
			end
			local t = age / life
			vel += gravity * sdt
			-- Geschwindigkeit in Höhen-Anteilen: X auf das Seitenverhältnis umrechnen
			local abs = parent.AbsoluteSize
			local h = math.max(abs.Y, 1)
			local w = math.max(abs.X, 1)
			pos = Vector2.new(pos.X + vel.X * sdt * h / w, pos.Y + vel.Y * sdt)
			local px = (size0 + (size0 * grow - size0) * t) * h
			if shape == "streak" then
				frame.Size = UDim2.fromOffset(px * 4, math.max(px * 0.35, 1))
			else
				frame.Size = UDim2.fromOffset(px, px)
			end
			frame.Position = UDim2.fromScale(pos.X, pos.Y)
			if shape ~= "streak" then
				rotation += spin * sdt
				frame.Rotation = rotation
			end
			local a: number
			if t < fadeIn then
				a = t / fadeIn
			elseif t > 1 - fadeOut then
				a = (1 - t) / fadeOut
			else
				a = 1
			end
			if twinkle then
				a *= 0.45 + 0.55 * (0.5 + 0.5 * math.sin(age * twinkle + phase))
			end
			frame.BackgroundTransparency = 1 - math.clamp(a * alphaMax, 0, 1)
			return true
		end)
	end
end

--- Sprüht wiederholt Partikel (für dauerhafte Effekte), bis `holder` zerstört wird.
--- Gibt den Thread zurück (kann mit task.cancel gestoppt werden).
function Fx.loopEmit(holder: GuiObject, interval: number, opts: EmitOptions): thread
	return task.spawn(function()
		while holder.Parent ~= nil do
			Fx.emit(holder, opts)
			task.wait(interval / math.max(Fx.timeScale, 0.05))
		end
	end)
end

---------------------------------------------------------------------------
-- Grosse Effekte
---------------------------------------------------------------------------

--- Ganzflächiger Blitz in einer Farbe, blendet aus.
function Fx.flash(parent: GuiObject, color: Color3, seconds: number?, startAlpha: number?): Frame
	local frame: Frame = Gui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 1 - (startAlpha or 0.85),
		BorderSizePixel = 0,
		ZIndex = 50,
		Parent = parent,
	})
	local tween = Gui.tween(frame, seconds or 0.5, { BackgroundTransparency = 1 })
	tween.Completed:Connect(function()
		frame:Destroy()
	end)
	return frame
end

--- Senkrechter Lichtstrahl von oben bis `bottom` (Anteil der Höhe), Breite als Anteil der Breite.
--- Wächst in `grow` Sekunden von oben nach unten.
function Fx.beam(parent: GuiObject, color: Color3, width: number, grow: number, bottom: number?): Frame
	local beam: Frame = Gui.new("Frame", {
		Name = "Beam",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(width, 0),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Gui.gradient(
		beam,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, color),
			ColorSequenceKeypoint.new(0.5, Gui.lighten(color, 0.6)),
			ColorSequenceKeypoint.new(1, color),
		}),
		0,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.35, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.05),
			NumberSequenceKeypoint.new(0.65, 0.25),
			NumberSequenceKeypoint.new(1, 0.85),
		})
	)
	-- heller Kern
	local core: Frame = Gui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.25, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = beam,
	})
	Gui.gradient(core, nil, 90, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	}))
	Gui.tween(beam, grow, { Size = UDim2.fromScale(width, bottom or 1) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	return beam
end

--- Drehende Strahlen (Sonnenkranz) hinter der Karte. count = Anzahl Balken (je 2 Strahlen).
function Fx.rays(parent: GuiObject, color: Color3, count: number, speed: number, alpha: number?, colorFn: ((index: number, time: number) -> Color3)?): Frame
	local holder: Frame = Gui.new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(2, 2),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = holder })
	local bars: { Frame } = {}
	local transparency = 1 - (alpha or 0.5)
	for index = 1, count do
		local bar: Frame = Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.07, 1),
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			BorderSizePixel = 0,
			Rotation = (index - 1) * 180 / count,
			Parent = holder,
		})
		Gui.gradient(bar, nil, 90, NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.3),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}))
		bars[index] = bar
	end
	local angle = 0
	local time = 0
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if holder.Parent == nil then
			return false
		end
		angle += speed * sdt
		time += sdt
		for index, bar in bars do
			bar.Rotation = angle + (index - 1) * 180 / count
			if colorFn then
				bar.BackgroundColor3 = colorFn(index, time)
			end
		end
		return true
	end)
	return holder
end

--- Weich pulsierendes Leuchten hinter einem Element (mehrere runde Schichten).
function Fx.glow(parent: GuiObject, color: Color3, scale: number, pulse: number?): Frame
	local holder: Frame = Gui.new("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(scale, scale),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	for layer = 1, 4 do
		local f = 1 - (layer - 1) * 0.17
		local frame: Frame = Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(f, f),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.88 - layer * 0.04,
			BorderSizePixel = 0,
			Parent = holder,
		})
		Gui.corner(frame, 40)
	end
	local uiScale: UIScale = Gui.new("UIScale", { Parent = holder })
	if pulse and pulse > 0 then
		local tween = game:GetService("TweenService"):Create(
			uiScale,
			TweenInfo.new(pulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.12 }
		)
		tween:Play()
	end
	return holder
end

--- Zackiger Blitz von (x0, y0) nach (x1, y1) (Anteile von parent), blendet in `seconds` aus.
function Fx.lightning(parent: GuiObject, from: Vector2, to: Vector2, color: Color3, seconds: number?, thickness: number?): Frame
	local holder: Frame = Gui.new("Frame", {
		Name = "Lightning",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local abs = parent.AbsoluteSize
	local a = Vector2.new(from.X * abs.X, from.Y * abs.Y)
	local b = Vector2.new(to.X * abs.X, to.Y * abs.Y)
	local segments = 9
	local dir = b - a
	local normal = Vector2.new(-dir.Y, dir.X).Unit
	local jitter = dir.Magnitude * 0.07
	local points = { a }
	for i = 1, segments - 1 do
		local t = i / segments
		local offset = normal * rng:NextNumber(-jitter, jitter)
		table.insert(points, a + dir * t + offset)
	end
	table.insert(points, b)
	local thick = thickness or 5
	local parts: { Frame } = {}
	for i = 1, #points - 1 do
		local p0, p1 = points[i], points[i + 1]
		local mid = (p0 + p1) / 2
		local d = p1 - p0
		local rot = math.deg(math.atan2(d.Y, d.X))
		local glowPart: Frame = Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(mid.X, mid.Y),
			Size = UDim2.fromOffset(d.Magnitude + thick, thick * 3.2),
			Rotation = rot,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Parent = holder,
		})
		Gui.round(glowPart)
		local corePart: Frame = Gui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(mid.X, mid.Y),
			Size = UDim2.fromOffset(d.Magnitude + 2, thick),
			Rotation = rot,
			BackgroundColor3 = Gui.lighten(color, 0.75),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Parent = holder,
		})
		table.insert(parts, glowPart)
		table.insert(parts, corePart)
	end
	local duration = seconds or 0.35
	local age = 0
	Fx.addUpdater(function(dt: number): boolean
		if holder.Parent == nil then
			return false
		end
		age += dt
		local t = age / duration
		if t >= 1 then
			holder:Destroy()
			return false
		end
		-- flackern, dann ausblenden
		local flicker = if t < 0.4 and rng:NextNumber() < 0.3 then 0.6 else 0
		for index, part in parts do
			local base = if index % 2 == 1 then 0.55 else 0
			part.BackgroundTransparency = math.clamp(base + t + flicker, 0, 1)
		end
		return true
	end)
	return holder
end

--- Ring, der sich ausdehnt und verblasst.
function Fx.shockwave(parent: GuiObject, color: Color3, seconds: number?, maxScale: number?, center: Vector2?): Frame
	local c = center or Vector2.new(0.5, 0.5)
	local ring: Frame = Gui.new("Frame", {
		Name = "Shockwave",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(c.X, c.Y),
		Size = UDim2.fromScale(0.05, 0.05),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = ring })
	Gui.round(ring)
	local stroke = Gui.stroke(ring, color, 10, 0)
	local duration = seconds or 0.7
	local target = maxScale or 2.2
	Gui.tween(ring, duration, { Size = UDim2.fromScale(target, target) }, Enum.EasingStyle.Quart)
	Gui.tween(stroke, duration, { Transparency = 1, Thickness = 2 }, Enum.EasingStyle.Quad)
	task.delay(duration + 0.05, function()
		ring:Destroy()
	end)
	return ring
end

--- Wackelt ein GUI-Element (Kamerawackeln der Show). Echtzeit. Gibt eine Stopp-Funktion zurück.
--- Mehrere Wackler auf demselben Element teilen sich die Ruheposition (sonst bliebe es verschoben).
local shakeHome: { [GuiObject]: UDim2 } = {}
local shakeCount: { [GuiObject]: number } = {}

function Fx.shake(target: GuiObject, intensity: number, seconds: number, decay: boolean?): () -> ()
	if shakeHome[target] == nil then
		shakeHome[target] = target.Position
		shakeCount[target] = 0
	end
	shakeCount[target] = (shakeCount[target] or 0) + 1
	local home = shakeHome[target]
	local age = 0
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		local remaining = (shakeCount[target] or 1) - 1
		if remaining <= 0 then
			shakeCount[target] = nil
			shakeHome[target] = nil
			if target.Parent ~= nil then
				target.Position = home
			end
		else
			shakeCount[target] = remaining
		end
	end
	Fx.addUpdater(function(dt: number): boolean
		if finished then
			return false
		end
		if target.Parent == nil then
			finish()
			return false
		end
		age += dt
		if age >= seconds then
			finish()
			return false
		end
		local strength = if decay == false then intensity else intensity * (1 - age / seconds)
		target.Position = home + UDim2.fromOffset(rng:NextNumber(-1, 1) * strength, rng:NextNumber(-1, 1) * strength)
		return true
	end)
	return finish
end

--- Meteor: fliegt von `from` nach `to` (Anteile von parent) mit Feuerschweif, ruft onImpact auf.
function Fx.meteor(parent: GuiObject, from: Vector2, to: Vector2, seconds: number, onImpact: (() -> ())?): Frame
	local head: Frame = Gui.new("Frame", {
		Name = "Meteor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(from.X, from.Y),
		Size = UDim2.fromScale(0.07, 0.07),
		BackgroundColor3 = Color3.fromRGB(255, 235, 170),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = parent,
	})
	Gui.new("UIAspectRatioConstraint", { AspectRatio = 1, DominantAxis = Enum.DominantAxis.Height, Parent = head })
	Gui.round(head)
	Gui.stroke(head, Color3.fromRGB(255, 120, 30), 6, 0.2)
	local age = 0
	local emitTimer = 0
	local fireColors = {
		Color3.fromRGB(255, 220, 120),
		Color3.fromRGB(255, 140, 40),
		Color3.fromRGB(230, 60, 30),
		Color3.fromRGB(120, 40, 30),
	}
	local direction = (to - from)
	local angle = math.deg(math.atan2(direction.Y, direction.X))
	Fx.addUpdater(function(_dt: number, sdt: number): boolean
		if head.Parent == nil then
			return false
		end
		age += sdt
		local t = math.clamp(age / seconds, 0, 1)
		local eased = t * t -- beschleunigt
		local p = from:Lerp(to, eased)
		head.Position = UDim2.fromScale(p.X, p.Y)
		emitTimer += sdt
		if emitTimer > 0.016 then
			emitTimer = 0
			Fx.emit(parent, {
				count = 3,
				area = { p.X - 0.01, p.Y - 0.01, p.X + 0.01, p.Y + 0.01 },
				color = function()
					return fireColors[rng:NextInteger(1, #fireColors)]
				end,
				angle = { angle + 160, angle + 200 },
				speed = { 0.05, 0.2 },
				life = { 0.25, 0.6 },
				size = { 0.02, 0.05 },
				grow = 0.3,
				alpha = 0.9,
				zIndex = 4,
			})
		end
		if t >= 1 then
			head:Destroy()
			if onImpact then
				task.spawn(onImpact)
			end
			return false
		end
		return true
	end)
	return head
end

--- Krater (dunkle Ellipse mit glühendem Rand) bei `center`.
function Fx.crater(parent: GuiObject, center: Vector2, width: number): Frame
	local crater: Frame = Gui.new("Frame", {
		Name = "Crater",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(center.X, center.Y),
		Size = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(35, 18, 12),
		BorderSizePixel = 0,
		Parent = parent,
	})
	Gui.round(crater)
	Gui.stroke(crater, Color3.fromRGB(255, 90, 30), 4, 0.1)
	local inner: Frame = Gui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.75, 0.55),
		BackgroundColor3 = Color3.fromRGB(255, 80, 20),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = crater,
	})
	Gui.round(inner)
	Gui.tween(crater, 0.25, { Size = UDim2.fromScale(width, width * 0.22) }, Enum.EasingStyle.Back)
	return crater
end

--- Grosser Schriftzug in der Mitte (z. B. "LEGENDÄR!"), springt auf (Roblox-Stil 08.12.2026: dicker dunkler
--- Rand, Farbverlauf hell -> Seltenheits-Farbe, leicht schräg, wippt kurz nach).
function Fx.bigText(parent: GuiObject, text: string, color: Color3, yScale: number?, gradient: ColorSequence?): TextLabel
	local label = Gui.label({
		Name = "BigText",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, yScale or 0.12),
		Size = UDim2.fromScale(0.9, 0.13),
		Text = text,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.FredokaOne,
		Rotation = -3,
		ZIndex = 20,
		Parent = parent,
	})
	Gui.textSize(label, 110, 20)
	Gui.outline(label, 5, Gui.darken(color, 0.82))
	-- Text in Farbe: weisser Text × Verlauf (oben fast weiss, unten volle Seltenheits-Farbe)
	Gui.gradient(label, gradient or ColorSequence.new({
		ColorSequenceKeypoint.new(0, Gui.lighten(color, 0.7)),
		ColorSequenceKeypoint.new(0.45, Gui.lighten(color, 0.25)),
		ColorSequenceKeypoint.new(1, color),
	}), if gradient then 0 else 90)
	local scale: UIScale = Gui.new("UIScale", { Scale = 0.2, Parent = label })
	local pop = Gui.tween(scale, 0.35, { Scale = 1.12 }, Enum.EasingStyle.Back)
	pop.Completed:Connect(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed and scale.Parent ~= nil then
			Gui.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Sine)
		end
	end)
	-- kurzes Wippen (Rotation -3 -> 3 -> -3 ...), endet mit dem Label
	local wobble = 0
	Fx.addUpdater(function(dt: number): boolean
		if label.Parent == nil then
			return false
		end
		wobble += dt
		label.Rotation = -3 + math.sin(wobble * 3) * 3 * math.max(1 - wobble / 4, 0.35)
		return true
	end)
	return label
end

return Fx
