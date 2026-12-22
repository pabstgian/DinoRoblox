--!nonstrict
-- MeteorEventController/Alert. Die Uhr kommt immer vom Server. Nach dem
-- Einschlag weicht die grosse Ansage einer kompakten Restzeit oben rechts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cfg = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MeteorEvent"))
local Theme = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme"))
local Alert = {}

local W, H = 534, 100
local MINI_W, MINI_H = 254, 52
local INTRO_SECONDS = 5
local END_SECONDS = 4
local NOTICE_SCALE: number = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any
--- Im Kampf sitzt die kleine Anzeige links unter der eigenen Leiste (oben Mitte ist die Kampfuhr, rechts der Gegner).
local BATTLE_POS = UDim2.new(0, 26, 0.34, 0)
local BATTLE_POS_LOW = UDim2.new(0, 26, 0.62, 0) -- Handy: unter den Reserve-Dinos
local BATTLE_ANCHOR = Vector2.new(0, 0)
local TOP = 10 -- 19.12.2026 (Wunsch des Nutzers: Meldungen höher): vorher 19
local C = Theme.colors
local gold = Theme.families.amber
local ember = Theme.families.season
local rock = Color3.fromHex("4D3349")
local hot = Color3.fromHex("FF5326")
local peach = Color3.fromHex("FFFCC0")

local ui
local token = 0
local SoundController
local Countdown = require(game:GetService("ReplicatedStorage").Shared.Config.CountdownSounds)

local function sound(key, volume, pitch)
	if SoundController == nil then
		local ok, module = pcall(function()
			return require(script.Parent.Parent:WaitForChild("SoundController", 5))
		end)
		SoundController = if ok then module else false
	end
	if SoundController then
		pcall(SoundController.play, key, { volume = volume, pitch = pitch })
	end
end

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do
		i[k] = v
	end
	i.Parent = parent
	return i
end

local function tween(target, seconds, props, easing)
	TweenService:Create(target, TweenInfo.new(seconds, easing or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function box(parent, name, x, y, w, h, color, radius, z)
	local frame = new("Frame", {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or C.white,
		BackgroundTransparency = if color then 0 else 1,
		BorderSizePixel = 0,
		ZIndex = z,
	}, parent)
	if radius then
		new("UICorner", { CornerRadius = UDim.new(0, radius) }, frame)
	end
	return frame
end

local function outline(parent, width, color)
	return new("UIStroke", {
		Color = color or C.outline,
		Thickness = width,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, parent)
end

local function gradient(parent, top, bottom, rotation)
	return new("UIGradient", { Rotation = rotation or 90, Color = ColorSequence.new(top, bottom) }, parent)
end

local function label(parent, name, x, y, w, h, maxSize, thickness, align)
	local text = new("TextLabel", {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
		Font = Theme.fonts.title,
		TextColor3 = C.white,
		TextScaled = true,
		TextWrapped = false,
		Text = "",
		TextXAlignment = align or Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, parent)
	outline(text, thickness)
	new("UITextSizeConstraint", { MaxTextSize = maxSize }, text)
	return text
end

-- Eigene Meteorzeichnung. Die drei versetzten Flammen teilen eine
-- Silhouette, der Stein davor hat helle Bruchkanten und tiefe Krater.
local function meteor(parent)
	local art = box(parent, "Meteor", -21, -8, 112, 112, nil, nil, 8)
	local scale = new("UIScale", {}, art)
	local function streak(x, y, length, thickness, color, angle, z)
		local line = box(art, "Trail", x, y, length, thickness, color, thickness / 2, z)
		line.AnchorPoint = Vector2.new(0, 0.5)
		-- Gedreht wird um die Mitte der Fläche.
		local a = math.rad(angle)
		line.Position = UDim2.fromOffset(x + (math.cos(a) - 1) * length / 2, y + math.sin(a) * length / 2)
		line.Rotation = angle
		return line
	end
	local function disk(name, x, y, d, color, z)
		return box(art, name, x - d / 2, y - d / 2, d, d, color, d / 2, z)
	end
	for _, p in { { 16, 56, 60, 17 }, { 36, 66, 93, 23 }, { 54, 83, 54, 18 } } do
		local x, y, length, width = table.unpack(p)
		streak(x, y, length, width + 6, C.outline, -43, 1)
		local flame = streak(x, y, length - 3, width, C.white, -43, 2)
		gradient(flame, gold.bottom, ember.bottom, 0)
		streak(x, y, length - 12, width * 0.55, gold.top, -43, 3)
	end
	local corona = disk("Corona", 40, 69, 71, C.white, 2)
	gradient(corona, gold.top, hot)
	-- Die Kontur liegt hinter der Flamme, damit am Stein keine Naht entsteht.
	disk("Silhouette", 40, 69, 79, C.outline, 1)
	disk("Heat", 40, 69, 63, peach, 3)
	streak(44, 62, 52, 7, peach, -43, 3)
	local core = disk("Rock", 40, 69, 55, C.white, 4)
	gradient(core, Color3.fromHex("BB7063"), rock, 65)
	outline(core, 3)
	local facet = box(art, "Facet", 22, 48, 25, 10, ember.top, 5, 5)
	facet.Rotation = -26
	local shine = box(art, "Highlight", 25, 48, 15, 5, peach, 3, 6)
	shine.Rotation = -26
	for _, p in { { 30, 70, 16 }, { 52, 59, 11 }, { 47, 83, 8 } } do
		local x, y, d = table.unpack(p)
		disk("HotEdge", x, y + 2, d + 1, ember.top, 5)
		local pit = disk("Crater", x, y, d, C.white, 6)
		gradient(pit, C.outline, rock)
	end
	for _, p in { { 10, 29, 12 }, { 72, 12, 9 }, { 82, 83, 13 } } do
		local spark = streak(p[1], p[2], p[3], 5, gold.top, -43, 5)
		outline(spark, 2)
	end
	return art, scale
end

local function plate(gui, name, w, h, radius)
	local f = box(gui, name, 0, 0, w, h, C.white, radius, 1)
	f.Visible = false
	local scale = new("UIScale", {}, f)
	outline(f, 3.5)
	new("UIShadow", {
		Color = C.dim, Transparency = 0.35, Offset = UDim2.fromOffset(0, 5), BlurRadius = UDim.new(0, 9),
	}, f)
	local base = gradient(f, C.panelTop, C.panelBottom, 23)
	base.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ember.top),
		ColorSequenceKeypoint.new(0.12, ember.bottom),
		ColorSequenceKeypoint.new(0.28, C.seasonTop),
		ColorSequenceKeypoint.new(0.55, C.panelTop),
		ColorSequenceKeypoint.new(1, C.panelBottom),
	})
	local rim = box(f, "Rim", 1, 1, w - 2, h - 2, nil, radius - 1, 3)
	gradient(outline(rim, 2.5, C.white), gold.top, ember.top)
	if Theme.studs.enabled then
		local tileSize = Theme.studs.tile
		local pattern = new("ImageLabel", {
			Name = "Studs",
			BackgroundTransparency = 1,
			Image = Theme.studs.image,
			ImageTransparency = 0.82,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(tileSize, tileSize),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,
		}, f)
		new("UICorner", { CornerRadius = UDim.new(0, radius) }, pattern)
	end
	return f, scale
end

local function meter(parent, x, y, w, h)
	local track = box(parent, "Bar", x, y, w, h, C.dim, h / 2, 4)
	outline(track, 1.5, C.outline)
	local fill = box(track, "Fill", 0, 0, w, h, C.white, h / 2, 2)
	gradient(fill, gold.top, hot, 0)
	local sheen = box(fill, "Gloss", 0, 0, w, h / 2, C.white, h / 4, 2)
	sheen.Size = UDim2.fromScale(1, 0.45)
	sheen.BackgroundTransparency = 0.65
	return track, fill
end

-- Abstand in echten Pixeln unterhalb der Roblox-Leiste. Das Banner selbst
-- nutzt die freie Mitte der Leiste, die übrigen Fenster beginnen darunter.
local function updateInset(view, on)
	local bottom = view.gui.AbsolutePosition.Y + TOP + H * view.scale.Scale
	local inset = if on then math.max(0, math.ceil(bottom) + 10) else nil
	if view.playerGui:GetAttribute("DinosaurrMeteorInset") ~= inset then
		view.playerGui:SetAttribute("DinosaurrMeteorInset", inset)
	end
end

local function fit(view)
	local size = view.gui.AbsoluteSize
	if size.X < 1 then
		return
	end
	-- Die obere Mitte bleibt zwischen den Roblox-Knöpfen und der Aufgabenkarte.
	local width = math.max(size.X * 0.49, size.X - 380)
	view.scale.Scale = math.min(width / (W + 28), math.clamp(size.Y / 730, 0.65, 1.05)) * NOTICE_SCALE
	view.compactScale.Scale = math.clamp(size.X / 1300, 0.63, 1) * NOTICE_SCALE
	updateInset(view, view.gui.Enabled and view.phase and view.phase ~= "compact")
end

local function setHeadline(view, on)
	updateInset(view, on)
	if view.playerGui:GetAttribute("DinosaurrMeteorHeadline") ~= on then
		view.playerGui:SetAttribute("DinosaurrMeteorHeadline", on)
	end
end

--- 19.12.2026 (Wunsch des Nutzers): Im Kampf bleibt die kleine Restzeit sichtbar, sonst verpasst man das Event.
local function inBattle()
	local player = Players.LocalPlayer
	return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true
end

local function syncVisibility(view)
	local quiet = view.playerGui:GetAttribute("DinosaurrOverlayQuiet") == true
	local preview = view.playerGui:GetAttribute("DinosaurrEggPreview") == true
	local compact = view.phase == "compact"
	local shown = view.phase ~= nil and (not quiet or (compact and inBattle())) and not (compact and preview)
	view.gui.Enabled = shown
	setHeadline(view, shown and not compact)
end

local function build()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", {
		Name = "MeteorAlert",
		ResetOnSpawn = false,
		Enabled = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 45,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)
	local frame, scale = plate(gui, "Panel", W, H, 21)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	local title = label(frame, "Title", 85, 7, 350, 37, 34, 3.2)
	gradient(title, peach, gold.top)
	local sub = label(frame, "Sub", 86, 46, 350, 23, 19, 2)
	local bar, fill = meter(frame, 86, 78, 350, 10)
	local badge = box(frame, "CountBadge", W - 50, H / 2, 73, 73, C.white, 19, 6)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	local countShade = gradient(badge, gold.top, gold.bottom)
	outline(badge, 3.5)
	local edge = box(badge, "Rim", 3, 3, 67, 67, nil, 16, 2)
	outline(edge, 2, C.white).Transparency = 0.54
	local countScale = new("UIScale", {}, badge)
	local count = label(badge, "Count", 5, 6, 63, 57, 54, 4, Enum.TextXAlignment.Center)

	local mini, miniScale = plate(gui, "Compact", MINI_W, MINI_H, 14)
	mini.AnchorPoint = Vector2.new(1, 0)
	local compactTitle = label(mini, "Title", 49, 5, 125, 25, 21, 2.3)
	compactTitle.Text = Cfg.texts.compactTitle or "METEORITES"
	local time = label(mini, "Time", MINI_W - 78, 3, 65, 29, 25, 2.5, Enum.TextXAlignment.Right)
	time.TextColor3 = gold.top
	local _, miniFill = meter(mini, 49, 35, MINI_W - 62, 7)
	local art, artScale = meteor(frame)

	local view = {
		playerGui = playerGui, gui = gui,
		frame = frame, scale = scale, title = title, sub = sub, art = art, artScale = artScale,
		countBadge = badge, count = count, countScale = countScale, countShade = countShade, bar = bar, fill = fill,
		compact = mini, compactScale = miniScale, compactTime = time, compactFill = miniFill,
	}
	fit(view)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fit(view)
	end)
	local function refresh()
		syncVisibility(view)
	end
	local focus = playerGui:GetAttributeChangedSignal("DinosaurrOverlayQuiet"):Connect(refresh)
	local preview = playerGui:GetAttributeChangedSignal("DinosaurrEggPreview"):Connect(refresh)
	gui.Destroying:Connect(function()
		focus:Disconnect()
		preview:Disconnect()
		if ui == view then
			token += 1
			setHeadline(view, false)
			ui = nil
		end
	end)
	return view
end

-- Auch beim späten Beitritt direkt die aktuelle Phase zeigen.
local function phaseAt(now, impactAt, rainEnds)
	if now < impactAt then
		return "warn"
	elseif now < rainEnds then
		return if now < impactAt + INTRO_SECONDS then "rain" else "compact"
	elseif now < rainEnds + END_SECONDS then
		return "over"
	end
	return nil
end

local function present(view, phase)
	local wasHeadline = view.phase ~= nil and view.phase ~= "compact"
	view.phase = phase
	local compact = phase == "compact"
	local warn = phase == "warn"
	local over = phase == "over"
	view.frame.Visible = not compact
	view.compact.Visible = compact
	view.art.Parent = if compact then view.compact else view.frame
	view.artScale.Scale = if compact then 0.56 else 1
	view.art.Position = if compact then UDim2.fromOffset(-12, -6) else UDim2.fromOffset(-21, -8)
	if compact then
		view.compact.Position = UDim2.new(1, MINI_W + 40, 0, 9)
		local rest = if not inBattle() then UDim2.new(1, -12, 0, 9)
			elseif view.gui.AbsoluteSize.Y < 520 then BATTLE_POS_LOW else BATTLE_POS
		view.compact.AnchorPoint = if inBattle() then BATTLE_ANCHOR else Vector2.new(1, 0)
		view.compact.Position = if inBattle() then rest - UDim2.fromOffset(MINI_W + 60, 0) else view.compact.Position
		tween(view.compact, 0.32, { Position = rest })
	else
		view.countBadge.Visible = warn
		view.bar.Visible = not over
		local width = if warn then 350 else W - 110
		view.bar.Size = UDim2.fromOffset(width, 10)
		view.title.Size = UDim2.fromOffset(width, 37)
		view.sub.Size = UDim2.fromOffset(width, 23)
		view.title.Position = UDim2.fromOffset(85, if over then 14 else 7)
		view.sub.Position = UDim2.fromOffset(86, if over then 57 else 46)
		if warn then
			view.title.Text = Cfg.texts.warnTitle or "METEOR SHOWER!"
			view.sub.Text = "First one to the crater gets the loot!"
		elseif over then
			view.title.Text = "SHOWER OVER!"
			view.sub.Text = "The loot stays in the craters a little longer."
		else
			view.title.Text = Cfg.texts.rainTitle or "METEOR SHOWER"
			view.sub.Text = "Run to the craters and grab the loot!"
		end
		if not wasHeadline then
			view.frame.Position = UDim2.new(0.5, 0, 0, -150)
		end
		tween(view.frame, 0.32, { Position = UDim2.new(0.5, 0, 0, TOP) })
	end
	syncVisibility(view)
end

function Alert.show(info)
	if type(info) ~= "table" or type(info.impactAt) ~= "number" then
		return
	end
	local startsAt = tonumber(info.startsAt) or Workspace:GetServerTimeNow()
	local impactAt = info.impactAt
	local rainEnds = tonumber(info.rainEndsAt) or impactAt + (Cfg.rainSeconds or 120)
	if ui == nil or ui.gui.Parent == nil then
		ui = build()
	end
	token += 1
	local my, view = token, ui

	task.spawn(function()
		local lastSecond
		local first = true
		local seen, lastTick, lastBattle = 0, os.clock(), nil
		while my == token and view.gui.Parent do
			local now = Workspace:GetServerTimeNow()
			local phase = phaseAt(now, impactAt, rainEnds)
			if phase == nil then
				break
			end
			-- 19.12.2026: `look` = was gezeigt wird. Im Kampf nur die kleine Anzeige. Wer die grosse Ansage verpasst hat
			-- (Kampf, offenes Fenster), sieht sie danach noch INTRO_SECONDS lang.
			local clock = os.clock()
			local dt = clock - lastTick
			lastTick = clock
			local battle = inBattle()
			local headline = view.gui.Enabled and view.phase ~= nil and view.phase ~= "compact"
			if headline and not first then
				seen += dt
			end
			local look = phase
			if battle then
				look = "compact"
			elseif phase == "compact" and seen < INTRO_SECONDS then
				look = "rain"
			end
			if first or look ~= view.phase or battle ~= lastBattle then
				lastBattle = battle
				present(view, look)
				if first and phase == "warn" and view.gui.Enabled then
					sound("mythicRumble", 0.8)
				end
				first = false
				lastSecond = nil
			end
			local warn = phase == "warn"
			local left = (if warn then impactAt else rainEnds) - now
			local duration = if warn then impactAt - startsAt else rainEnds - impactAt
			local second = math.ceil(left)
			if second ~= lastSecond then
				lastSecond = second
				if look == "compact" then
					view.compactTime.Text = string.format("%d:%02d", math.max(second, 0) // 60, math.max(second, 0) % 60)
				elseif warn then
					view.count.Text = tostring(second)
					view.countShade.Color = Theme.sequence(if second <= 3 then ember else gold)
					if view.gui.Enabled then
						view.countScale.Scale = 1.1
						tween(view.countScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
						Countdown.play("meteor", second, sound) -- Klang: Config/CountdownSounds
					end
				end
			end
			if phase ~= "over" then
				local fill = if look == "compact" then view.compactFill else view.fill
				fill.Size = UDim2.fromScale(math.clamp(left / math.max(duration, 1), 0, 1), 1)
			end
			if look == "compact" or phase == "over" then
				task.wait(0.1)
			else
				RunService.Heartbeat:Wait()
			end
		end
		if my ~= token or view.gui.Parent == nil then
			return
		end
		tween(view.frame, 0.25, { Position = UDim2.new(0.5, 0, 0, -150) })
		task.wait(0.26)
		if my == token and view.gui.Parent then
			view.phase = nil
			syncVisibility(view)
		end
	end)
end

return Alert
