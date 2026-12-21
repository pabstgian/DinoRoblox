--!nonstrict
--[=[
	SecretEgg.Christmas – Weihnachts-Ei (21.12.2026, Entwurf docs/weihnachten/entwurf/C1_lobby.png). Rotes Ei mit weissem,
	goldenem und gruenem Band, goldener Schleife vorne und Nikolausmuetze. Kein Sockel, keine Animation, rund 135 Teile.

	Benutzen (Lobby-Stand, Laden-Fenster, Enthuellung):
	    local egg = require(Shared.Modules.SecretEgg).build(true, "Christmas")  -- Model, Pivot = Mitte des Eis, vorne = -Z
	    egg:ScaleTo(2) ; egg:PivotTo(CFrame.new(x, y, z)) ; egg.Parent = ...
	Masse bei Grösse 1: Ei 1.9 breit; Unterkante 1.24 unter dem Pivot, Bommel rund 2.2 darueber. Alle Teile verankert, ohne Kollision.
	Enthuellung: performEggOpen mit shell = "Secret_Christmas" (DrawService.grantChristmasEggs).
	Was im Ei steckt und die Chancen: Config/Christmas.egg.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder, PIXEL, onShell = Common.hex, Common.add, Common.holder, Common.PIXEL, Common.onShell

local RED, DARK, LIT = hex("DE2B36"), hex("B81E2A"), hex("FF6A6E")
local WHITE, GOLD, GOLD2, GREEN, GREEN2 = hex("FAFAF7"), hex("FFC93C"), hex("E39A1C"), hex("1F8A43"), hex("2FB457")

--- Band aus Kloetzchen rund um die Schale.
local function band(parent: Instance, origin: CFrame, y: number, height: number, a: Color3, b: Color3)
	local n = 24
	local r = Common.radiusAt(y)
	for i = 0, n - 1 do
		local p, dir = onShell(y, i / n * math.pi * 2, 0.02)
		add(parent, origin, "Secret_band", Vector3.new(2 * math.pi * (r + 0.06) / n * 1.04, height, 0.12), CFrame.lookAt(p, p + dir), if i % 4 == 0 then b else a)
	end
end

local Christmas = {}

function Christmas.build(): Model
	local model = Common.baseEgg()
	local origin = model:GetPivot()
	Common.recolor(model, RED, DARK, RED, false)

	local bands = holder(model, "Bands")
	band(bands, origin, 0.42, 0.17, WHITE, WHITE)
	band(bands, origin, -0.12, 0.24, GOLD, GOLD2)
	band(bands, origin, -0.66, 0.17, GREEN, GREEN2)

	-- Schnee-Punkte zwischen den Baendern, Glanz auf der Lichtseite (oben links vorne)
	local dots = holder(model, "Dots")
	for _, row in { { 0.15, 8, 0 }, { -0.39, 8, 0.4 }, { -0.92, 6, 0.2 }, { 0.68, 6, 0.5 } } do
		for i = 0, row[2] - 1 do
			local p, dir = onShell(row[1], (i + row[3]) / row[2] * math.pi * 2, 0.015)
			add(dots, origin, "Secret_dot", Vector3.new(PIXEL, PIXEL, PIXEL * 0.6), CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, math.rad(45)), WHITE)
		end
	end
	for _, q in { { 0.62, -0.75, 1.5 }, { 0.62, -0.5, 1 }, { 0.2, -0.95, 1 }, { 0.2, -0.75, 1.8 }, { 0.06, -0.75, 1 } } do
		local p, dir = onShell(q[1], q[2], 0.01)
		add(dots, origin, "Secret_px", Vector3.new(PIXEL * q[3], PIXEL, PIXEL * 0.5), CFrame.lookAt(p, p + dir), LIT)
	end

	-- Schleife vorne auf dem goldenen Band
	local bow = holder(model, "Bow")
	local front = origin * CFrame.new(0, -0.1, -1.08)
	for _, k in { -1, 1 } do
		add(bow, front, "Secret_bow", Vector3.new(0.34, 0.3, 0.15), CFrame.Angles(0, 0, math.rad(k * 14)) * CFrame.new(k * 0.25, 0.05, 0), GOLD)
		add(bow, front, "Secret_bow", Vector3.new(0.18, 0.14, 0.16), CFrame.Angles(0, 0, math.rad(k * 14)) * CFrame.new(k * 0.25, 0.05, -0.01), GOLD2)
		add(bow, front, "Secret_bow", Vector3.new(0.13, 0.42, 0.08), CFrame.Angles(0, 0, math.rad(k * 28)) * CFrame.new(k * 0.06, -0.28, 0.02), GOLD)
	end
	add(bow, front, "Secret_bow", Vector3.new(0.19, 0.19, 0.2), CFrame.new(0, 0.02, -0.02), GOLD2)

	-- Nikolausmuetze: Pelzrand, fuenf Stufen, Bommel
	local hat = holder(model, "Hat")
	local w = 1.18
	local base = origin * CFrame.new(0, 0.86, 0) * CFrame.Angles(0, 0, math.rad(-4))
	for k = 0, 1 do
		add(hat, base, "Secret_fur", Vector3.new(w * 1.16, 0.28 - k * 0.012, w * 1.16), CFrame.Angles(0, math.rad(45 * k), 0), WHITE)
	end
	local cf = base * CFrame.new(0, 0.12, 0)
	for i, s in { 0.94, 0.78, 0.6, 0.42, 0.26 } do
		local step = 0.27 * w
		cf = cf * CFrame.Angles(math.rad(7), 0, math.rad(if i == 1 then -5 else -15)) * CFrame.new(0, step / 2, 0)
		for k = 0, 1 do
			add(hat, cf, "Secret_hat", Vector3.new(w * s, step * 1.35 - k * 0.012, w * s), CFrame.Angles(0, math.rad(45 * k), 0), if i % 2 == 1 then hex("D4222E") else hex("C41C28"))
		end
		cf = cf * CFrame.new(0, step / 2, 0)
	end
	add(hat, cf, "Secret_pompom", Vector3.one * 0.42, CFrame.new(0, 0.1, 0), WHITE, Enum.PartType.Ball)
	return model
end

return Christmas
