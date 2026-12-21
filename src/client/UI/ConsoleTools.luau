--!nonstrict
-- Quick actions and the existing test tools. No client-side player data writes.
local UI = require(script.Parent.ConsoleUI)
local C = UI.colors
local hex = Color3.fromHex
local right = Enum.TextXAlignment.Right
local tools = {}

function tools.home(ctx)
	local parent, cat = ctx.parent, ctx.catalog
	local function tile(x, id, caption, count, icon, top, bottom, ink)
		local button = UI.button(parent, "", x, 0, 236, 137, C.text, function() ctx.go(id) end)
		button.Name = "Shortcut_" .. id
		UI.gradient(button, top, bottom).Rotation = 37
		UI.stroke(button, top:Lerp(ink, 0.4))
		UI.text(button, caption, 15, 12, 210, 26, 19)
		UI.text(button, count, 15, 41, 200, 22, 14, ink)
		local art = UI.icon(button, icon, 137, 46, 83)
		art.Rotation = 9
		local jump = UI.box(button, 15, 88, 38, 32, ink, 10)
		UI.box(jump, 11, 15, 15, 3, bottom, 2)
		for _, sign in {-1, 1} do
			UI.box(jump, 18, 15 + sign * 3, 9, 3, bottom, 2).Rotation = -45 * sign
		end
	end
	tile(0, "eggs", "Eier öffnen", #cat.eggs .. " Sorten", "eggGolden", hex("234CA7"), hex("172A5D"), hex("A5D6FF"))
	tile(248, "grant", "Dinos geben", #cat.dinos .. " Arten", "dino", hex("096C67"), hex("103442"), hex("86F6D6"))
	tile(496, "stats", "Werte ändern", #cat.stats .. " Werte", "coinStack", hex("6B3AA5"), hex("302050"), hex("DFBAFF"))

	local stats = UI.box(parent, 0, 153, 732, 213, C.panel, 14, C.line)
	UI.text(stats, "Fortschritt", 18, 12, 265, 28, 18)
	UI.text(stats, cat.freeDinoSlots .. " freie Dino-Plätze", 345, 13, 368, 26, 14, C.muted, false, right)
	UI.box(stats, 18, 50, 696, 1, C.line)
	local function progress(y, icon, title, current, goal, caption, key, color)
		UI.icon(stats, icon, 18, y + 6, 48)
		UI.text(stats, title, 80, y, 200, 30, 16)
		UI.text(stats, tostring(current) .. " / " .. tostring(goal), 276, y, 135, 30, 15, color, true, right)
		local track = UI.box(stats, 80, y + 38, 331, 8, C.bg, 4)
		if current > 0 then UI.box(track, 0, 0, math.clamp(math.round(331 * current / goal), 8, 331), 8, color, 4) end
		local b = UI.button(stats, caption, 441, y + 7, 272, 42, C.raised, function() ctx.send(key) end, 15)
		UI.stroke(b, C.line)
		b.Name = key
		return b
	end
	progress(61, "park", "Dino-Biome", cat.completedBiomes, cat.totalBiomes, "Alle Biome abschließen", "completeBiomes", C.accent)
	UI.box(stats, 18, 130, 696, 1, C.line)
	if cat.hasTimeMachine then
		local ready = game:GetService("Players").LocalPlayer:GetAttribute("TimeMachine") == "open"
		local b = progress(138, "rebirth", "Rebirths", cat.rebirths, cat.requiredRebirths,
			if ready then "Zeitreise vorbereiten" else "Zeitmaschine freischalten", "timeMachine", C.gold)
		b.Position, b.Size = UDim2.fromOffset(441, 137), UDim2.fromOffset(272, 31)
		-- 21.12.2026: alles freischalten und sofort hinreisen
		UI.button(stats, "Direkt in die Drachenwelt", 441, 173, 272, 33, C.red, function() ctx.send("dragonWorld") end, 15).Name = "dragonWorld"
	else
		UI.text(stats, "Rebirths    " .. cat.rebirths, 18, 144, 280, 46, 16)
	end
end

function tools.events(ctx)
	local p, cat = ctx.parent, ctx.catalog
	local row = UI.box(p, 0, 0, 732, 204, C.panel, 14, C.line)
	UI.icon(row, "crown", 22, 18, 50)
	UI.text(row, "Aureon & Malgrath", 87, 14, 360, 33, 19)
	UI.text(row, "Nur fehlende Godly-Dinos hinzufügen.", 87, 48, 400, 22, 14, C.muted, false)
	UI.button(row, "Beide geben", 506, 24, 202, 43, C.blue, function() ctx.send("godlyPair") end).Name = "GodlyPair"
	if ctx.preview then
		UI.box(row, 22, 88, 688, 1, C.line)
		UI.text(row, "Schlüpfanimation ohne Belohnung", 22, 96, 680, 32, 15, C.muted)
		for i, id in {"Aureon", "Malgrath"} do
			UI.button(row, id .. "  abspielen", 22 + (i - 1) * 352, 136, 336, 44, C.raised, function()
				ctx.preview(id)
			end)
		end
	end
	if cat.hasMeteor then
		local m = UI.box(p, 0, 220, 732, 146, C.panel, 14, C.line)
		UI.icon(m, "meteor", 24, 34, 72)
		UI.text(m, "Meteoritenschauer", 116, 26, 350, 30, 19)
		UI.text(m, "Startet für alle auf diesem Server.", 116, 59, 380, 24, 15, C.gold)
		UI.text(m, "Vorwarnung von 10 Sekunden", 116, 84, 350, 23, 14, C.muted, false)
		local function confirm()
			ctx.send("meteor")
		end
		local button
		button = UI.button(m, "Event starten …", 506, 52, 202, 42, C.raised, function()
			button.Visible = false
			UI.button(m, "Für alle starten", 506, 26, 202, 42, C.red, confirm)
			UI.button(m, "Cancel", 506, 78, 202, 42, C.raised, ctx.redraw)
		end)
	end
end

function tools.reset(ctx)
	local p = UI.box(ctx.parent, 0, 0, 732, 366, hex("281B28"), 14, hex("723649"))
	UI.icon(p, "warning", 30, 29, 56)
	UI.text(p, "Gesamten Spielstand löschen?", 105, 25, 580, 34, 22)
	local live = ctx.catalog.live or ctx.catalog.teamTest
	UI.text(p, if live then "ACHTUNG   /   ECHTER SPIELSTAND" else "STUDIO   /   TESTSPIELSTAND",
		106, 62, 590, 22, 14, hex("FF93A8"))
	UI.text(p, "Alle Dinos, Währungen und Fortschritte deines Kontos gehen verloren.", 32, 113, 674, 26, 16)
	UI.text(p, "Du wirst danach getrennt und musst neu beitreten.", 32, 143, 674, 26, 16, C.muted, false)
	UI.text(p, "Gib RESET ein, um das Löschen zu bestätigen.", 32, 198, 665, 24, 15)
	local input = UI.input(p, "RESET", 32, 231, 668, 43)
	input.Name = "ConfirmReset"
	UI.button(p, "Cancel", 32, 298, 234, 44, C.raised, function() ctx.go("home") end, 15)
	local erase = UI.button(p, "Endgültig löschen", 280, 298, 420, 44, C.raised, function()
		if input.Text ~= "RESET" then return end
		input.Text = ""
		ctx.send("reset", "RESET")
	end, 15)
	erase.Name = "Erase"
	local function changed()
		erase.Interactable = input.Text == "RESET"
		erase.BackgroundColor3 = if erase.Interactable then C.red else C.raised
		erase.TextColor3 = if erase.Interactable then C.text else C.muted
	end
	input:GetPropertyChangedSignal("Text"):Connect(changed)
	changed()
end

function tools.shop(ctx)
	local parent, cat, state = ctx.parent, ctx.catalog, ctx.state
	local tab = state.tab or "passes"
	local labels = { passes = "Passes", products = "Produkte", potions = "Potions" }
	for i, name in {"passes", "products", "potions"} do
		UI.button(parent, labels[name], (i - 1) * 117, 0, 107, 37, if tab == name then C.teal else C.raised, function()
			state.tab, state.scroll, state.query = name, 0, ""
			ctx.redraw()
		end).Name = name
	end
	local hint = if tab == "passes" then "Simulierte Pässe gelten bis zum Verlassen."
		elseif tab == "products" then "Wie ein Kauf ohne Robux. Server-Boosts wirken für alle."
		else "Verlängert deinen aktiven Glücksbonus."
	UI.text(parent, hint, 0, 42, 732, 28, 14, C.muted, false)
	if tab == "potions" then
		for i, tier in cat.potions do
			local r = UI.box(parent, 0, 82 + (i - 1) * 91, 732, 80, C.panel, 12)
			UI.icon(r, "luckPotion", 16, 12, 56)
			UI.text(r, "Glück ×" .. tier.multiplier, 82, 11, 248, 30, 18)
			UI.text(r, math.ceil(tier.secondsLeft / 60) .. " Min. übrig", 82, 41, 248, 25, 14, C.muted, false)
			for j, minutes in {15, 60, 240} do
				UI.button(r, "+" .. minutes .. " Min.", 339 + (j - 1) * 127, 19, 116, 42, C.teal, function()
					ctx.send("potion", tier.id, minutes)
				end)
			end
		end
		return
	end
	local search = UI.input(parent, "Name oder ID suchen", 368, 0, 364, 37, state.query)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.fromOffset(732, 292)
	list.Position = UDim2.fromOffset(0, 74)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = C.muted
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = parent
	local function filter()
		local pos = state.scroll or 0
		list:ClearAllChildren()
		state.query = search.Text
		local y = 0
		for _, item in cat[tab] do
			if not string.find(string.lower(item.name .. " " .. item.key), string.lower(search.Text), 1, true) then continue end
			local r = UI.box(list, 0, y, 719, 62, C.panel, 11)
			UI.text(r, item.name, 14, 5, 525, 28, 16)
			UI.text(r, if item.description ~= "" then item.description else item.key, 14, 31, 525, 23, 13, C.muted, false)
			local label = if tab == "products" then "Geben" elseif item.owned then "Aktiv · Aus" else "Aktivieren"
			UI.button(r, label, 554, 11, 152, 40, if item.owned then C.teal else C.raised, function()
				ctx.send(if tab == "products" then "product" elseif item.owned then "passOff" else "pass", item.key)
			end).Name = "Shop_" .. item.key
			y += 69
		end
		if y == 0 then UI.text(list, "Keine Treffer", 10, 10, 390, 32, 16, C.muted) end
		list.CanvasSize = UDim2.fromOffset(0, y)
		list.CanvasPosition = Vector2.new(0, pos)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		state.scroll = 0
		filter()
	end)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function() state.scroll = list.CanvasPosition.Y end)
	filter()
end

return tools
