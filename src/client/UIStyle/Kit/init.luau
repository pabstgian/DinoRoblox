--!strict
--[[
	UIStyle/Kit – UI-Baukasten des Neubaus (Phase 1, 08.12.2026). Stil: UIStyle/Theme.luau, Regeln:
	docs/Stil-Guide.md. Liegt NICHT unter Controllers: wird nur geladen, wenn ein Fenster es braucht.

	    local Kit = require(Client.UIStyle.Kit)

	Handles sind Tabellen mit Funktionen OHNE self: panel.open(), nicht panel:open().

	Überblick
	  Grundlagen   Kit.new(class, props, parent), Kit.text(opts, parent), Kit.screen(band) -> Root,
	               Kit.sound(role), Kit.isTouch(), Kit.isCompact(), Kit.getViewport(), Kit.onViewport(fn),
	               Kit.abbreviate(n) ("1,3K"), Kit.integer(n) ("12'500"), Kit.Settings
	  Bewegung     Kit.fx.sweep(target, radius) -> play(), Kit.fx.interactive(button, visual, play),
	               Kit.fx.open(frame, dim) / close(frame, dim, onDone), Kit.fx.pulse/spin/rainbow/animate/pop
	  Buttons      Kit.button(opts) Bonbon-Knopf (confirm/deny/robux/info/inactive/amber), Kit.closeButton(opts),
	               Kit.roundButton(opts) (HUD), Kit.badge(parent, n) roter Punkt, Kit.icon(name, size, parent)
	  Tafel        Kit.panel(opts) Kopfleiste mit schrägem Icon, Titel, Info, X, Noppen, Fuss-Knöpfe, Öffnen mit
	               Abdunkeln und Blur
	  Karten       Kit.card(opts) Dino-Karte mit Seltenheit, Aura, Variante, Level, Werten, Haken
	  Listen       Kit.grid(opts) Raster mit Kartenwiederverwendung, Kit.scrollList(opts)
	  Widgets      Kit.slot, Kit.tabs (auch vertical = true), Kit.progress, Kit.currency, Kit.search,
	               Kit.confirm ("Bist du sicher?")
	Belohnung    Kit.reward(opts) Belohnungs-Fenster mit Strahlen, Icon, Menge, "Super!" (13.12.2026),
	               Kit.rewardItem(text) Server-Text -> { icon, amount, label }
	DisplayOrder: Kit.screen("hud" | "menus" | "dialogs") nach Theme.displayOrder (Bänder 10–19).
]]

local Base = require(script.Base)
local Fx = require(script.Fx)
local Button = require(script.Button)
local Panel = require(script.Panel)
local Card = require(script.Card)
local Grid = require(script.Grid)
local Widgets = require(script.Widgets)
local Reward = require(script.Reward)

local Kit = {}

Kit.Theme = Base.Theme
Kit.Settings = Base.Settings

-- Grundlagen
Kit.new = Base.new
Kit.text = Base.text
Kit.clear = Base.clear
Kit.screen = Base.screen
Kit.sound = Base.sound
Kit.isTouch = Base.isTouch
Kit.isCompact = Base.isCompact
Kit.getViewport = Base.getViewport
Kit.getScale = Base.getScale
Kit.onViewport = Base.onViewport
Kit.abbreviate = Base.abbreviate
Kit.integer = Base.integer

-- Bewegung
Kit.fx = Fx

-- Buttons
Kit.button = Button.candy
Kit.closeButton = Button.close
Kit.roundButton = Button.round
Kit.badge = Button.badge
Kit.textBadge = Button.textBadge
Kit.icon = Button.icon

-- Tafel, Karten, Listen
Kit.panel = Panel.new
Kit.studs = Panel.studs
Kit.card = Card.new
Kit.rays = Card.rays
Kit.portrait = Card.portrait
Kit.grid = Grid.new
Kit.scrollList = Grid.list

-- Widgets
Kit.notice = Widgets.notice
Kit.slot = Widgets.slot
Kit.tabs = Widgets.tabs
Kit.tabColors = Widgets.tabColors
Kit.progress = Widgets.progress
Kit.currency = Widgets.currency
Kit.search = Widgets.search
Kit.confirm = Widgets.confirm

-- Belohnung (13.12.2026)
Kit.reward = Reward.show
Kit.rewardItem = Reward.item

return Kit
