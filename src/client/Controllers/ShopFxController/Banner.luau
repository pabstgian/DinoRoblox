--!nonstrict
--[[
	ShopFxController/Banner.luau – grosse Server-Ansagen (Shop-Ausbau 08.12.2026).

	Monetization.Announcement (Server -> alle): { kind = "serverLuck" | "meteorNuke", title, subtitle, buyerName,
	buyerUserId, multiplier, seconds, serverTime }. title/subtitle kommen fertig vom Server; fehlen sie, baut das
	Banner sie aus Config/Monetization.texts.

	- Eigenes ScreenGui "ServerAnnouncements", DisplayOrder Config/Monetization `ui.bannerDisplayOrder` (40, Band
	  "Ansagen" 40–49: über Kampf-UI, unter Toasts 100). Nichts darin ist klickbar und nichts fängt Eingaben ab
	  (Active = false, keine Knöpfe).
	- Mehrere Ansagen nacheinander (Warteschlange), jede `ui.bannerSeconds` lang.
	- Im Kampf (Spieler-Attribut "InBattle") kleiner und ganz oben, damit es den Kampf nicht verdeckt.
	- Sound beim Erscheinen über den Rückruf `onShow` (ShopFxController spielt Monetization.sounds.serverLuck).

	    Banner.init({ displayOrder = 40, seconds = 6, onShow = function(entry) end })
	    Banner.push(payload)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
local Theme = Kit.Theme

local Monetization = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else {}
end)()

local Banner = {}

--- Offene Werte (Standard, leicht änderbar).
Banner.Settings = {
	width = 680,
	height = 128,
	--- Lage (Anteil der Bildschirmhöhe, oben Mitte). Die Zieh-Ansagen (DrawUIController/Banners) liegen ganz oben.
	-- STUDIO-TEST: verdeckt das Banner die Zieh-Ansagen oder die HUD-Leiste oben? Sonst `top` anpassen.
	top = 0.17,
	--- Im Kampf: kleiner und ganz oben.
	battleScale = 0.6,
	battleTop = 0.01,
	fadeSeconds = 0.35,
	--- Höchstens so viele Ansagen warten; ältere fallen weg.
	maxQueue = 6,
	--- Ersatz, falls Config/Monetization.ui fehlt.
	displayOrder = 40,
	seconds = 6,
	colors = {
		serverLuck = { from = Color3.fromRGB(40, 150, 90), to = Color3.fromRGB(230, 190, 60), stroke = Color3.fromRGB(255, 232, 140) },
		meteorNuke = { from = Color3.fromRGB(150, 40, 20), to = Color3.fromRGB(255, 130, 30), stroke = Color3.fromRGB(255, 200, 120) },
		default = { from = Color3.fromRGB(40, 60, 120), to = Color3.fromRGB(90, 120, 220), stroke = Color3.fromRGB(180, 200, 255) },
	},
}

local S = Banner.Settings
local localPlayer = Players.LocalPlayer

local options: { [string]: any } = {}
local queue: { any } = {}
local running = false
local ui: { [string]: any } = {}

---------------------------------------------------------------------------
-- Texte
---------------------------------------------------------------------------
local FALLBACK_TEXTS = {
	serverLuckAnnounce = "{name} hat Server-Glück {multiplier} gekauft!",
	serverLuckAnnounceSub = "Alle im Server: {multiplier} Glück für {minutes} Min.",
	meteorAnnounce = "{name} hat eine Meteor-Nuke gezündet!",
	meteorAnnounceSub = "Alle Dinos sind kurz versteinert. Danach: {multiplier} Glück für alle für {minutes} Min.",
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
	local name = if type(entry.buyerName) == "string" and entry.buyerName ~= "" then entry.buyerName else "Jemand"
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
-- Aufbau
---------------------------------------------------------------------------
local function build()
	if ui.gui ~= nil and ui.gui.Parent ~= nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ServerAnnouncements"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- DisplayOrder-Regel (docs/SCHNITTSTELLEN.md): Band "Ansagen" 40–49
	gui.DisplayOrder = tonumber(options.displayOrder) or S.displayOrder
	gui.Enabled = true
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	ui.gui = gui

	-- Karte: CanvasGroup für sanftes Ein-/Ausblenden. Active = false: Klicks gehen durch.
	local card = Kit.new("CanvasGroup", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, S.top, 0),
		Size = UDim2.fromOffset(S.width, S.height),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		GroupTransparency = 1,
		Active = false,
		Selectable = false,
		Visible = false,
		corner = Theme.corner.l,
	}, gui)
	ui.card = card
	ui.gradient = Kit.new("UIGradient", { Rotation = 0 }, card)
	ui.stroke = Kit.new("UIStroke", {
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
	}, card)
	ui.scale = Kit.new("UIScale", { Scale = 1 }, card)
	ui.title = Kit.new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.new(1, -40, 0, 54),
		Text = "",
		Font = Theme.font.black,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Active = false,
	}, card)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 14 }, ui.title)
	ui.subtitle = Kit.new("TextLabel", {
		Name = "Subtitle",
		Position = UDim2.fromOffset(20, 72),
		Size = UDim2.new(1, -40, 0, 42),
		Text = "",
		Font = Theme.font.bold,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(255, 248, 230),
		TextStrokeTransparency = 0.6,
		TextXAlignment = Enum.TextXAlignment.Center,
		Active = false,
	}, card)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 10 }, ui.subtitle)
end

--- Grösse und Lage je nach Bildschirm und Kampf.
local function layout()
	local card = ui.card
	if card == nil then
		return
	end
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local fit = math.clamp((viewport.X - 24) / S.width, 0.4, 1)
	local inBattle = localPlayer:GetAttribute("InBattle") == true
	ui.scale.Scale = if inBattle then math.min(fit, S.battleScale) else fit
	card.Position = UDim2.new(0.5, 0, if inBattle then S.battleTop else S.top, 0)
end

local function show(entry: any)
	build()
	local card = ui.card
	local style = S.colors[entry.kind] or S.colors.default
	local title, subtitle = texts(entry)
	ui.title.Text = title
	ui.subtitle.Text = subtitle
	ui.subtitle.Visible = subtitle ~= ""
	ui.gradient.Color = ColorSequence.new(style.from, style.to)
	ui.stroke.Color = style.stroke
	layout()
	card.Visible = true
	card.GroupTransparency = 1
	if type(options.onShow) == "function" then
		pcall(options.onShow, entry)
	end
	TweenService:Create(card, TweenInfo.new(S.fadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		GroupTransparency = 0,
	}):Play()
	-- kleiner "Puls" beim Erscheinen
	local baseScale = ui.scale.Scale
	ui.scale.Scale = baseScale * 0.85
	TweenService:Create(ui.scale, TweenInfo.new(S.fadeSeconds * 1.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = baseScale,
	}):Play()

	task.wait(math.max(tonumber(options.seconds) or S.seconds, 1))

	local fade = TweenService:Create(card, TweenInfo.new(S.fadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		GroupTransparency = 1,
	})
	fade:Play()
	task.wait(S.fadeSeconds)
	card.Visible = false
end

local function worker()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local entry = table.remove(queue, 1)
			local ok, err = pcall(show, entry)
			if not ok then
				warn(`[ShopFx] Banner: {err}`)
				if ui.card then
					ui.card.Visible = false
				end
			end
			task.wait(0.15)
		end
		running = false
	end)
end

---------------------------------------------------------------------------
-- Öffentlich
---------------------------------------------------------------------------

--- opts: displayOrder, seconds, onShow(entry).
function Banner.init(opts: { [string]: any }?)
	options = opts or {}
end

--- Neue Ansage in die Warteschlange.
function Banner.push(payload: any)
	if type(payload) ~= "table" then
		return
	end
	while #queue >= S.maxQueue do
		table.remove(queue, 1)
	end
	table.insert(queue, payload)
	worker()
end

return Banner
