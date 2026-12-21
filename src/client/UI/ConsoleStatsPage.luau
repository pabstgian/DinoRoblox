--!strict
local Luck = require(game:GetService("ReplicatedStorage").Shared.Config.Luck) :: any
local fmt = Luck.formatInteger
local right = Enum.TextXAlignment.Right
local Page = {}

local icons: { [string]: string } = {
	coins = "coins", fossils = "currency", rebirths = "rebirth", draws = "egg", luckBar = "luck",
}

local function controls(row: any): (string, { number })
	if row.key == "coins" then
		return "Das Guthaben ändert sich. Deine verdienten Münzen in der Rangliste bleiben gleich.", { 0, 1000, 100000, 10000000, 1000000000 }
	elseif row.key == "fossils" then
		return "Lege das Guthaben für Spezial-Eier, Labor und Rebirths fest.", { 0, 100, 1500, 10000, 1000000 }
	elseif row.key == "rebirths" then
		return "Ändert die Anzahl und deine Boni. Dinos und Biome bleiben erhalten.", { 0, 1, 2, 3, 10 }
	elseif row.key == "luckBar" then
		return "Bei vollem Balken ist der nächste passende Dino mindestens Mythisch.", { 0, math.floor(row.max / 2), row.max - 1, row.max }
	end
	return `Ab {fmt(row.target)} Eiern reichen die Punkte für den nächsten Rebirth. Siege bleiben erhalten.`,
		{ 0, math.floor(row.target / 2), row.target - 1, row.target }
end

local function parse(text: string, max: number): number?
	-- Accept digits and the game's grouped display format. Never round fractional input.
	if #text > 32 then return nil end
	local raw = string.match(text, "^%s*(.-)%s*$") or ""
	local digits = raw:gsub("'", "")
	if not digits:match("^%d+$") then return nil end
	local amount = tonumber(digits)
	if not amount or amount > max or (raw ~= digits and raw ~= fmt(amount)) then return nil end
	return amount
end

local function editor(ctx: any, panel: Frame, row: any)
	local ui, c, key = ctx.ui, ctx.ui.colors, row.key
	local isMoney = key == "coins" or key == "fossils"
	local tint = if key == "coins" then c.gold elseif key == "luckBar" then c.green else c.accent
	local hero = ui.box(panel, 12, 12, 364, 80, Color3.new(1, 1, 1), 11, c.line)
	ui.gradient(hero, c.bg, c.raised:Lerp(tint, 0.23)).Rotation = 12
	ui.text(hero, row.label, 14, 9, 260, 22, 15, tint)
	local value = fmt(row.value)
	if key == "luckBar" then value ..= ` / {fmt(row.max)}` end
	ui.text(hero, value, 14, 32, 272, 36, if #value > 16 then 21 else 26).Name = "CurrentValue"
	ui.icon(hero, icons[key], 291, 10, 60)

	local hint, presets = controls(row)
	local description = ui.text(panel, hint, 13, 99, 362, 39, 14, c.muted, false)
	description.TextWrapped = true
	ui.text(panel, if isMoney then "Betrag" else "Neuer Wert", 12, 146, 110, 21, 14)
	ui.text(panel, `0 – {fmt(row.max)}`, 122, 146, 254, 21, 13, c.muted, false, right)
	local input = ui.input(panel, "Zahl eingeben", 12, 173, 364, 41, ctx.state.statInputs[key])
	input.Name = "StatAmount"
	input.TextSize = 17
	local unique: { number } = {}
	for _, n in presets do
		if n >= 0 and n <= row.max and not table.find(unique, n) then table.insert(unique, n) end
	end
	local step = 370 / #unique
	for i, n in unique do
		local title = if n >= 1e9 then "1 Mrd." elseif n >= 1e6 then `{n / 1e6} Mio.` else fmt(n)
		ui.button(panel, title, 12 + (i - 1) * step, 223, step - 6, 34, c.raised, function()
			input.Text = string.format("%.0f", n)
		end, 13).Name = `Preset_{n}`
	end

	local preview = ui.text(panel, "", 12, 266, 364, 30, 14)
	local function update()
		local text = input.Text
		ctx.state.statInputs[key] = text
		local amount = parse(text, row.max)
		if amount then
			preview.Text, preview.TextColor3 = `Zielwert: {fmt(amount)}`, c.accent
		elseif text == "" then
			preview.Text, preview.TextColor3 = "Zahl eingeben oder Vorlage wählen.", c.muted
		else
			preview.Text, preview.TextColor3 = "Ganze Zahl im angezeigten Bereich eingeben.", c.gold
		end
	end
	input:GetPropertyChangedSignal("Text"):Connect(update)
	update()

	local function apply(direction: number)
		local amount = parse(input.Text, row.max)
		if not amount then
			ctx.status(`Gib eine ganze Zahl von 0 bis {fmt(row.max)} ein.`, false)
		elseif direction == 0 then
			ctx.send("setStat", key, amount)
		elseif amount == 0 then
			ctx.status("Zum Addieren oder Abziehen muss der Betrag größer als 0 sein.", false)
		else
			ctx.send(key, nil, direction * amount)
		end
	end
	if isMoney then
		ui.button(panel, "− Abziehen", 12, 308, 107, 46, c.raised, function() apply(-1) end).Name = "Subtract"
		ui.button(panel, "+ Addieren", 126, 308, 108, 46, c.teal, function() apply(1) end).Name = "Add"
	end
	local x = if isMoney then 241 else 12
	ui.button(panel, "Wert setzen", x, 308, 376 - x, 46, c.blue, function() apply(0) end, 16).Name = "SetStat"
end

function Page.render(ctx: any)
	local ui, c, state = ctx.ui, ctx.ui.colors, ctx.state
	local stats = ctx.catalog.stats
	if not stats or #stats == 0 then
		ui.text(ctx.parent, "Dein Spielstand wird noch geladen.", 0, 162, 732, 42, 18, c.muted, true, Enum.TextXAlignment.Center)
		return
	end
	local list = ui.box(ctx.parent, 0, 0, 330, 366, c.panel, 12, c.line)
	local panel = ui.box(ctx.parent, 344, 0, 388, 366, c.panel, 12, c.line)
	ui.text(list, "Mein Spielstand", 14, 9, 302, 27, 17)
	local selected = stats[1]
	for _, row in stats do
		if row.key == state.statKey then selected = row end
	end
	state.statInputs = state.statInputs or {}
	local step = 318 / #stats
	for i, row in stats do
		local active = row == selected
		local item = ui.button(list, "", 12, 44 + (i - 1) * step, 306, step - 8, c.raised, function()
			state.statKey = row.key
			ctx.redraw()
		end)
		item.Name = `Stat_{row.key}`
		if active then ui.stroke(item, c.accent, 1.5) end
		local mid = (step - 8) / 2
		ui.icon(item, icons[row.key], 10, mid - 19, 38)
		ui.text(item, row.label, 59, mid - 21, 213, 18, 13, if active then c.accent else c.muted)
		ui.text(item, fmt(row.value), 59, mid - 3, 213, 24, 17)
		ui.text(item, "›", 277, mid - 15, 17, 30, 24, if active then c.accent else c.muted, true, right)
	end
	editor(ctx, panel, selected)
end

return Page
