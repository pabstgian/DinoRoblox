--!nonstrict
--[[
	ShopFxController/Banner.luau – grosse Server-Ansagen (Shop-Ausbau 08.12.2026).

	Monetization.Announcement (Server -> alle): { kind = "serverLuck" | "meteorNuke", title, subtitle, buyerName,
	buyerUserId, multiplier, seconds, serverTime }. title/subtitle kommen fertig vom Server; fehlen sie, baut das
	Banner sie aus Config/Monetization.texts.

	- Eigenes ScreenGui "ServerAnnouncements", DisplayOrder Config/Monetization `ui.bannerDisplayOrder` (40, Band
	  "Ansagen" 40–49: über Kampf-UI, unter Toasts 100). Nichts darin ist klickbar und nichts fängt Eingaben ab
	  (Active = false, keine Knöpfe).
	- Eine gemeinsame Fläche für Server- und Zieh-Ansagen. Bei offenem Menü,
	  laufender Schlüpfszene oder grosser Meteorwarnung wartet die Ansage.
	- Im Kampf (Spieler-Attribut "InBattle") kleiner und ganz oben, damit es den Kampf nicht verdeckt.
	- Sound beim Erscheinen über den Rückruf `onShow` (ShopFxController spielt Monetization.sounds.serverLuck).

	    Banner.init({ displayOrder = 40, seconds = 6, onShow = function(entry) end })
	    Banner.push(payload)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local Theme = Kit.Theme
local TopLift = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript)
local NOTICE_SCALE: number = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any

local Monetization = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else {}
end)()

local Banner = {}

--- Offene Werte (Standard, leicht änderbar).
Banner.Settings = {
	width = 614,
	height = 102,
	top = 0.015,
	battleScale = 0.57,
	battleTop = 0.01,
	fadeSeconds = 0.2,
	maxAge = 36,
	--- Höchstens so viele Ansagen warten; ältere fallen weg.
	maxQueue = 6,
	--- Ersatz, falls Config/Monetization.ui fehlt.
	displayOrder = 40,
	seconds = 6,
	styles = {
		serverLuck = { family = Theme.families.green, icon = "luckBoost" },
		meteorNuke = { family = Theme.families.progress, icon = "meteor" },
		default = { family = Theme.families.blue, icon = "info" },
	},
}

local S = Banner.Settings
local localPlayer = Players.LocalPlayer

local options: { [string]: any } = {}
local queue: { any } = {}
local running = false
local screen: ScreenGui? = nil
local playerGui = localPlayer:WaitForChild("PlayerGui")

---------------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------------
local FALLBACK_TEXTS = {
	serverLuckAnnounce = "{name} bought server luck {multiplier}!",
	serverLuckAnnounceSub = "Everyone on the server: {multiplier} luck for {minutes} min.",
	meteorAnnounce = "{name} launched a Meteor Nuke!",
	meteorAnnounceSub = "All dinos turn to stone for a moment. Then: {multiplier} luck for everyone for {minutes} min.",
}

local function fill(key: string, values: { [string]: any }): string
	local texts = if type(Monetization.texts) == "table" then Monetization.texts else {}
	local template = texts[key]
	if type(template) ~= "string" or template == "" then
		template = FALLBACK_TEXTS[key] or ""
	end
	return (string.gsub(template, "{(%w+)}", function(name: string): string
		local value = values[name]
		if value == nil then
			return "{" .. name .. "}"
		end
		return tostring(value)
	end))
end

local function multText(value: any): string
	local n = tonumber(value)
	if n == nil then
		return ""
	end
	return "×" .. (if n == math.floor(n) then tostring(math.floor(n)) else string.format("%.1f", n))
end

local function texts(entry: any): (string, string)
	local name = if type(entry.buyerName) == "string" and entry.buyerName ~= "" then entry.buyerName else "Someone"
	local title = if type(entry.title) == "string" and entry.title ~= "" then entry.title else nil
	local subtitle = if type(entry.subtitle) == "string" then entry.subtitle else nil
	if entry.kind == "meteorNuke" then
		local nuke = if type(Monetization.meteorNuke) == "table" then Monetization.meteorNuke else {}
		local glow = if type(nuke.afterglow) == "table" then nuke.afterglow else {}
		title = title or fill("meteorAnnounce", { name = name })
		subtitle = subtitle
			or fill("meteorAnnounceSub", {
				multiplier = multText(glow.multiplier or 2),
				minutes = math.floor((tonumber(glow.seconds) or 300) / 60),
			})
	else
		local minutes = math.floor((tonumber(entry.seconds) or 900) / 60)
		title = title or fill("serverLuckAnnounce", { name = name, multiplier = multText(entry.multiplier) })
		subtitle = subtitle or fill("serverLuckAnnounceSub", { multiplier = multText(entry.multiplier), minutes = minutes })
	end
	return title :: string, subtitle or ""
end

---------------------------------------------------------------------------
-- Eine gemeinsame Karte für Shop und seltene Funde
---------------------------------------------------------------------------

local C = Theme.colors

local function label(parent, name, text, size, position, bounds, color, wrap)
	local line = Kit.text({
		Name = name,
		text = text,
		font = "title",
		color = color,
		align = "Left",
		Position = position,
		Size = bounds,
		TextScaled = true,
		TextWrapped = wrap,
		textStroke = if name == "Title" then 2.8 else 1.9,
		ZIndex = 6,
	}, parent)
	Kit.new("UITextSizeConstraint", { MaxTextSize = size }, line)
	return line
end

local function buildCard(job, frame: Frame)
	local w, h = job.width, job.height
	local tint = job.family.top
	local hero = math.floor(h * 0.95)
	local textX = hero + 10
	local headingH = math.floor(h * 0.43)
	local hasDetail = job.detail ~= ""
	local titleColor = if job.rainbow then C.coins else C.white
	local shell = Kit.new("Frame", {
		Name = "Shell",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		gradient = { top = C.panelTop:Lerp(tint, 0.15), bottom = C.panelBottom },
		corner = 17,
		stroke = { color = C.outline, thickness = 3.5 },
	}, frame)
	Kit.new("UIShadow", {
		Color = C.dim, Transparency = 0.38,
		Offset = UDim2.fromOffset(0, 5),
		BlurRadius = UDim.new(0, 10),
	}, shell)

	-- Oberer Farbstreifen mit zwei schrägen Lichtreflexen und hellem Innenrand.
	local band = Kit.new("Frame", {
		Name = "Ribbon",
		Size = if hasDetail then UDim2.new(1, 0, 0, headingH) else UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		gradient = if job.rainbow then { color = job.rainbow, rotation = 10 } else job.family,
		corner = 17, ZIndex = 2,
	}, shell)
	if hasDetail then
		local corner = band:FindFirstChildOfClass("UICorner")
		corner.BottomLeftRadius = UDim.new()
		corner.BottomRightRadius = UDim.new()
		Kit.new("Frame", {
			Name = "Divider",
			Position = UDim2.new(0, 0, 1, -1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = C.outline, ZIndex = 5,
		}, band)
	end
	Kit.studs(band, w, headingH, 0.79, 3, 16)
	Kit.new("Frame", {
		Name = "Glint", ZIndex = 4,
		Position = UDim2.fromScale(0.62, 0),
		Size = UDim2.fromScale(0.36, 1),
		BackgroundColor3 = C.white,
		gradient = {
			rotation = 25,
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.34, 1),
				NumberSequenceKeypoint.new(0.345, 0.82),
				NumberSequenceKeypoint.new(0.56, 0.82),
				NumberSequenceKeypoint.new(0.565, 1),
				NumberSequenceKeypoint.new(0.63, 1),
				NumberSequenceKeypoint.new(0.635, 0.87),
				NumberSequenceKeypoint.new(0.72, 0.87),
				NumberSequenceKeypoint.new(0.725, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		},
	}, band)
	local rim = Kit.new("UIStroke", {
		Name = "Rim", BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = C.white, Transparency = if job.rainbow then 0 else 0.58,
		Thickness = 2, ZIndex = 6,
	}, shell)
	if job.rainbow then
		local gleam = Kit.new("UIGradient", { Color = job.rainbow }, rim)
		TweenService:Create(gleam, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
			{ Rotation = 360 }):Play()
	end

	-- Eigenständige Konturen am Motiv lassen die Illustration über die Kante ragen.
	local medal = Kit.new("Frame", {
		Name = "Art",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, math.floor(hero * 0.44), 0.5, 0),
		Size = UDim2.fromOffset(hero - 7, hero - 7),
		BackgroundColor3 = C.white,
		gradient = { top = C.panelTop:Lerp(tint, 0.44), bottom = C.field },
		corner = 999,
		stroke = { thickness = 3, color = C.outline },
		ZIndex = 7,
	}, shell)
	Kit.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = tint,
		Transparency = 0.22, Thickness = 2,
	}, medal)
	Kit.icon(job.icon, hero + 7, medal, {
		Name = "Illustration", ZIndex = 8,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48), Rotation = -9,
	})
	local function shine(x, y, size)
		Kit.new("Frame", {
			Name = "Spark", ZIndex = 9, Rotation = 45,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromOffset(size, size),
			corner = 2, stroke = { thickness = 1.6, color = C.outline },
			BackgroundColor3 = C.white, gradient = Theme.families.amber,
		}, medal)
	end
	shine(0.96, 0.13, 11)
	shine(0.05, 0.82, 8)

	label(band, "Title", job.title, if job.rainbow then 34 else 30,
		UDim2.fromOffset(textX, 3), UDim2.new(1, -textX - 15, 1, -6), titleColor, false)
	if hasDetail then
		label(shell, "Body", job.detail, if job.rainbow then 24 else 21,
			UDim2.fromOffset(textX, headingH + 4),
			UDim2.new(1, -textX - 15, 1, -headingH - 9), C.white, true)
	end
end

local function buildHost()
	if screen and screen.Parent then
		return screen
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ServerAnnouncements"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = tonumber(options.displayOrder) or S.displayOrder
	gui.Parent = playerGui
	screen = gui
	return gui
end

-- Bei schmalen Ansichten bleiben die beiden seitlichen HUD-Spalten frei.
local function layout(frame, scale, job, viewport, battle)
	local w, h = viewport.X, viewport.Y
	local y = math.max(11, math.floor(h * S.top)) - TopLift.get() -- 19.12.2026: in die freie Mitte der Roblox-Leiste
	local center = 0.5
	local space = math.min(w - 36, w * (if h > w then 0.88 else 0.56))
	local shift = 0
	if w > h and (Kit.isTouch() or h <= 520) and not battle then
		-- Rechts ist die Aufgabenkarte breiter als links die beiden Menüspalten.
		space = w * 0.46
		shift = -math.round(w * 0.05)
	end
	local limit = if job.rainbow then 1.12 else 1
	if not battle and job.phoneScale and (Kit.isTouch() or h <= 520 or w < 600) then
		limit *= job.phoneScale -- 19.12.2026: Zieh-Ansagen auf dem Handy kleiner
	end
	if battle then
		limit = if job.battleWidth then job.battleWidth / job.width else S.battleScale
		y = math.max(8, math.floor(h * S.battleTop))
		if job.battleWidth then
			center = 0
			y = math.floor(h * 0.34)
			space = math.min(w * 0.37, job.battleWidth)
		end
	end
	scale.Scale = math.max(0.05, math.min(limit, space / job.width, h * 0.21 / job.height) * NOTICE_SCALE)
	frame.AnchorPoint = Vector2.new(center, 0)
	frame.Position = UDim2.new(center, if center == 0 then 17 else shift, 0, y)
end

---------------------------------------------------------------------------
-- Warteschlange. Aufgelaufene Meldungen verfallen auch bei geöffnetem Menü.
---------------------------------------------------------------------------

local function quiet()
	return playerGui:GetAttribute("DinosaurrOverlayQuiet") == true
		or playerGui:GetAttribute("DinosaurrMeteorHeadline") == true
		or playerGui:GetAttribute("DinosaurrDrawInset") ~= nil
end

local function show(job, frame)
	local host = job.host
	local scale = Kit.new("UIScale", {}, frame)
	buildCard(job, frame)
	frame.Parent = host
	local elapsed = 0
	local lastSize, lastBattle, targetScale
	local started = false
	local outgoing = S.fadeSeconds
	local duration = job.seconds + outgoing
	while elapsed < duration and os.clock() < job.expires and host.Parent and frame.Parent do
		local dt = RunService.Heartbeat:Wait()
		local visible = host.Enabled and not quiet()
		if frame.Visible ~= visible then
			frame.Visible = visible
			playerGui:SetAttribute("DinosaurrAnnouncementActive", visible or nil)
		end
		if not visible then continue end
		local battle = localPlayer:GetAttribute("InBattle") == true
		if lastSize ~= host.AbsoluteSize or lastBattle ~= battle then
			lastSize, lastBattle = host.AbsoluteSize, battle
			layout(frame, scale, job, lastSize, battle)
			targetScale = scale.Scale
		end
		if not started then
			started = true
			if job.onShow then task.spawn(job.onShow) end
		end
		elapsed += dt
		local factor = 1
		if elapsed < 0.3 then
			factor = 0.82 + 0.18 * TweenService:GetValue(elapsed / 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		elseif duration - elapsed < outgoing then
			factor = 1 - math.clamp((elapsed - job.seconds) / outgoing, 0, 1) ^ 2
		end
		scale.Scale = targetScale * factor
	end
end

local function worker()
	if running then return end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local now = os.clock()
			for i = #queue, 1, -1 do
				if queue[i].expires <= now or queue[i].host.Parent == nil then
					table.remove(queue, i)
				end
			end
			if #queue == 0 then break end
			if quiet() then
				task.wait(0.12)
				continue
			end
			local job = table.remove(queue, 1)
			local frame = Kit.new("Frame", {
				Name = "Banner", Active = false, Visible = false,
				Size = UDim2.fromOffset(job.width, job.height),
			})
			local ok, err = pcall(show, job, frame)
			frame:Destroy()
			playerGui:SetAttribute("DinosaurrAnnouncementActive", nil)
			if not ok then warn(`[Server-Banner] {err}`) end
			task.wait(0.12)
		end
		running = false
	end)
end

local function enqueue(job)
	local count, drop, first, slot = 0, nil, nil, 1
	for index, queued in queue do
		if queued.host == job.host then
			count += 1
			first = first or index
			if not queued.rainbow then drop = drop or index end
		end
	end
	if count >= job.maxQueued then
		if not drop and not job.rainbow then return end
		table.remove(queue, drop or first)
	end
	job.seconds = math.max(tonumber(job.seconds) or S.seconds, 1)
	job.expires = os.clock() + math.max(S.maxAge, job.seconds + S.fadeSeconds)
	-- Secret hat Vorrang, ohne den schon angezeigten Fund abzuschneiden.
	if job.rainbow then
		while queue[slot] and queue[slot].rainbow do slot += 1 end
		table.insert(queue, slot, job)
	else
		table.insert(queue, job)
	end
	worker()
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

function Banner.init(opts: { [string]: any }?)
	options = opts or {}
end

function Banner.push(payload: any)
	if type(payload) ~= "table" then return end
	local style = S.styles[payload.kind] or S.styles.default
	local title, detail = texts(payload)
	enqueue({
		host = buildHost(), width = S.width, height = S.height,
		title = title, detail = detail, icon = style.icon, family = style.family,
		seconds = options.seconds or S.seconds, maxQueued = S.maxQueue,
		onShow = function()
			if type(options.onShow) == "function" then pcall(options.onShow, payload) end
		end,
	})
end

--- DrawUIController.Banners liefert eine bereits aufbereitete Meldung.
function Banner.draw(job)
	if job.host then enqueue(job) end
end

return Banner
