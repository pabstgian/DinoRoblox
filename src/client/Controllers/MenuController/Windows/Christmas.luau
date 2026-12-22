--!nonstrict
--[[
	Windows/Christmas.luau – Weihnachts-Shop (21.12.2026, Wunsch des Nutzers: ein wirklich schönes Fenster). Bezahlt wird mit
	Geschenken. Für Robux: Schlitten (Config kind "robux") und wahlweise der Kartenrahmen (sobald "ChristmasFrame" eine ID hat).
	Dinge mit `world` stehen nur im Shop dieser Welt (Santa-Schlitten bei den Dinos, Drachen-Schlitten auf den Drachen-Inseln).

	22.12.2026: Auch das Ei folgt der Welt (Cfg.eggFor): Dino-Ei mit 5 Dinos oder Drachen-Ei mit 5 Drachen, auch bei offenem Fenster.

	Oben Guthaben und Restzeit. Dann das Christmas Egg als Winternacht-Bild mit seinen 5 Dinos und den Chancen, dann Tränke,
	dann alles, was für immer bleibt: Schlitten, Rentier, Dino-Spur, Rahmen.
	Gekauftes: Schlitten/Rentier = "Ride", Spur = "On"/"Off", Rahmen = "Owned".

	Öffnen: ctx.open("Christmas") (Hütte in der Lobby, Knopf im HUD, Rahmen-Fenster).
	Werte: Shared/Config/Christmas. Server: ChristmasService (Christmas.GetState, Christmas.Buy, Event Christmas.State),
	Spur an/aus: ChristmasItemsService (ChristmasItems.SetTrail).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Modules = Shared:WaitForChild("Modules")
local Cfg = require(Config:WaitForChild("Christmas") :: ModuleScript) :: any
local Monetization = require(Config:WaitForChild("Monetization") :: ModuleScript) :: any
local Rides = require(Config:WaitForChild("ChristmasRides") :: ModuleScript) :: any
local Models = require(Modules:WaitForChild("ChristmasModels") :: ModuleScript) :: any

local UIStyle = script.Parent.Parent.Parent.Parent.UIStyle
local UI = require(UIStyle.Kit)
local Parts = require(UIStyle.Screens.Store.Parts)

local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local RED = { top = hex("#F0525C"), bottom = hex("#A5141F") }
local GREEN = { top = hex("#49B96A"), bottom = hex("#1A7038") }
local NIGHT = { top = hex("#1C2A66"), bottom = hex("#5C8FD6") }
local SNOW = { top = hex("#F6FBFF"), bottom = hex("#C9DFF1") }
local GOLD, GOLD_DARK = hex("#FFD257"), hex("#F2A81D")
local LIGHTS = Models.lights
local PRESENT = "gift"
local TRAIL_OFF = "XmasTrailOff" -- Spieler-Attribut (ChristmasItemsService)

local POTION_ICONS = { Luck = "luckPotion", Money = "moneyBag", Bone = "currency" }
local RIDES = Rides.byId

local PRODUCT = (function()
	local product = Monetization.productByKey and Monetization.productByKey.ChristmasFrame
	return if product and (tonumber(product.id) or 0) > 0 then product else nil -- id 0 = noch nicht angelegt: unsichtbar
end)()

--- Produkt eines Robux-Dings und ob man es schon kaufen kann (id 0 = noch nicht angelegt, geht nur im Studio-Test).
local function robuxProduct(item)
	local product = Monetization.productByKey and Monetization.productByKey[item.productKey]
	return product, product ~= nil and Rides.ready(item.id) and ((tonumber(product.id) or 0) > 0 or RunService:IsStudio())
end

--- Restzeit: "19 days 4 h", am letzten Tag "5 h 12 min".
local function timeText(seconds)
	seconds = math.max(0, math.floor(seconds))
	local days, hours, minutes = seconds // 86400, seconds % 86400 // 3600, seconds % 3600 // 60
	if days > 0 then
		return `{days} {if days == 1 then "day" else "days"} {hours} h`
	elseif hours > 0 then
		return `{hours} h {minutes} min`
	end
	return `{math.max(1, minutes)} min`
end

local function percentText(p)
	return (string.gsub(string.format("%.1f", p), "%.0$", "")) .. "%"
end

---------------------------------------------------------------------------
-- Zeichen-Helfer
---------------------------------------------------------------------------
--- Modell formatfüllend in ein ViewportFrame setzen (yaw = Blick-Richtung, pitch = von oben, zoom < 1 = kleiner).
local function show(viewport, model, yaw, pitch, aspect, zoom)
	for _, child in viewport:GetChildren() do
		if child:IsA("Model") or child:IsA("Camera") then
			child:Destroy()
		end
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	model.Parent = viewport
	local center = model:GetBoundingBox().Position
	local dir = (CFrame.Angles(0, math.rad(yaw), 0) * Vector3.new(0, pitch, -1)).Unit
	local view = CFrame.lookAt(center + dir, center)
	local tanV = math.tan(math.rad(15)) * (zoom or 0.93)
	local tanH = tanV * aspect
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local rel = view:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			local r, u, l = rel.RightVector * h.X, rel.UpVector * h.Y, rel.LookVector * h.Z
			local ex = math.abs(r.X) + math.abs(u.X) + math.abs(l.X)
			local ey = math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y)
			local front = rel.Z + math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
			left, right = math.min(left, rel.X - ex - front * tanH), math.max(right, rel.X + ex + front * tanH)
			low, high = math.min(low, rel.Y - ey - front * tanV), math.max(high, rel.Y + ey + front * tanV)
		end
	end
	if left < math.huge then
		local back = math.max((right - left) / (2 * tanH), (high - low) / (2 * tanV))
		camera.CFrame = view * CFrame.new((left + right) / 2, (low + high) / 2, back)
	end
end

local function viewport(parent, props)
	local p = {
		Name = "Preview", BackgroundTransparency = 1, Ambient = Color3.fromRGB(176, 180, 200),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(0.4, -0.8, 0.7), ZIndex = 5,
	}
	for key, value in props do
		p[key] = value
	end
	return UI.new("ViewportFrame", p, parent)
end

local function fitText(opts, parent, max)
	opts.TextScaled = true
	opts.TextWrapped = opts.TextWrapped ~= false
	local label = UI.text(opts, parent)
	UI.new("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = 8 }, label)
	return label
end

--- Winternacht: Sterne, Schneeflocken und Schneehügel in einer Karte (nur Frames, steht still).
local function winterNight(parent, seed, ground)
	local random = Random.new(seed)
	for i = 1, 16 do
		local size = random:NextInteger(2, 6)
		UI.new("Frame", {
			Name = "Star", Position = UDim2.fromScale(random:NextNumber(0.02, 0.97), random:NextNumber(0.06, 0.72)),
			Size = UDim2.fromOffset(size, size), BackgroundColor3 = if i % 5 == 0 then GOLD else WHITE,
			BackgroundTransparency = random:NextNumber(0.2, 0.65), corner = 999, ZIndex = 3,
		}, parent)
	end
	for _, h in { { 0.04, 0.42, 1.5 }, { 0.56, 0.4, 1.7 }, { 0.32, 0.36, 1.25 } } do
		UI.new("Frame", {
			Name = "Hill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(h[1], 0, 1, -4), Size = UDim2.new(h[2], 0, 0, ground * h[3]),
			BackgroundColor3 = WHITE, corner = 999, ZIndex = 3, gradient = { top = hex("#DCEBFA"), bottom = hex("#A9CBEA") },
		}, parent)
	end
	UI.new("Frame", {
		Name = "Ground", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, ground),
		BackgroundColor3 = WHITE, corner = 14, ZIndex = 3, gradient = { top = WHITE, bottom = hex("#C4DCF2") },
	}, parent)
end

--- Weicher Lichtschein hinter einem Bild.
local function glow(parent, center, size, color)
	for i, a in { 0.88, 0.8, 0.72 } do
		local d = size * (1.15 - i * 0.22)
		UI.new("Frame", {
			Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = center, Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = color, BackgroundTransparency = a, corner = 999, ZIndex = 3,
		}, parent)
	end
end

--- 22.12.2026 (Wunsch des Nutzers: "sieht sehr langweilig aus"): bewegter Weihnachts-Himmel für die Ei-Karte. Polarlicht,
--- funkelnde Sterne, fallender Schnee, Lichterkette. Gibt Funktionen (t = Sekunden) an `anims`, sie laufen nur bei offenem Fenster.
local function festive(parent, width, height, compact, anims)
	local layer = UI.new("Frame", {
		Name = "Sky", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, ClipsDescendants = true, corner = 11, ZIndex = 3,
	}, parent)
	for i, band in { { "#38E8B0", 0.02, 0.5 }, { "#8E6BFF", 0.2, 0.46 }, { "#3FD0FF", -0.08, 0.36 } } do
		local frame = UI.new("Frame", {
			Name = "Aurora", Position = UDim2.fromScale(-0.05, band[2]), Size = UDim2.fromScale(1.1, band[3]), BackgroundColor3 = hex(band[1]), ZIndex = 3,
		}, layer)
		local fade = UI.new("UIGradient", {
			Rotation = 82 + i * 5,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(1, 1) }),
		}, frame)
		table.insert(anims, function(t)
			frame.Position = UDim2.fromScale(-0.05, band[2] + 0.05 * math.sin(t * 0.5 + i * 2))
			fade.Rotation = 82 + i * 5 + 7 * math.sin(t * 0.37 + i)
		end)
	end
	for i, star in parent:GetChildren() do
		if star.Name == "Star" then
			table.insert(anims, function(t)
				star.BackgroundTransparency = 0.4 + 0.4 * math.sin(t * 2.2 + i * 1.7)
			end)
		end
	end
	local random = Random.new(21)
	for i = 1, if compact then 14 else 34 do
		local size = random:NextInteger(3, 7)
		local flake = UI.new("Frame", { Name = "Flake", Size = UDim2.fromOffset(size, size), BackgroundColor3 = WHITE, BackgroundTransparency = 0.15 + size * 0.03, corner = 999, ZIndex = 4 }, layer)
		local x, start, speed = random:NextNumber(0, width), random:NextNumber(0, height), 12 + size * 5
		local function move(t)
			flake.Position = UDim2.fromOffset(x + 9 * math.sin(t * 0.9 + i), (start + t * speed) % (height + 12) - 10)
		end
		move(0)
		table.insert(anims, move)
	end
	if compact then
		return
	end
	-- Lichterkette innen am oberen Rand: durchhängendes Kabel aus kurzen Stücken, bunte Lämpchen
	local gap = 30
	local count = math.floor((width - 28) / gap)
	for i = 0, count do
		local x = 14 + i * (width - 28) / count
		local y = 7 + 5 * math.abs(math.sin(i * math.pi / 5))
		if i < count then
			UI.new("Frame", { Name = "Wire", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset((width - 28) / count + 2, 2), BackgroundColor3 = hex("#143524"), ZIndex = 6 }, parent)
		end
		local color = LIGHTS[i % #LIGHTS + 1]
		local halo = UI.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y + 5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = color, BackgroundTransparency = 0.7, corner = 999, ZIndex = 6 }, parent)
		local bulb = UI.new("Frame", { Name = "Bulb", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(9, 11), BackgroundColor3 = color, corner = 999, ZIndex = 7 }, parent)
		table.insert(anims, function(t)
			local on = 0.5 + 0.5 * math.sin(t * 2.6 + (i % 3) * 2.1)
			halo.BackgroundTransparency = 0.95 - 0.35 * on
			bulb.BackgroundColor3 = color:Lerp(WHITE, 0.45 * on)
		end)
	end
end

--- Bild des Eis: Schneehügel, Tannen mit Lichtern, Geschenke und ein kleiner Schneemann um das Ei.
local function eggScene(compact, model)
	local Lobby = require(Modules.ChristmasLobby) :: any
	local scene = Instance.new("Model")
	local egg = (require(Modules.SecretEgg) :: any).build(true, model)
	local center, size = egg:GetBoundingBox()
	egg.Parent = scene
	local foot = CFrame.new(center.Position - Vector3.new(0, size.Y / 2, 0))
	local k = size.Y / 3.6
	local function at(x, y, z, turn)
		return foot * CFrame.new(x * k, y * k, z * k) * CFrame.Angles(0, turn or 0, 0)
	end
	Lobby.disc(scene, "Schnee", 2.75 * k, 0.3 * k, at(0, -0.12, 0.2), hex("#E9F3FC"))
	Lobby.disc(scene, "Schnee", 1.7 * k, 0.3 * k, at(0, 0, 0), hex("#FFFFFF"))
	for _, f in { { -1.75, 1.35, 0.3, 0.3 }, { 1.85, 1.5, 0.27, 1.1 } } do
		local fir = Lobby.fir(scene, CFrame.new(), 1, compact, true)
		fir:ScaleTo(f[3] * k)
		fir:PivotTo(at(f[1], 0, f[2], f[4]))
	end
	for i, g in { { -1.45, -0.95, 0.85, 0.3 }, { -0.72, -1.45, 0.55, -0.4 }, { 1.2, -1.2, 0.7, -0.25 } } do
		Lobby.present(scene, at(g[1], 0.03, g[2], g[4]), g[3] * k, Lobby.papers[({ 1, 4, 2 })[i]])
	end
	local man = Models.snowman()
	local _, manSize = man:GetBoundingBox()
	man:ScaleTo(1.35 * k / manSize.Y)
	local box = man:GetBoundingBox()
	man:PivotTo(CFrame.new((at(1.95, 0.7, -0.35)).Position - box.Position) * man:GetPivot())
	man.Parent = scene
	return scene
end

local function goldStroke(frame, thickness)
	local stroke = UI.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = WHITE, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, frame)
	UI.new("UIGradient", { Color = ColorSequence.new(hex("#FFE9A0"), GOLD_DARK), Rotation = 90 }, stroke)
end

return function(ctx)
	local C = UI.Theme.colors
	local player = Players.LocalPlayer
	local win = UI.panel({ title = "CHRISTMAS SHOP", icon = PRESENT, name = "Christmas", family = "christmas", size = Vector2.new(960, 610) })
	local shellGradient = win.shell:FindFirstChildOfClass("UIGradient")
	if shellGradient then
		shellGradient.Color = ColorSequence.new(SNOW.top, SNOW.bottom)
	end
	-- 22.12.2026 (Wunsch des Nutzers): kein Schnee mehr auf der Oberkante von Fenster und Ei-Karte, der Goldrand bleibt frei

	local handle = {}
	local state = nil
	local failed = false
	local busy = false
	local built = nil -- Layout-Schlüssel der gebauten Liste
	local refreshers = {} -- Funktionen, die Preise und Besitz auffrischen
	local pictures = {} -- Bilder, eins je Frame gezeichnet
	local picturing = false
	local clock = nil
	local render
	local anims = {} -- bewegte Dinge der Ei-Karte, laufen nur bei offenem Fenster
	local animating = nil

	local function toast(text, kind)
		if type(text) == "string" and text ~= "" then
			ctx.Kit.toast(text, kind)
		end
	end
	local function sound(key)
		ctx.callController("SoundController", "play", key)
	end
	local function presents()
		return if state then math.floor(tonumber(state.presents) or 0) else 0
	end
	local function owns(id)
		return state ~= nil and type(state.owned) == "table" and state.owned[id] == true
	end
	--- Welt des Spielers ("dino"/"dragon") und ihr Ei. Was wirklich aufgeht, bestimmt der Server.
	local function world()
		return if player then Rides.worldOf(player) else "dino"
	end
	local function trailOn()
		return player == nil or player:GetAttribute(TRAIL_OFF) ~= true
	end

	---------------------------------------------------------------------------
	-- Kopf: Guthaben und Restzeit
	---------------------------------------------------------------------------
	local top = UI.new("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, 40), ZIndex = 6 }, win.body)
	local wallet = UI.new("Frame", {
		Name = "Presents", Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0.27, 0, 1, 0), BackgroundColor3 = WHITE, corner = 999, ZIndex = 6,
		stroke = { color = C.outline, thickness = 2.5 }, gradient = RED,
	}, top)
	UI.icon(PRESENT, 46, wallet, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -6, 0.5, -2), ZIndex = 8, Rotation = -8 })
	local walletText = fitText({
		Name = "Value", text = "…", font = "number", Position = UDim2.new(0, 42, 0.08, 0), Size = UDim2.new(1, -56, 0.84, 0), ZIndex = 7,
	}, wallet, 27)
	-- 22.12.2026 (Wunsch des Nutzers): deutlicher, woher die Geschenke kommen
	local hint = UI.new("Frame", {
		Name = "Hint", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.43, -20, 1, 0), BackgroundColor3 = WHITE,
		corner = 999, stroke = { color = C.outline, thickness = 2.5 }, gradient = { top = hex("#FFE98A"), bottom = hex("#FFB42E") }, ZIndex = 6,
	}, top)
	UI.icon(PRESENT, 30, hint, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, -1), ZIndex = 7, Rotation = 8 })
	fitText({
		Name = "Text", text = "Presents fall in the lobby!\nWalk over them to collect.", font = "title", textStroke = 2,
		Position = UDim2.new(0, 44, 0.06, 0), Size = UDim2.new(1, -58, 0.88, 0), ZIndex = 7,
	}, hint, 17)
	local timer = UI.new("Frame", {
		Name = "Time", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.new(0.27, 0, 1, 0),
		BackgroundColor3 = WHITE, corner = 999, stroke = { color = C.outline, thickness = 2.5 }, gradient = GREEN, ZIndex = 6,
	}, top)
	UI.icon("timer", 28, timer, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), ZIndex = 7 })
	local timerText = fitText({
		Name = "Value", text = "…", font = "number", Position = UDim2.new(0, 40, 0.1, 0), Size = UDim2.new(1, -52, 0.8, 0), ZIndex = 7,
	}, timer, 21)

	local scroll = UI.scrollList({ parent = win.body, position = UDim2.fromOffset(0, 48), size = UDim2.new(1, 0, 1, -48), gap = 10, pad = { l = 5, r = 7, t = 12, b = 12 } })
	scroll.ScrollBarImageColor3 = hex("#B8141F")

	--- Meldung statt der Liste (lädt, Fehler, vorbei)
	local note = UI.new("Frame", { Name = "Note", Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), Visible = false, ZIndex = 8 }, win.body)
	local noteText = fitText({
		Name = "Text", text = "", font = "title", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(0.8, 0, 0.3, 0), ZIndex = 9,
	}, note, 28)
	local retry

	local function tick()
		if state == nil then
			timerText.Text = "…"
			return
		end
		local left = (tonumber(state.endsAt) or Cfg.endAt) - ctx.Util.serverNow()
		timerText.Text = if state.active and left > 0 then timeText(left) .. " left" else "Event over"
	end

	---------------------------------------------------------------------------
	-- Kaufen und benutzen
	---------------------------------------------------------------------------
	local function apply(newState)
		if type(newState) == "table" then
			state = newState
			failed = false
		end
	end

	local function buy(id)
		if busy then
			return
		end
		busy = true
		render()
		local called, answer = ctx.Remotes.invoke("Christmas", "Buy", id)
		busy = false
		local ok = called and type(answer) == "table" and answer.ok == true
		if called and type(answer) == "table" then
			apply(answer.state)
		end
		render()
		toast(if type(answer) == "table" then answer.message else Cfg.texts.failed, if ok then "success" else "error")
		sound(if ok then "purchase" else "error")
	end

	--- Knopf auf einem Ding, das man schon hat.
	local function use(item)
		if RIDES[item.id] then
			handle.close()
			ctx.callController("ChristmasRideController", "toggle", item.id)
		elseif item.id == "Trail" then
			local called, on = ctx.Remotes.invoke("ChristmasItems", "SetTrail", not trailOn())
			if not called then
				toast(Cfg.texts.failed, "error")
			elseif type(on) == "boolean" then
				toast(if on then "Christmas Trail is on." else "Christmas Trail is off.", "info")
			end
			render()
		else
			toast("You can change your frame in your inventory.", "info")
		end
	end

	--- Kauf-Klick: Fehlbetrag sofort sagen, teure Dinge einmal nachfragen.
	local function press(item)
		if busy or state == nil then
			return
		end
		if item.once and owns(item.id) then
			use(item)
			return
		end
		if item.kind == "robux" then
			local product, ready = robuxProduct(item)
			if ready then
				ctx.purchase.buy({ key = product.key, kind = "product", displayName = product.displayName, priceRobux = product.priceRobux })
			else
				toast("Coming soon!", "info")
			end
			return
		end
		local missing = item.price - presents()
		if missing > 0 then
			toast((string.gsub(Cfg.texts.notEnough, "{missing}", UI.integer(missing))), "error")
			sound("error")
		elseif item.once and item.price > 0 then
			UI.confirm({
				title = item.name, icon = PRESENT, family = "christmas", yesText = "Buy", noText = "Cancel",
				text = `Buy {item.name} for {UI.integer(item.price)} presents?`,
				onYes = function()
					buy(item.id)
				end,
			})
		else
			buy(item.id)
		end
	end

	--- Preisknopf mit Geschenk. Frischt sich in refreshers auf.
	local function priceButton(parent, item, size, props)
		local robux = item.kind == "robux"
		local free = item.price == 0
		local ready = robux and select(2, robuxProduct(item))
		local label = if robux then (if ready then Parts.robux(item.priceRobux) else "Coming soon") elseif free then "Free" else UI.integer(item.price)
		local button = UI.button({
			parent = parent, name = "Buy", text = label, icon = if robux then "robux" else PRESENT, color = "confirm", size = size, zIndex = 8,
			position = props.position, anchor = props.anchor, sound = "click", onClick = function()
				press(item)
			end,
		})
		table.insert(refreshers, function()
			if item.once and owns(item.id) then
				local isTrail = item.id == "Trail"
				local on = isTrail and trailOn()
				button.setText(if RIDES[item.id] then "Ride" elseif on then "On" elseif isTrail then "Off" else "Owned")
				button.setColor(if RIDES[item.id] then "info" elseif isTrail and not on then "inactive" else "amber")
			else
				button.setText(label)
				button.setColor(if robux then (if ready then "robux" else "inactive") elseif presents() >= item.price and not busy then "confirm" else "inactive")
			end
		end)
		return button
	end

	---------------------------------------------------------------------------
	-- Bilder nacheinander zeichnen, damit das Öffnen am Handy nicht stockt
	---------------------------------------------------------------------------
	local function picture(view, make, yaw, pitch, aspect, zoom)
		table.insert(pictures, function()
			if view.Parent then
				local ok, model = pcall(make)
				if ok and typeof(model) == "Instance" then
					show(view, model, yaw, pitch, aspect, zoom)
				end
			end
		end)
	end
	local function drawPictures(instant)
		if picturing then
			return
		end
		picturing = true
		while #pictures > 0 do
			local job = table.remove(pictures, 1)
			job()
			if not instant then
				task.wait()
			end
		end
		picturing = false
	end

	---------------------------------------------------------------------------
	-- Chancen-Tafel (Knopf "Odds" wie bei den anderen Eiern)
	---------------------------------------------------------------------------
	local function showOdds()
		local sheet = Parts.sheet({ name = "ChristmasOdds", title = "Odds", icon = "eggRare", family = "christmas", size = Vector2.new(520, 380) })
		local egg = Cfg.eggFor(world())
		local animal = if egg == Cfg.dragonEgg then "dragon" else "dino"
		Parts.line(sheet.list, `{egg.displayName}: 1 {animal} per egg`, 1, { title = true, size = 22 })
		local rows = {}
		for _, d in egg.dinos do
			table.insert(rows, { id = d.rarity, name = d.name, values = { percentText(d.percent) } })
		end
		Parts.oddsTable(sheet.list, rows, { "Chance" }, 2)
		Parts.line(sheet.list, `Christmas {animal}s grow with you: their power always matches the newest {if animal == "dragon" then "dragon island" else "world"} you opened. After a rebirth they keep their size, only their level starts over.`, 50)
	end

	---------------------------------------------------------------------------
	-- Aufbau der Liste
	---------------------------------------------------------------------------
	--- Überschrift mit Zuckerstangen-Linien links und rechts
	local function heading(text, order)
		local row = UI.new("Frame", { Name = "Heading", LayoutOrder = order, Size = UDim2.new(1, -4, 0, 28) }, scroll)
		fitText({
			Name = "Text", text = text, font = "title", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 200, 1, 0),
			textStroke = 2.6, ZIndex = 4,
		}, row, 26)
		for _, side in { 0, 1 } do
			local line = UI.new("Frame", {
				Name = "Candy", AnchorPoint = Vector2.new(side, 0.5), Position = UDim2.fromScale(side, 0.5), Size = UDim2.new(0.5, -110, 0, 8),
				BackgroundColor3 = WHITE, corner = 999, stroke = { color = C.outline, thickness = 2 }, ZIndex = 3,
			}, row)
			local stripes = {}
			local n = 9 -- Streifen, harte Kanten (höchstens 20 Stützpunkte)
			for i = 0, n - 1 do
				local color = if i % 2 == 0 then hex("#E3303B") else WHITE
				table.insert(stripes, ColorSequenceKeypoint.new(i / n, color))
				table.insert(stripes, ColorSequenceKeypoint.new(if i == n - 1 then 1 else (i + 1) / n - 0.002, color))
			end
			UI.new("UIGradient", { Color = ColorSequence.new(stripes) }, line)
		end
	end

	local function card(parent, colors, props)
		local p = { BackgroundColor3 = WHITE, corner = 14, gradient = colors, stroke = { color = C.outline, thickness = 3 }, ZIndex = 2 }
		for key, value in props do
			p[key] = value
		end
		return UI.new("Frame", p, parent)
	end

	local function buildEgg(width, compact)
		local item = Cfg.shopById.Egg
		local content = Cfg.eggFor(world())
		local eggW = if compact then 150 else 232
		local base = Vector2.new(UI.Theme.sizes.cardWidth, UI.Theme.sizes.cardHeight)
		local cardW = math.min(124, math.floor((width - eggW - 26) / 5) - 8)
		if compact then -- am Handy sollen die Chancen ohne Scrollen zu sehen sein
			local room = win.size().Y - UI.Theme.sizes.headerHeightCompact - 16 - 38 - 14 - 92
			cardW = math.clamp(math.floor(room * base.X / base.Y), math.min(74, cardW), cardW)
		end
		local scale = cardW / base.X
		local cardH = math.floor(base.Y * scale)
		-- oben: Lichterkette, Titel, grosses Band "They grow with you", dann die Karten
		local headY, bandY, bandH = if compact then 7 else 21, if compact then 29 else 48, if compact then 24 else 42
		local cardY = bandY + bandH + (if compact then 5 else 8)
		local height = cardY + cardH + (if compact then 34 else 46)
		local hero = card(scroll, { top = hex("#101B4F"), bottom = hex("#4C82D0") }, { Name = "Egg", LayoutOrder = 1, Size = UDim2.new(1, -4, 0, height) })
		winterNight(hero, 7, if compact then 24 else 34)
		festive(hero, width - 4, height, compact, anims)
		goldStroke(hero, 3)
		local buyH = if compact then 42 else 50
		local artY = headY + (if compact then 26 else 28)
		local eggH = height - buyH - artY - 12
		-- grosser Mond hinter dem Ei, atmet leicht
		local moonAt, moonD = UDim2.fromOffset(eggW / 2 + 5, artY + eggH * 0.46), math.min(eggH, eggW - 20)
		for i, m in { { 1.12, 0.86, "#FFE7A8" }, { 0.96, 0.76, "#FFE7A8" }, { 0.8, 0.2, "#FFF3CF" } } do
			local moon = UI.new("Frame", {
				Name = "Moon", AnchorPoint = Vector2.new(0.5, 0.5), Position = moonAt, Size = UDim2.fromOffset(moonD * m[1], moonD * m[1]), BackgroundColor3 = hex(m[3]),
				BackgroundTransparency = m[2], corner = 999, ZIndex = 4,
			}, hero)
			if i < 3 then
				table.insert(anims, function(t)
					local d = moonD * m[1] * (1 + 0.04 * math.sin(t * 1.6 + i))
					moon.Size = UDim2.fromOffset(d, d)
				end)
			end
		end
		local egg = viewport(hero, { Name = "EggArt", Position = UDim2.fromOffset(6, artY), Size = UDim2.fromOffset(eggW - 2, eggH) })
		picture(egg, function()
			return eggScene(compact, content.model)
		end, 10, 0.2, (eggW - 2) / eggH, 0.98)
		fitText({
			Name = "Title", text = content.displayName, font = "title", Position = UDim2.fromOffset(12, headY - 1), Size = UDim2.fromOffset(eggW - 14, if compact then 26 else 30), ZIndex = 8, color = GOLD, textStroke = 2.6,
		}, hero, 28)
		priceButton(hero, item, Vector2.new(eggW - 24, buyH), { position = UDim2.new(0, 14, 1, -buyH - 10) })
		-- Dinos mit Chancen
		local x0 = eggW + 12
		fitText({
			Name = "Text", text = Cfg.eggText(world()), font = "title", align = "Left", Position = UDim2.fromOffset(x0 + 2, headY), Size = UDim2.new(1, -x0 - 116, 0, if compact then 19 else 23), ZIndex = 6, textStroke = 2,
		}, hero, 20)
		UI.button({
			parent = hero, name = "Odds", text = "Odds", color = "info", size = Vector2.new(88, if compact then 22 else 28), anchor = Vector2.new(1, 0),
			position = UDim2.new(1, -12, 0, if compact then 5 else 18), zIndex = 8, textSize = if compact then 14 else 17, onClick = showOdds,
		})
		-- 22.12.2026 (Wunsch des Nutzers): gross und klar, dass die Dinos mitwachsen
		local band = UI.new("Frame", {
			Name = "Grow", Position = UDim2.fromOffset(x0 + 2, bandY), Size = UDim2.new(1, -x0 - 14, 0, bandH), BackgroundColor3 = WHITE, corner = 10, ZIndex = 6,
			stroke = { color = C.outline, thickness = 2.5 }, gradient = { top = hex("#F2505B"), bottom = hex("#B01524") }, ClipsDescendants = true,
		}, hero)
		local shine = UI.new("Frame", { Name = "Shine", Size = UDim2.fromScale(0.16, 1), BackgroundColor3 = WHITE, ZIndex = 6 }, band)
		UI.new("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		}, shine)
		table.insert(anims, function(t)
			shine.Position = UDim2.fromScale(-0.2 + (t % 3.2) / 1.1, 0)
		end)
		-- wachsende Balken als Zeichen
		local barW = if compact then 5 else 8
		for i = 1, 4 do
			local bar = UI.new("Frame", {
				Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10 + (i - 1) * (barW + 3), 1, -6), Size = UDim2.new(0, barW, 0.16 + i * 0.145, 0), BackgroundColor3 = WHITE, corner = 3, ZIndex = 7,
				stroke = { color = C.outline, thickness = 1.5 }, gradient = { top = hex("#FFF0A0"), bottom = GOLD_DARK },
			}, band)
			table.insert(anims, function(t)
				local grow = math.clamp((t % 2.4) * 3 - (i - 1) * 0.6, 0, 1)
				bar.Size = UDim2.new(0, barW, (0.16 + i * 0.145) * (0.35 + 0.65 * grow), 0)
			end)
		end
		local textX = 18 + 4 * (barW + 3)
		fitText({
			Name = "Big", text = "THEY GROW WITH YOU!", font = "title", align = "Left", color = GOLD, Position = UDim2.new(0, textX, 0.06, 0), Size = UDim2.new(0.52, -textX, 0.88, 0),
			TextWrapped = false, ZIndex = 8, textStroke = 2.6,
		}, band, 30)
		fitText({
			Name = "Small", text = "Stronger in every new world!", font = "title", align = "Right", Position = UDim2.new(0.53, 0, 0.12, 0), Size = UDim2.new(0.47, -12, 0.76, 0),
			TextWrapped = false, ZIndex = 8, textStroke = 2,
		}, band, 21)
		local step = (width - 4 - x0 - 12) / 5
		for i, dino in content.dinos do
			local holder = UI.new("Frame", {
				Name = dino.id, Position = UDim2.fromOffset(x0 + (i - 1) * step + (step - cardW) / 2, cardY), Size = UDim2.fromOffset(base.X, base.Y), ZIndex = 5,
			}, hero)
			UI.new("UIScale", { Scale = scale }, holder)
			local c = UI.card({ parent = holder, item = { dinoId = dino.id, name = dino.name, rarity = dino.rarity, frame = false } })
			Parts.fitRarity(c)
			local chip = UI.new("Frame", {
				Name = "Chance", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x0 + (i - 0.5) * step, cardY + cardH + 5),
				Size = UDim2.fromOffset(math.min(cardW, 86), if compact then 22 else 28), BackgroundColor3 = WHITE, corner = 999, ZIndex = 7,
				gradient = { top = hex("#FFE98A"), bottom = hex("#FFB42E") }, stroke = { color = C.outline, thickness = 2 },
			}, hero)
			fitText({ Name = "Percent", text = percentText(dino.percent), font = "number", Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.9, 0.84), ZIndex = 8 }, chip, 20)
		end
	end

	local function buildPotions(compact)
		local row = UI.new("Frame", { Name = "Potions", LayoutOrder = 3, Size = UDim2.new(1, -4, 0, if compact then 66 else 82) }, scroll)
		local index = 0
		for _, item in Cfg.shop do
			if item.kind == "rewards" then
				index += 1
				local cell = card(row, GREEN, { Name = item.id, Position = UDim2.new((index - 1) / 3, if index > 1 then 4 else 0, 0, 0), Size = UDim2.new(1 / 3, if index == 2 then -8 else -4, 1, 0) })
				goldStroke(cell, 2)
				local art = if compact then 42 else 60
				UI.icon(POTION_ICONS[item.id] or "potion", art, cell, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 5 })
				local buyW = if compact then 70 else 96
				local textW = -(art + buyW + 24)
				fitText({ Name = "Title", text = item.name, font = "title", align = "Left", Position = UDim2.new(0, art + 10, 0.13, 0), Size = UDim2.new(1, textW, 0.4, 0), ZIndex = 5, textStroke = 2 }, cell, 20)
				fitText({ Name = "Text", text = item.text, align = "Left", Position = UDim2.new(0, art + 10, 0.55, 0), Size = UDim2.new(1, textW, 0.3, 0), ZIndex = 5, textStroke = 1.4 }, cell, 15)
				priceButton(cell, item, Vector2.new(buyW, if compact then 40 else 46), { anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -10, 0.5, 0) })
			end
		end
	end

	--- Bild eines Dings rechts in seiner Karte
	local function drawArt(item, art, w, h)
		glow(art, UDim2.fromScale(0.5, 0.52), h * 1.05, if item.id == "Trail" then hex("#8FE3FF") else GOLD)
		if item.kind == "frame" then
			local base = Vector2.new(UI.Theme.sizes.cardWidth, UI.Theme.sizes.cardHeight)
			local holder = UI.new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(base.X, base.Y), Rotation = 5, ZIndex = 5 }, art)
			UI.new("UIScale", { Scale = (h - 26) / base.Y }, holder)
			UI.card({ parent = holder, item = { dinoId = "SantaRex", name = "Santa Rex", rarity = "Secret", frame = "Christmas" } })
			return
		end
		local view = viewport(art, { Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -14) })
		local aspect = w / (h - 14)
		if item.id == "Sleigh" then
			picture(view, function()
				return Models.sleighTeam(RIDES.Sleigh.team, not win.compact())
			end, -66, 0.26, aspect)
		elseif item.id == "DragonSleigh" then
			picture(view, function()
				local module = Modules:FindFirstChild(RIDES.DragonSleigh.module)
				return if module then (require(module) :: any).display(win.compact()) else Models.sleigh()
			end, -60, 0.26, aspect)
		elseif item.id == "Reindeer" then
			picture(view, function()
				return Models.reindeer(false)
			end, -58, 0.16, aspect)
		else
			-- Spur: Dino mit Schneeflocken und Lichtern hinter sich
			view.Position, view.Size = UDim2.new(0.3, 0, 0, 6), UDim2.new(0.7, 0, 1, -18)
			picture(view, function()
				return (require(Modules.DinoBuilder) :: any).build("Triceratops", { variant = "None", scale = 1, detail = "low", animated = false, castShadow = false })
			end, -76, 0.14, (w * 0.7) / (h - 18))
			local random = Random.new(4)
			for i = 1, 15 do
				local x = i / 15 * 0.52
				local size = random:NextInteger(7, 11) * (0.55 + i / 24)
				local place = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.66 + random:NextNumber(-0.24, 0.2)), ZIndex = 4 }
				if i % 2 == 0 then
					place.Size, place.BackgroundColor3, place.corner = UDim2.fromOffset(size, size), LIGHTS[i // 2 % #LIGHTS + 1], 999
					place.stroke = { color = WHITE, thickness = 1.5, transparency = 0.35 }
					UI.new("Frame", place, art)
				else
					place.text, place.size, place.textStroke = "❄", size * 2.2, false
					place.Size = UDim2.fromOffset(size * 2.4, size * 2.4)
					UI.text(place, art)
				end
			end
		end
	end

	--- Karte eines Dings, das für immer bleibt. big = breite Karte
	local function buildThing(parent, item, x, y, w, h, compact, big)
		local cell = card(parent, NIGHT, { Name = item.id, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
		winterNight(cell, 11 + (item.price or item.priceRobux), if compact then 18 else 26)
		goldStroke(cell, 3)
		local artW = math.floor(w * (if big then 0.64 else 0.47))
		local art = UI.new("Frame", { Name = "Art", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(artW, h - 8), ZIndex = 4 }, cell)
		drawArt(item, art, artW, h - 8)
		local textW = w - artW - 14
		local titleH = if big and not compact then 34 else 26
		fitText({ Name = "Title", text = item.name, font = "title", align = "Left", Position = UDim2.fromOffset(14, 9), Size = UDim2.fromOffset(textW + 18, titleH), ZIndex = 7, color = GOLD, textStroke = 2.6 }, cell, if big and not compact then 30 else 23)
		local buyH = if compact then 38 else 46
		fitText({
			Name = "Text", text = item.text, align = "Left", TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 11 + titleH),
			Size = UDim2.fromOffset(textW, h - titleH - buyH - 28), ZIndex = 7, textStroke = 1.8,
		}, cell, if big and not compact then 20 else 17)
		local product = if item.kind == "frame" then PRODUCT else nil
		local buyW = math.min(textW, if big then 190 else 150)
		if product then
			buyW = math.floor((textW + 24) / 2)
		end
		priceButton(cell, item, Vector2.new(buyW, buyH), { position = UDim2.new(0, 13, 1, -buyH - 11) })
		if product then
			local robux = UI.button({
				parent = cell, name = "Robux", text = Parts.robux(product.priceRobux), icon = "robux", color = "robux", size = Vector2.new(buyW, buyH), zIndex = 8,
				position = UDim2.new(0, 13 + buyW + 6, 1, -buyH - 11), sound = "buy",
				onClick = function()
					ctx.purchase.buy({ key = product.key, kind = "product", displayName = product.displayName, priceRobux = product.priceRobux })
				end,
			})
			table.insert(refreshers, function()
				robux.button.Visible = not owns(item.id)
			end)
		end
	end

	local function buildForever(width, compact)
		-- Oben der Schlitten über die ganze Breite, darunter je drei: Rentier, Spur, Rahmen. Neue Dinge kommen darunter dazu.
		local order = { Sleigh = 1, DragonSleigh = 1, Reindeer = 2, Trail = 3, Frame = 4 }
		local world = if player then Rides.worldOf(player) else "dino"
		local items = {}
		for _, item in Cfg.shop do
			if item.once and (item.world == nil or item.world == world) then
				table.insert(items, item)
			end
		end
		table.sort(items, function(a, b)
			return (order[a.id] or 9) < (order[b.id] or 9)
		end)
		local gap = 8
		local total = width - 4
		local h1, h2 = if compact then 142 else 186, if compact then 124 else 148
		local rows = 1 + math.ceil((#items - 1) / 3)
		local grid = UI.new("Frame", { Name = "Forever", LayoutOrder = 5, Size = UDim2.new(1, -4, 0, h1 + (rows - 1) * (h2 + gap)) }, scroll)
		for i, item in items do
			if i == 1 then
				buildThing(grid, item, 0, 0, total, h1, compact, true)
			else
				local row, column = (i - 2) // 3, (i - 2) % 3
				local w = math.floor((total - 2 * gap) / 3)
				buildThing(grid, item, column * (w + gap), h1 + gap + row * (h2 + gap), w, h2, compact, false)
			end
		end
	end

	local function build()
		local size = win.size()
		local compact = win.compact()
		local pad = if compact then 8 else 12
		local width = size.X - 2 * pad - 4 - 8 - 12 -- Körper minus Scrollbalken und Rand der Liste
		local key = `{width}|{size.Y}|{compact}|{if player then Rides.worldOf(player) else ""}`
		if key == built then
			return
		end
		built = key
		table.clear(refreshers)
		table.clear(pictures)
		table.clear(anims)
		UI.clear(scroll)
		top.Size = UDim2.new(1, 0, 0, if compact then 34 else 40)
		local y = if compact then 38 else 46
		scroll.Position, scroll.Size = UDim2.fromOffset(0, y), UDim2.new(1, 0, 1, -y)
		buildEgg(width, compact)
		heading("Potions", 2)
		buildPotions(compact)
		heading("Yours forever", 4)
		buildForever(width, compact)
	end

	function render()
		walletText.Text = if state then UI.integer(presents()) else "…"
		tick()
		local over = state ~= nil and state.active ~= true
		local ready = state ~= nil and not over
		note.Visible = not ready
		scroll.Visible = ready
		noteText.Text = if over then Cfg.texts.notActive .. "\nYour items stay yours!" elseif failed then "The shop could not be loaded." else "Loading …"
		if retry then
			retry.button.Visible = failed and state == nil
		end
		if ready then
			build()
			for _, refresh in refreshers do
				refresh()
			end
		end
	end

	local function load()
		failed = false
		render()
		local called, answer = ctx.Remotes.invoke("Christmas", "GetState")
		if called and type(answer) == "table" and answer.presents ~= nil then
			apply(answer)
		elseif called and type(answer) == "table" and type(answer.state) == "table" then
			apply(answer.state) -- zu schnell gefragt: der Zustand kommt trotzdem mit
		elseif state == nil then
			failed = true
		end
		render()
		drawPictures()
	end
	retry = UI.button({
		parent = note, name = "Retry", text = "Try again", color = "confirm", size = Vector2.new(180, 48), anchor = Vector2.new(0.5, 0), position = UDim2.fromScale(0.5, 0.58), zIndex = 9,
		onClick = function()
			task.spawn(load)
		end,
	})
	retry.button.Visible = false

	---------------------------------------------------------------------------
	local function refreshOpen()
		if win.isOpen() then
			render()
			drawPictures()
		end
	end
	ctx.Remotes.listen("Christmas", "State", function(newState)
		apply(newState)
		refreshOpen()
	end)
	if player then
		player:GetAttributeChangedSignal(TRAIL_OFF):Connect(refreshOpen)
		player:GetAttributeChangedSignal("InDrachenwelt"):Connect(refreshOpen) -- 22.12.2026: Welt gewechselt, anderes Ei
	end
	win.onResize(refreshOpen)

	--- Für die Vorschau im Edit-Modus.
	handle.render = function(newState)
		apply(newState)
		render()
		drawPictures(true)
	end

	handle.open = function()
		win.open()
		sound("shopOpen")
		task.spawn(load)
		if animating == nil then
			local last = 0
			animating = RunService.Heartbeat:Connect(function()
				if not win.isOpen() then
					animating:Disconnect()
					animating = nil
					return
				end
				local now = os.clock()
				if now - last >= 1 / 30 then
					last = now
					for _, move in anims do
						move(now)
					end
				end
			end)
		end
		if clock == nil then
			clock = task.spawn(function()
				while win.isOpen() do
					tick()
					task.wait(5)
				end
				clock = nil
			end)
		end
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
