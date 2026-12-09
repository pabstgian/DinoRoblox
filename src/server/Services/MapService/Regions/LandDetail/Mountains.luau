--!strict
--[[
	LandDetail/Mountains – Schneeberge als Horizont aus den Gipfeln des Plans (LandDetail/Plan, peaks):
	  Gipfel     ein auf die Ecke gestellter Würfel (Kante a): oben eine dreiseitige Spitze mit drei Graten. Der
	             Boden schneidet nur die drei oberen Flächen (Land.mountains.sink). Farbe theme.rock mit leichter
	             Streuung (shade), hinterer Ring Richtung Dunst-Farbe (back.haze).
	  Schnee     kleinerer Würfel mit gleicher Drehung, obere Ecke snowLift über der Fels-Spitze.
	  Vulkan     Kreide (Land.mountains.ages.Kreide.volcanoes, Index im hinteren Ring, und alle Gipfel des Rings
	             "near" = nahe Vulkane im Blick der Übersicht): dunkler Fels ohne Schnee, Glut-Spitze (Neon) mit
	             PointLight und Rauch (ParticleEmitter, wenig Rate), drei Lava-Bahnen (Neon) auf den oberen Flächen
	             des Hauptgipfels. Glut-Teile tragen das Attribut LavaGlow.
	Reine Kulisse: keine Kollision, keine Schatten (riesige Teile). MeshSlot "MountainPeak" / "MountainSnow" /
	"Volcano". Rauch und Licht laufen ohne Skript (Engine). Python-Nachbau: detail_land.py (mountain_parts).
	STUDIO-TEST: Rauch-Dichte und Licht-Reichweite des Vulkans in der Ferne.
]]

local Blocks = require(script.Parent.Parent.Parent.Blocks)

local Mountains = {}

local NEON = Enum.Material.Neon

--- Kleinerer Würfel (Kante edge), gleiche Drehung, obere Ecke `lift` (Welt-Y) über der oberen Ecke des grossen.
local function capFrame(cf: CFrame, a: number, edge: number, lift: number): CFrame
	local d = (a - edge) / 2
	return CFrame.new(0, lift, 0) * cf * CFrame.new(d, d, d)
end

local function smoke(part: BasePart, lava: any)
	local e = Instance.new("ParticleEmitter")
	e.Name = "VolcanoSmoke"
	e.Color = ColorSequence.new(lava.smoke)
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Rate = lava.smokeRate
	e.Lifetime = NumberRange.new(lava.smokeLifetime[1], lava.smokeLifetime[2])
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(2, 2, 0)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, lava.smokeSize[1]),
		NumberSequenceKeypoint.new(1, lava.smokeSize[2]),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.7, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = part
end

--- Berge bauen. `haze` = Dunst-Farbe des Zeitalters (Land.atmosphere). Rückgabe: Teile-Zahl.
function Mountains.build(plan: any, land: any, theme: any, ctx: Blocks.Ctx, haze: Color3): number
	local mo = land.mountains
	local age = (mo.ages or {})[plan.ageId] or {}
	local rock: Color3 = theme.rock
	local rmat = Blocks.material(theme.matRock or "Rock")
	local cap: Color3 = age.capColor or theme.snow
	local cmat = Blocks.material(age.capMaterial or theme.matSnow or "Snow")
	local lift = mo.snowLift
	local hz = mo.back.haze
	local volc: { [number]: boolean } = {}
	for _, v in age.volcanoes or {} do
		volc[v] = true
	end
	local lava = age.lava
	local dark = rock:Lerp(Color3.fromRGB(30, 24, 24), 0.35)
	local white, black = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local n0 = ctx.counter.n
	local opts: Blocks.Opts = { collide = false, shadow = false, material = rmat }
	local snowOpts: Blocks.Opts = { collide = false, shadow = false, material = cmat }
	local neonOpts: Blocks.Opts = { collide = false, shadow = false, material = NEON }
	for _, p in plan.peaks do
		local a: number, cf: CFrame = p.a, p.cf
		local back = p.ring == "back"
		local isVolc = lava ~= nil and ((back and volc[p.mi + 1] == true) or p.ring == "near")
		local sh = p.shade
		local rc = rock:Lerp(if sh > 0 then white else black, math.abs(sh))
		local cc = cap
		if back then
			rc = rc:Lerp(haze, hz)
			cc = cap:Lerp(haze, hz * 0.6)
		end
		if isVolc then
			rc = dark:Lerp(haze, hz * 0.5)
		end
		local tag = if isVolc then "Volcano" elseif back then "MountainBack" else "Mountain"
		local peak = Blocks.part(ctx, tag, cf, Vector3.new(a, a, a), rc, opts)
		peak:SetAttribute("MeshSlot", if isVolc then "Volcano" else "MountainPeak")
		if isVolc then
			if p.j == 0 then
				-- Glut-Spitze mit Licht und Rauch, drei Lava-Bahnen auf den oberen Flächen (+X, +Y, +Z im Würfel)
				local k = a * lava.tip
				local tip = Blocks.part(ctx, "Lava", capFrame(cf, a, k, 0.6), Vector3.new(k, k, k), lava.color, neonOpts)
				tip:SetAttribute("LavaGlow", true)
				Blocks.light(tip, lava.glow, lava.lightRange, lava.lightBrightness)
				smoke(tip, lava)
				local L = lava.flowLength * a * math.sqrt(2)
				local w = lava.flowWidth * a
				local t = 1.2
				local e = a / 2 - L / (2 * math.sqrt(2))
				local f = a / 2 + t / 2 - 0.1
				local flows = {
					{ CFrame.new(f, e, e) * CFrame.Angles(math.rad(-45), 0, 0), Vector3.new(t, w, L) },
					{ CFrame.new(e, f, e) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(w, t, L) },
					{ CFrame.new(e, e, f) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(L, w, t) },
				}
				for _, fl in flows do
					Blocks.part(ctx, "LavaFlow", cf * fl[1], fl[2], lava.glow, neonOpts):SetAttribute("LavaGlow", true)
				end
			end
		elseif p.snow > 0 then
			local k = a * p.snow
			local snow = Blocks.part(ctx, "Snow", capFrame(cf, a, k, lift), Vector3.new(k, k, k), cc, snowOpts)
			snow:SetAttribute("MeshSlot", "MountainSnow")
		end
	end
	return ctx.counter.n - n0
end

return Mountains
