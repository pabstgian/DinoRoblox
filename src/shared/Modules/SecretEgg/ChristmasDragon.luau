--!nonstrict
--[=[
	SecretEgg.ChristmasDragon – Weihnachts-Ei der Drachenwelt (22.12.2026, Wunsch des Nutzers: eigenes Ei mit 5 Limited-Drachen).
	Tannengrünes Ei mit Drachen-Schuppen und Goldspitzen, goldenes Band mit Stechpalme, rote Flügel an den Seiten,
	geschwungene Goldhörner und dazwischen die Nikolausmütze. Kein Sockel, keine Animation, rund 190 Teile.

	Benutzen wie das Dino-Ei (SecretEgg.Christmas):
	    local egg = require(Shared.Modules.SecretEgg).build(true, "ChristmasDragon")  -- Pivot = Mitte des Eis, vorne = -Z
	Enthüllung: shell = "Secret_ChristmasDragon" (DrawService.grantChristmasEggs mit world = "dragon").
	Was im Ei steckt und die Chancen: Config/Christmas.dragonEgg.
]=]
local Common = require(script.Parent:WaitForChild("Common"))
local hex, add, holder, onShell = Common.hex, Common.add, Common.holder, Common.onShell

local BASE, DARK = hex("0F5B3A"), hex("0A4229")
local SCALES = { hex("17804E"), hex("1E9A5C"), hex("136B43") }
local GOLD, GOLD2, WHITE = hex("FFC93C"), hex("E39A1C"), hex("FAFAF7")
local WING, WING2, BONE = hex("D4222E"), hex("A81824"), hex("7C0F1A")
local V3, rad = Vector3.new, math.rad

local Egg = {}

function Egg.build(): Model
	local model = Common.baseEgg()
	local origin = model:GetPivot()
	Common.recolor(model, BASE, DARK, BASE, false)

	-- Schuppen: versetzte Reihen, unten leicht abstehend, einzelne mit Goldspitze
	local scales = holder(model, "Scales")
	for row = 0, 7 do
		local y = 0.7 - row * 0.235
		local r = Common.radiusAt(y)
		local n = math.max(8, math.floor(2 * math.pi * r / 0.42 + 0.5))
		if math.abs(y + 0.12) > 0.12 then
			for i = 0, n - 1 do
				local p, dir = onShell(y, (i + row % 2 * 0.5) / n * math.pi * 2, 0.02)
				local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(rad(-10), 0, 0)
				add(scales, origin, "Secret_scale", V3(0.27, 0.27, 0.1), cf * CFrame.Angles(0, 0, rad(45)), SCALES[(i * 2 + row) % 3 + 1])
				if (i + row) % 3 == 0 then
					add(scales, origin, "Secret_scaleTip", V3(0.12, 0.12, 0.13), cf * CFrame.new(0, -0.11, 0) * CFrame.Angles(0, 0, rad(45)), GOLD)
				end
			end
		end
	end

	-- goldenes Band mit Stechpalme vorne
	local band = holder(model, "Bands")
	local n = 24
	for i = 0, n - 1 do
		local p, dir = onShell(-0.12, i / n * math.pi * 2, 0.05)
		add(band, origin, "Secret_band", V3(2 * math.pi * (Common.radiusAt(-0.12) + 0.09) / n * 1.04, 0.24, 0.14), CFrame.lookAt(p, p + dir), if i % 4 == 0 then GOLD2 else GOLD)
	end
	local front = origin * CFrame.new(0, -0.1, -1.14)
	for _, k in { -1, 1 } do
		local leaf = CFrame.Angles(0, 0, rad(k * 16)) * CFrame.new(k * 0.32, 0.02, 0)
		add(band, front, "Secret_leaf", V3(0.46, 0.2, 0.1), leaf, hex("2FB457"))
		add(band, front, "Secret_leaf", V3(0.2, 0.34, 0.09), leaf * CFrame.new(-k * 0.05, 0, 0), hex("25994A"))
		add(band, front, "Secret_leaf", V3(0.44, 0.04, 0.12), leaf, hex("8BE08F"))
	end
	for _, b in { { -0.1, -0.05 }, { 0.1, -0.05 }, { 0, 0.11 } } do
		add(band, front, "Secret_berry", V3(0.2, 0.2, 0.2), CFrame.new(b[1], b[2], -0.06), hex("FF3B47"), Enum.PartType.Ball)
	end

	-- Flügel: Arm schräg nach oben, drei Finger mit Häuten, leicht nach hinten geklappt
	local wings = holder(model, "Wings")
	for _, k in { -1, 1 } do
		local root = origin * CFrame.new(k * 0.86, 0.12, 0.25) * CFrame.Angles(0, rad(-k * 24), 0)
		add(wings, root, "Secret_wing", V3(0.14, 0.95, 0.16), CFrame.Angles(0, 0, rad(-k * 48)) * CFrame.new(0, 0.42, 0), BONE)
		local wrist = root * CFrame.new(k * 0.66, 0.6, 0)
		add(wings, wrist, "Secret_wingTip", V3(0.18, 0.18, 0.2), CFrame.Angles(0, 0, rad(45)), GOLD)
		for i, f in { { 72, 0.98 }, { 34, 0.92 }, { 2, 0.72 } } do
			local finger = CFrame.Angles(0, 0, rad(k * f[1])) * CFrame.new(0, -f[2] / 2, 0)
			add(wings, wrist, "Secret_wing", V3(0.09, f[2], 0.12), finger, BONE)
			add(wings, wrist, "Secret_membrane", V3(0.34, f[2] * 0.8, 0.06 - i * 0.008), finger * CFrame.new(-k * 0.17, 0.07, 0), if i % 2 == 1 then WING else WING2)
		end
	end

	-- Hörner: aus dem Pelzrand nach aussen und in einem Bogen nach oben
	local horns = holder(model, "Horns")
	for _, k in { -1, 1 } do
		local cf = origin * CFrame.new(k * 0.58, 0.82, -0.12) * CFrame.Angles(0, 0, rad(-k * 72))
		for i, s in { 0.3, 0.26, 0.2, 0.13 } do
			cf = cf * CFrame.Angles(0, 0, rad(if i == 1 then 0 else k * 26)) * CFrame.new(0, 0.13, 0)
			add(horns, cf, "Secret_horn", V3(s, 0.32, s), CFrame.new(), if i % 2 == 1 then GOLD else GOLD2)
			cf = cf * CFrame.new(0, 0.13, 0)
		end
	end

	-- Nikolausmütze zwischen den Hörnern
	local hat = holder(model, "Hat")
	local w = 1.02
	local base = origin * CFrame.new(0, 0.93, 0) * CFrame.Angles(0, 0, rad(-4))
	for k = 0, 1 do
		add(hat, base, "Secret_fur", V3(w * 1.16, 0.26 - k * 0.012, w * 1.16), CFrame.Angles(0, rad(45 * k), 0), WHITE)
	end
	local cf = base * CFrame.new(0, 0.11, 0)
	for i, s in { 0.94, 0.76, 0.56, 0.36 } do
		local step = 0.27 * w
		cf = cf * CFrame.Angles(rad(7), 0, rad(if i == 1 then -5 else -17)) * CFrame.new(0, step / 2, 0)
		for k = 0, 1 do
			add(hat, cf, "Secret_hat", V3(w * s, step * 1.35 - k * 0.012, w * s), CFrame.Angles(0, rad(45 * k), 0), if i % 2 == 1 then WING else hex("C41C28"))
		end
		cf = cf * CFrame.new(0, step / 2, 0)
	end
	add(hat, cf, "Secret_pompom", V3(0.4, 0.4, 0.4), CFrame.new(0, 0.1, 0), WHITE, Enum.PartType.Ball)
	return model
end

return Egg
