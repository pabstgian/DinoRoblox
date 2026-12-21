-- 18.12.2026 Sitzung limited-dinos: Kopie von ServerStorage.SpecialDinos_Entwurf.SpecialFx (Stand dieses Tages),
-- eingebunden für die 5 Limited-Dinos (DinoBuilder: Aura, BattleUIController.AttackFx: Angriffe).
--!nonstrict
--[[
	ENTWURF SpecialFx (18.12.2026) – Aura und Angriffs-Effekte der 10 Special-Dinos.
	Noch NICHT eingebunden (kein Shop, kein Ei, keine Kampf-Rezepte). Liegt nur in ServerStorage.SpecialDinos_Entwurf.

	SpecialFx.aura(model, id)                      -> Griff mit :Destroy(); läuft dauerhaft (Heartbeat)
	SpecialFx.ctx(folder, scale)                   -> schlanker Kontext wie AttackFx ihn baut (für Vorschau/Labor)
	SpecialFx.attack(Kit, ctx, id, actor, target)  -> spielt den Angriff (Kit = BattleUIController.AttackFxKit)
	SpecialFx.normal(Kit, ctx, id, actor, target, impact) -> Zusatz zum Normalangriff (Sprung, Schwanz-Spur), sonst false
	SpecialFx.DURATION[id]                         -> Länge des Angriffs in Sekunden
	RECIPES / PROFILES / IMPACT                    -> Bewegung (siehe unten)

	Texturen: nur Roblox-eigene (rbxasset://textures/particles/…). Material: SmoothPlastic + Neon wie die Modelle.
]]

local RunService = game:GetService("RunService")

local SpecialFx = {}

local V3, CF = Vector3.new, CFrame.new
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local rand = math.random
local TAU = math.pi * 2

local TEX = {
	glow = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
	fireSpark = "rbxasset://textures/particles/fire_sparks_main.dds",
}

local C = {
	Mechatyrann = { rgb(26, 235, 255), rgb(255, 56, 51), WHITE },
	Sternschwinge = { rgb(150, 230, 255), rgb(170, 120, 255), rgb(255, 170, 60) },
	Phantomraptor = { rgb(76, 255, 140), rgb(120, 60, 210), rgb(20, 16, 30) },
	Chronodon = { rgb(255, 200, 72), rgb(150, 225, 242), rgb(90, 140, 255) },
	Aurorasaurus = { rgb(10, 220, 100), rgb(10, 130, 255), rgb(160, 30, 255) },
	Korallviathan = { rgb(76, 255, 230), rgb(30, 110, 220), rgb(255, 115, 115) },
	Myzelosaurus = { rgb(190, 255, 90), rgb(225, 40, 30), rgb(90, 240, 255) },
	Solarphoenix = { rgb(255, 140, 30), rgb(255, 230, 90), rgb(255, 60, 20) },
	Bluetenhorn = { rgb(255, 110, 180), rgb(90, 200, 80), rgb(255, 220, 60) },
	Runenpanzer = { rgb(64, 190, 255), rgb(255, 160, 50), rgb(150, 150, 160) },
	-- 20.12.2026 Kronarok (Bestenlisten-Belohnung): Gold, Königsviolett, helles Gold
	Kronarok = { rgb(255, 196, 60), rgb(150, 70, 255), rgb(255, 240, 200) },
}
SpecialFx.COLORS = C

SpecialFx.DURATION = {
	Mechatyrann = 2.2, Sternschwinge = 2.4, Phantomraptor = 2.4, Chronodon = 3.2, Aurorasaurus = 2.4,
	Korallviathan = 3.0, Myzelosaurus = 3.0, Solarphoenix = 2.4, Bluetenhorn = 2.8, Runenpanzer = 2.6,
}

--[[
	Bewegung (Kampf-Animation über Shared.Animations, Felder wie in Animations/AttackRecipes.luau):
	  RECIPES[id]  = { normal = Normalangriff, bubble = Spezialangriff }  – beim Einbau in AttackRecipes übernehmen
	  PROFILES[id] = Profil-Werte je Dino (Flügelschlag usw.)              – beim Einbau in Profiles übernehmen
	  IMPACT[id]   = Sekunden bis zum Einschlag des Spezialangriffs; SpecialFx.attack ist darauf abgestimmt
	                 (Animations.play(model, "Special", { impactTime = IMPACT[id] }) gleichzeitig starten)
]]
SpecialFx.RECIPES = {
	Mechatyrann = {
		normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 0.5, follow = "shake", fx = { "bite", "spark" } },
		bubble = { move = "strike", hits = 1, roar = true, windup = 1.2, source = "mouth", color = "storm", color2 = "white", fx = {} },
	},
	Sternschwinge = {
		normal = { move = { "dive", "peck" }, hits = 2, jump = 0.6, tempo = 1.1, follow = "proud", fx = { "feathers", "bite" } },
		bubble = { move = "wingGust", hits = 1, jump = 0.8, roar = true, source = "wing", color = "wind", color2 = "white", fx = {} },
	},
	Phantomraptor = {
		normal = { move = { "pounce", "rake", "rake" }, hits = 3, jump = 1, reach = 1, tempo = 1.2, follow = "hop", fx = { "claw" } },
		bubble = { move = { "pounce", "rake" }, hits = 2, jump = 1, reach = 1, gap = 0.25, source = "claw", color = "venom", color2 = "white", fx = {} },
	},
	Chronodon = {
		normal = { move = { "tailWhip", "tailSwing" }, hits = 2, spin = 1, power = 1.3, follow = "tailFlick", fx = { "thud", "spark" } },
		bubble = { move = "tailSlap", hits = 1, windup = 1.3, power = 1.3, source = "tail", color = "gold", color2 = "white", fx = {} },
	},
	Aurorasaurus = {
		normal = { move = { "bite", "shakeBite" }, hits = 2, reach = 0.6, follow = "shake", fx = { "bite", "frost" } },
		bubble = { move = "bite", hits = 1, roar = true, rear = 0.4, source = "mouth", color = "frost", color2 = "white", fx = {} },
	},
	Korallviathan = {
		normal = { move = { "breachBite", "bite" }, hits = 2, jump = 0.4, follow = "tailFlick", fx = { "bite", "splash" } },
		bubble = { move = "breachBite", hits = 1, roar = true, jump = 0.7, source = "mouth", color = "water", color2 = "teal", fx = {} },
	},
	Myzelosaurus = {
		normal = { move = { "stomp", "neckSlam" }, hits = 2, rear = 0.6, tempo = 0.9, follow = "stomp", fx = { "dust", "ring" } },
		bubble = { move = "bodySlam", hits = 1, rear = 1, roar = true, source = "foot", color = "earth", color2 = "gold", fx = {} },
	},
	Solarphoenix = {
		normal = { move = { "peck", "wingBuffet" }, hits = 2, jump = 0.5, follow = "proud", fx = { "flames" } },
		bubble = { move = "wingGust", hits = 1, jump = 0.7, roar = true, source = "mouth", color = "fire", color2 = "gold", fx = {} },
	},
	Bluetenhorn = {
		normal = { move = { "gore", "gore" }, hits = 2, reach = 0.8, follow = "stomp", fx = { "leaves", "spark" } },
		bubble = { move = "gore", hits = 1, rear = 0.4, roar = true, source = "horn", color = "rose", color2 = "white", fx = {} },
	},
	Runenpanzer = {
		normal = { move = { "tailWhip", "tailSwing" }, hits = 2, spin = 1, power = 1.4, follow = "tailFlick", fx = { "thud", "spark" } },
		bubble = { move = "tailWhip", hits = 1, spin = 1, power = 1.4, source = "tail", color = "frost", color2 = "white", fx = {} },
	},
}

SpecialFx.PROFILES = {
	-- Vögel schlagen sichtbar mit den Flügeln (auch im Stand)
	Sternschwinge = { wingFlapIdle = 0.6, wingIdleHz = 1.3, wingFlapWalk = 0.8 },
	Solarphoenix = { wingFlapIdle = 0.55, wingIdleHz = 1.6, wingFlapWalk = 0.8 },
	Phantomraptor = { attack = "pounce", special = "leapSlash" },
	Chronodon = { attack = "tailSwing", tailWagIdle = 0.16 },
	Runenpanzer = { attack = "tailSwing", tailWagIdle = 0.14 },
}

SpecialFx.IMPACT = {
	Mechatyrann = 1.35, Sternschwinge = 0.9, Phantomraptor = 0.55, Chronodon = 1.0, Aurorasaurus = 1.4,
	Korallviathan = 0.8, Myzelosaurus = 1.0, Solarphoenix = 0.8, Bluetenhorn = 1.2, Runenpanzer = 0.75,
}

-------------------------------------------------------------------------------- Hilfen
local function parts(model: Model, pat: string): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, pat) then
			table.insert(out, d)
		end
	end
	return out
end

local function one(model: Model, pat: string): BasePart?
	return parts(model, pat)[1]
end

local function unit(model: Model): number
	local e = model:GetExtentsSize()
	return math.max(e.X, e.Y, e.Z) / 20
end

local function ns(a, b) return NumberSequence.new(a, b or a) end
local function cs(a, b) return ColorSequence.new(a, b or a) end
local function seq(points)
	local k = {}
	for i, p in points do k[i] = NumberSequenceKeypoint.new(p[1], p[2]) end
	return NumberSequence.new(k)
end

local function emitter(parent: Instance, props): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	e.LightEmission = 0.8
	e.Texture = TEX.glow
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	return e
end

local function bbox(model: Model): (CFrame, Vector3)
	return model:GetBoundingBox()
end

local function center(model: Model): Vector3
	return (bbox(model)).Position
end

local function ground(model: Model): Vector3
	local cf, s = bbox(model)
	local bottom = cf.Position - V3(0, s.Y * 0.5, 0)
	-- Füsse stecken oft leicht im Boden: echte Bodenhöhe per Strahl suchen
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(cf.Position, V3(0, -(s.Y * 0.5 + 2), 0), rp)
	if hit and math.abs(hit.Position.Y - bottom.Y) < 1.5 then
		return V3(bottom.X, hit.Position.Y, bottom.Z)
	end
	return bottom
end

local function posOf(model: Model, pat: string, fallback: Vector3?): Vector3
	local p = one(model, pat)
	return if p then p.Position else (fallback or center(model))
end

-------------------------------------------------------------------------------- Aura
--[[
	Je Dino: emit = { {Muster, Partikel-Eigenschaften, Grösse in Einheiten} }, pulse = { {Muster, Art, Farben, Tempo} }
	Arten: "breathe" (Transparenz atmet), "hue" (Farbe wandert durch die Liste), "chase" (Lauflicht nach Name)
]]
local AURA = {}

AURA.Mechatyrann = function(m, u)
	local c = C.Mechatyrann
	return {
		emit = {
			{ "^jetF[LR]$", { Texture = TEX.fire, Color = cs(rgb(200, 250, 255), rgb(20, 120, 255)), Rate = 40, Lifetime = NumberRange.new(0.3, 0.5),
				Speed = NumberRange.new(5 * u, 8 * u), Size = seq({ { 0, 1.4 * u }, { 1, 0.2 * u } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
				Dir = V3(0, -0.5, 1), SpreadAngle = Vector2.new(10, 10), LightEmission = 1, RotSpeed = NumberRange.new(-120, 120),
				Rotation = NumberRange.new(0, 360) } },
			{ "^antT[LR]$", { Texture = TEX.spark, Color = cs(c[1]), Rate = 6, Lifetime = NumberRange.new(0.15, 0.3),
				Speed = NumberRange.new(1 * u, 3 * u), Size = ns(0.5 * u), Transparency = seq({ { 0, 0 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180) } },
			{ "^reactor$", { Texture = TEX.glow, Color = cs(c[1]), Rate = 4, Lifetime = NumberRange.new(0.6), Speed = NumberRange.new(0),
				Size = seq({ { 0, 1.2 * u }, { 1, 2.4 * u } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), LockedToPart = true } },
		},
		pulse = {
			{ "^led%d$", "chase", { c[1], WHITE }, 6 },
			{ "^reactor$", "hue", { c[1], WHITE }, 3 },
			{ "^gunRing", "hue", { c[1], rgb(10, 90, 140) }, 2 },
			{ "^visor$", "hue", { c[2], rgb(255, 150, 140) }, 1.5 },
		},
	}
end

AURA.Sternschwinge = function(m, u)
	local c = C.Sternschwinge
	return {
		emit = {
			{ "^nucleus", { Texture = TEX.spark, Color = cs(WHITE, c[1]), Rate = 14, Lifetime = NumberRange.new(0.8, 1.4),
				Speed = NumberRange.new(0.5 * u, 1.5 * u), Size = seq({ { 0, 0.7 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-90, 90) } },
			{ "^ctail", { Texture = TEX.glow, Color = cs(c[1], c[2]), Rate = 1.2, Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(0.2 * u), Size = seq({ { 0, 0.6 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
				Acceleration = V3(0, -0.5 * u, 0) } },
			{ "^rockC", { Texture = TEX.fireSpark, Color = cs(c[3], c[1]), Rate = 3, Lifetime = NumberRange.new(0.4, 0.7),
				Speed = NumberRange.new(1 * u), Size = ns(0.35 * u), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), SpreadAngle = Vector2.new(60, 60) } },
		},
		pulse = {
			{ "^ctail", "wave", { rgb(30, 170, 255), rgb(60, 80, 255), rgb(140, 50, 255) }, 0.8 },
			{ "^cstar", "breathe", nil, 2.5 },
			{ "^constel", "breathe", nil, 1.7 },
			{ "^rockC", "hue", { c[3], rgb(255, 230, 140) }, 2 },
		},
	}
end

AURA.Phantomraptor = function(m, u)
	local c = C.Phantomraptor
	return {
		emit = {
			{ "^s[5-8]$", { Texture = TEX.smoke, Color = cs(rgb(40, 200, 110), c[2]), Rate = 6, Lifetime = NumberRange.new(1.4, 2.2),
				Speed = NumberRange.new(0.3 * u, 0.8 * u), Size = seq({ { 0, 1.5 * u }, { 1, 3.5 * u } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.6 }, { 1, 1 } }),
				Acceleration = V3(0, 0.8 * u, 0), SpreadAngle = Vector2.new(60, 60), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.6 } },
			{ "^masoul", { Texture = TEX.smoke, Color = cs(c[1], c[2]), Rate = 20, Lifetime = NumberRange.new(0.8, 1.3),
				Speed = NumberRange.new(0.6 * u, 1.2 * u), Size = seq({ { 0, 1 * u }, { 1, 2.5 * u } }), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
				Acceleration = V3(0, 1.2 * u, 0), EmissionDirection = Enum.NormalId.Top, LightEmission = 1 } },
			{ "^lcore", { Texture = TEX.glow, Color = cs(c[1]), Rate = 8, Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(0.4 * u, 1 * u),
				Size = seq({ { 0, 0.5 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180),
				Acceleration = V3(0, 0.8 * u, 0) } },
			{ "^cloakT", { Texture = TEX.smoke, Color = cs(rgb(40, 30, 60), c[3]), Rate = 3, Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(0.2 * u), Size = seq({ { 0, 0.8 * u }, { 1, 1.6 * u } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }),
				LightEmission = 0, Acceleration = V3(0, -0.4 * u, 0) } },
		},
		pulse = {
			{ "^orb", "breathe", nil, 1.6 },
			{ "^rib", "chase", { c[1], rgb(20, 80, 50) }, 3 },
			{ "^lcore", "hue", { c[1], rgb(10, 120, 60) }, 2.4 },
			{ "^eye", "hue", { c[1], WHITE }, 1.1 },
		},
	}
end

AURA.Chronodon = function(m, u)
	local c = C.Chronodon
	return {
		emit = {
			{ "^hg%dct", { Texture = TEX.spark, Color = cs(rgb(255, 210, 90), rgb(255, 150, 40)), Rate = 8, Lifetime = NumberRange.new(1.2, 2),
				Speed = NumberRange.new(0.6 * u, 1.4 * u), Size = seq({ { 0, 0.7 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, 0.5 * u, 0),
				RotSpeed = NumberRange.new(-90, 90), LightEmission = 1 } },
			{ "^s%d$", { Texture = TEX.glow, Color = cs(rgb(255, 200, 80)), Rate = 2, Lifetime = NumberRange.new(1.5, 2.5),
				Speed = NumberRange.new(0.2 * u, 0.6 * u), Size = seq({ { 0, 0 }, { 0.5, 0.35 * u }, { 1, 0 } }), Transparency = ns(0.1),
				SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, 0.4 * u, 0) } },
			{ "^gr[LR]%dhub", { Texture = TEX.spark, Color = cs(c[1]), Rate = 3, Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.5 * u),
				Size = ns(0.4 * u), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(120) } },
		},
		pulse = {
			{ "^hg%dsd", "chase", { c[1], rgb(255, 245, 200) }, 2 },
			{ "^gr[LR]%dhub", "hue", { c[1], WHITE }, 1.2 },
			{ "^handT", "breathe", nil, 1 },
		},
	}
end

AURA.Aurorasaurus = function(m, u)
	local c = C.Aurorasaurus
	return {
		emit = {
			{ "^crown%dt?$", { Texture = TEX.spark, Color = cs(WHITE, c[2]), Rate = 3, Lifetime = NumberRange.new(1.4, 2.2),
				Speed = NumberRange.new(0.3 * u, 0.8 * u), Size = ns(0.35 * u), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -0.8 * u, 0), RotSpeed = NumberRange.new(-60, 60) } },
			{ "^aur", { Texture = TEX.glow, Color = cs(c[1], c[3]), Rate = 0.6, Lifetime = NumberRange.new(1.2, 1.8),
				Speed = NumberRange.new(0.4 * u), Size = seq({ { 0, 0.9 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }),
				Acceleration = V3(0, 0.8 * u, 0) } },
		},
		pulse = {
			{ "^aur", "wave", { c[1], c[2], c[3] }, 0.7 },
			{ "^cur", "wave", { c[1], c[2], c[3] }, 0.9 },
			{ "^nstar", "breathe", nil, 2.2 },
		},
	}
end

AURA.Korallviathan = function(m, u)
	local c = C.Korallviathan
	return {
		emit = {
			{ "^coralT", { Texture = TEX.glow, Color = cs(WHITE, c[1]), Rate = 2, Lifetime = NumberRange.new(1.6, 2.4),
				Speed = NumberRange.new(0.6 * u, 1.2 * u), Size = seq({ { 0, 0.25 * u }, { 1, 0.5 * u } }), Transparency = seq({ { 0, 0.3 }, { 0.8, 0.5 }, { 1, 1 } }),
				Acceleration = V3(0, 1.5 * u, 0), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25) } },
			{ "^pearl", { Texture = TEX.spark, Color = cs(WHITE, c[1]), Rate = 4, Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(0.3 * u),
				Size = ns(0.5 * u), Transparency = seq({ { 0, 0.1 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(90) } },
		},
		pulse = {
			{ "^lum", "chase", { c[1], rgb(10, 90, 110) }, 2 },
			{ "^nlum", "chase", { c[1], rgb(10, 90, 110) }, 2 },
			{ "^lureOrb", "hue", { c[1], WHITE }, 1.4 },
			{ "^pearl", "breathe", nil, 1 },
		},
	}
end

AURA.Myzelosaurus = function(m, u)
	local c = C.Myzelosaurus
	return {
		emit = {
			{ "^m%dc", { Texture = TEX.glow, Color = cs(c[1], WHITE), Rate = 7, Lifetime = NumberRange.new(1.6, 2.6),
				Speed = NumberRange.new(0.3 * u, 0.8 * u), Size = seq({ { 0, 0.3 * u }, { 0.5, 0.7 * u }, { 1, 0 } }),
				Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), Acceleration = V3(0, 0.7 * u, 0), SpreadAngle = Vector2.new(70, 70),
				EmissionDirection = Enum.NormalId.Top } },
			{ "^hmc", { Texture = TEX.glow, Color = cs(c[1]), Rate = 2, Lifetime = NumberRange.new(1.6, 2.4),
				Speed = NumberRange.new(0.3 * u, 0.7 * u), Size = seq({ { 0, 0.15 * u }, { 0.5, 0.3 * u }, { 1, 0 } }),
				Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), Acceleration = V3(0, 0.6 * u, 0), SpreadAngle = Vector2.new(70, 70) } },
		},
		pulse = {
			{ "gi$", "breathe", nil, 1.3 },
			{ "^glow", "chase", { c[3], rgb(20, 80, 90) }, 1.5 },
		},
	}
end

AURA.Solarphoenix = function(m, u)
	local c = C.Solarphoenix
	local fire = function(rate, size, height)
		return { Texture = TEX.fire, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c[2]), ColorSequenceKeypoint.new(0.4, c[1]), ColorSequenceKeypoint.new(1, c[3]) }),
			Rate = rate * 2, Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(height * u, height * 1.6 * u),
			Size = seq({ { 0, size * 1.9 * u }, { 0.6, size * 1.5 * u }, { 1, 0.2 * u } }), Transparency = seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Top, Acceleration = V3(0, 3 * u, 0), SpreadAngle = Vector2.new(15, 15),
			RotSpeed = NumberRange.new(-80, 80), Rotation = NumberRange.new(0, 360), LightEmission = 1 }
	end
	return {
		emit = {
			{ "^s[56]$", { Texture = TEX.glow, Color = cs(c[1], c[3]), Rate = 5, Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(0),
				Size = seq({ { 0, 6 * u }, { 1, 9 * u } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.55 }, { 1, 1 } }), LightEmission = 1 } },
			{ "^s[56]$", fire(28, 1.6, 2) },
			{ "^s7$", fire(14, 1.1, 1.6) },
			{ "^cran$", fire(16, 1.0, 1.6) },
			{ "^wf[LR][03456]$", fire(7, 0.8, 1.2) },
			{ "^plume", fire(8, 0.8, 1.2) },
			{ "^s[56]$", { Texture = TEX.fireSpark, Color = cs(c[2], c[1]), Rate = 14, Lifetime = NumberRange.new(0.8, 1.4),
				Speed = NumberRange.new(2 * u, 4 * u), Size = seq({ { 0, 0.4 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Acceleration = V3(0, 2 * u, 0) } },
		},
		pulse = {
			{ "^crest", "flicker", { c[2], c[1], WHITE }, 9 },
			{ "^flame", "flicker", { c[2], c[1] }, 8 },
			{ "^plume", "flicker", { c[1], c[2] }, 7 },
			{ "^ember$", "hue", { c[2], WHITE }, 2 },
		},
		light = { pat = "^s5$", color = c[1], range = 14 },
	}
end

AURA.Bluetenhorn = function(m, u)
	local c = C.Bluetenhorn
	return {
		emit = {
			{ "^frillc$", { Texture = TEX.glow, Color = cs(c[1], rgb(255, 190, 220)), Rate = 12, Lifetime = NumberRange.new(2, 3),
				Speed = NumberRange.new(1 * u, 2 * u), Size = ns(0.8 * u), Transparency = seq({ { 0, 0.15 }, { 0.8, 0.3 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 60), Acceleration = V3(0.3 * u, -0.6 * u, 0), RotSpeed = NumberRange.new(-120, 120),
				Rotation = NumberRange.new(0, 360), LightEmission = 0.4, Squash = NumberSequence.new(0.6) } },
			{ "^tul%dc$", { Texture = TEX.spark, Color = cs(c[3]), Rate = 2, Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.3 * u),
				Size = ns(0.25 * u), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180) } },
		},
		pulse = {
			{ "^frillc$", "breathe", nil, 1.2 },
			{ "^tul%dc$", "breathe", nil, 1.5 },
			{ "^lb[LR]%dc$", "breathe", nil, 1.8 },
			{ "^tailFc$", "breathe", nil, 1.2 },
		},
	}
end

AURA.Runenpanzer = function(m, u)
	local c = C.Runenpanzer
	return {
		emit = {
			{ "^menT", { Texture = TEX.spark, Color = cs(c[1], WHITE), Rate = 3, Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(0.6 * u, 1.2 * u),
				Size = ns(0.4 * u), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), EmissionDirection = Enum.NormalId.Top,
				Acceleration = V3(0, 0.6 * u, 0), SpreadAngle = Vector2.new(30, 30) } },
			{ "^rcube$", { Texture = TEX.glow, Color = cs(c[1]), Rate = 3, Lifetime = NumberRange.new(0.8), Speed = NumberRange.new(0),
				Size = seq({ { 0, 1.5 * u }, { 1, 2.6 * u } }), Transparency = seq({ { 0, 0.6 }, { 1, 1 } }), LockedToPart = true } },
		},
		pulse = {
			{ "^mr", "chase", { c[1], rgb(10, 50, 90) }, 1.2 },
			{ "^rs", "chase", { c[1], rgb(10, 50, 90) }, 1.5 },
			{ "^rtl", "chase", { c[1], rgb(10, 50, 90) }, 2 },
			{ "^rh", "hue", { c[1], WHITE }, 1 },
			{ "^rc[TB]?$", "hue", { c[1], WHITE }, 1.4 },
		},
	}
end

-- 20.12.2026 Kronen-Aura (Teilnamen wie im gebauten Modell: Gelenk-Teile heissen Body/Head/FootL): goldener Schein um den Körper, aufsteigende Glut, Funkeln an den Kronen-Spitzen,
-- Lauflicht auf dem Rückenkamm, goldene Adern und Krone pulsieren, violetter Dunst an den Füssen.
AURA.Kronarok = function(m, u)
	local c = C.Kronarok
	return {
		emit = {
			{ "^Body$", { Texture = TEX.glow, Color = cs(c[1], c[2]), Rate = 5, Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(0),
				Size = seq({ { 0, 5 * u }, { 1, 8 * u } }), Transparency = seq({ { 0, 1 }, { 0.35, 0.72 }, { 1, 1 } }), LightEmission = 1 } },
			{ "^s[68]$", { Texture = TEX.fireSpark, Color = cs(c[1], c[2]), Rate = 12, Lifetime = NumberRange.new(1, 1.8),
				Speed = NumberRange.new(1 * u, 2.2 * u), Size = seq({ { 0, 0.45 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(50, 50), Acceleration = V3(0, 1.5 * u, 0), LightEmission = 1 } },
			{ "^crown[MIO][LR]?t$", { Texture = TEX.spark, Color = cs(WHITE, c[1]), Rate = 5, Lifetime = NumberRange.new(0.6, 1.1),
				Speed = NumberRange.new(0.3 * u, 0.9 * u), Size = seq({ { 0, 0.55 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-120, 120), LightEmission = 1 } },
			{ "^bladeE$", { Texture = TEX.spark, Color = cs(c[1], c[2]), Rate = 4, Lifetime = NumberRange.new(0.5, 0.9),
				Speed = NumberRange.new(0.2 * u, 0.6 * u), Size = seq({ { 0, 0.4 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180) } },
			{ "^Foot[LR]$", { Texture = TEX.smoke, Color = cs(c[2], rgb(60, 30, 110)), Rate = 2, Lifetime = NumberRange.new(1.4, 2.2),
				Speed = NumberRange.new(0.2 * u, 0.5 * u), Size = seq({ { 0, 1 * u }, { 1, 2.6 * u } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.65 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(70, 70), EmissionDirection = Enum.NormalId.Top, Acceleration = V3(0, 0.3 * u, 0), LightEmission = 0.5 } },
		},
		pulse = {
			{ "^ridgec%d$", "chase", { c[1], rgb(90, 40, 150) }, 1.2 },
			{ "^crown[MIO][LR]?c$", "hue", { c[1], c[3] }, 1.5 },
			{ "^crown[MIO][LR]?t$", "hue", { c[1], WHITE }, 1.1 },
			{ "^vein", "wave", { c[1], rgb(255, 120, 200), c[2] }, 0.8 },
			{ "^bracer[LR]$", "hue", { c[1], rgb(255, 150, 30) }, 1.3 }, -- kein Weiss an den Armen (Wunsch des Nutzers)
			{ "^eye[LR]$", "hue", { c[1], WHITE }, 1 },
		},
		light = { pat = "^Head$", color = c[1], range = 14 },
	}
end

-- 21.12.2026: kleine Auren der 10 gekauften Drachen (Limited, Secret), Schlüssel = Drachen-ID
-- 21.12.2026: dazu die 5 Weihnachts-Dinos (XmasAuras)
for _, name in { "DragonAuras", "XmasAuras" } do
	local module = script.Parent and script.Parent:FindFirstChild(name)
	local ok, list = pcall(require, module)
	if ok and type(list) == "table" then
		for id, make in list do
			AURA[id] = make
		end
	end
end

local function lerpList(list, k)
	local n = #list
	if n == 1 then return list[1] end
	k = (k % 1) * n
	local i = math.floor(k)
	return list[i + 1]:Lerp(list[(i + 1) % n + 1], k - i)
end

function SpecialFx.aura(model: Model, id: string)
	local make = AURA[id]
	if not make then return { Destroy = function() end } end
	local u = unit(model)
	local spec = make(model, u)
	local made: { Instance } = {}
	for _, e in spec.emit or {} do
		local list = parts(model, e[1])
		local props = table.clone(e[2])
		if #list > 1 and props.Rate then props.Rate = props.Rate * math.max(0.35, 2 / #list) * 1.5 end
		-- Richtung in Modell-Achsen (Dir) oder Oben/Unten in Weltachsen: passende Fläche des Teils wählen
		local dir = props.Dir
		props.Dir = nil
		if not dir and props.EmissionDirection == Enum.NormalId.Top then dir = V3(0, 1, 0) end
		if not dir and props.EmissionDirection == Enum.NormalId.Bottom then dir = V3(0, -1, 0) end
		local w = if dir then model:GetPivot():VectorToWorldSpace(dir).Unit else nil
		for _, p in list do
			local pr = props
			if w then
				local best, bestDot = Enum.NormalId.Top, -2
				for _, nid in Enum.NormalId:GetEnumItems() do
					local d = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(nid)):Dot(w)
					if d > bestDot then best, bestDot = nid, d end
				end
				pr = table.clone(props)
				pr.EmissionDirection = best
			end
			table.insert(made, emitter(p, pr))
		end
	end
	-- 21.12.2026: feiner Leuchtring am Boden (Weihnachts-Dinos); z = Mitte des Körpers, in Einheiten u
	if spec.ring and model.PrimaryPart then
		local a = Instance.new("Attachment")
		a.Name = "AuraRing"
		a.Position = V3(0, 0.15 * u, (spec.ring.z or 0) * u)
		a.Parent = model.PrimaryPart
		table.insert(made, a)
		table.insert(made, emitter(a, spec.ring.props))
	end
	if spec.light then
		local p = one(model, spec.light.pat)
		if p then
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = spec.light.color, spec.light.range * u, 1.2, false
			l.Parent = p
			table.insert(made, l)
		end
	end
	-- Pulse: Startwerte merken, damit Destroy alles zurücksetzt
	local jobs = {}
	for _, pl in spec.pulse or {} do
		local list = parts(model, pl[1])
		table.sort(list, function(a, b) return a.Name < b.Name end)
		for i, p in list do
			table.insert(jobs, { p = p, kind = pl[2], colors = pl[3], speed = pl[4], i = i, n = #list, c0 = p.Color, t0 = p.Transparency })
		end
	end
	-- Kreisende Teile (Meteore, Seelenkugeln) und drehende Zahnräder: Motor6D-Versatz bewegen
	local movers = {}
	local function addMovers(pat, kind, speed)
		for _, p in parts(model, pat) do
			for _, j in model:GetDescendants() do
				if j:IsA("Motor6D") and j.Part1 == p then
					table.insert(movers, { j = j, c1 = j.C1, kind = kind, speed = speed, phase = rand() * TAU })
				end
			end
			if p:FindFirstChildWhichIsA("WeldConstraint") or p.Anchored then
				table.insert(movers, { p = p, cf = p.CFrame, kind = kind, speed = speed, phase = rand() * TAU, u = u })
			end
		end
	end
	if spec.orbit then addMovers(spec.orbit.pat, "bob", spec.orbit.speed) end
	local t = 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		for _, j in jobs do
			local p, sp = j.p, j.speed
			local ph = (j.i - 1) / math.max(j.n, 1)
			if j.kind == "breathe" then
				p.Transparency = j.t0 + (0.55 - j.t0) * (0.5 + 0.5 * math.sin(t * sp * TAU + ph * TAU))
			elseif j.kind == "hue" then
				p.Color = lerpList(j.colors, t * sp * 0.5)
			elseif j.kind == "chase" then
				local k = 0.5 + 0.5 * math.sin((t * sp - ph) * TAU)
				p.Color = j.colors[2]:Lerp(j.colors[1], k)
			elseif j.kind == "wave" then
				p.Color = lerpList(j.colors, t * sp * 0.35 + ph * 0.6)
			elseif j.kind == "flicker" then
				p.Color = lerpList(j.colors, t * sp * 0.1 + ph + math.noise(t * sp, j.i) * 0.6)
			end
		end
		for _, mv in movers do
			local off = CF(0, math.sin(t * mv.speed * TAU + mv.phase) * 0.25, 0)
			if mv.j then
				mv.j.C1 = mv.c1 * off
			elseif mv.p then
				mv.p.CFrame = mv.cf * CF(0, math.sin(t * mv.speed * TAU + mv.phase) * 0.25 * mv.u, 0)
			end
		end
	end)
	return {
		Destroy = function()
			conn:Disconnect()
			for _, inst in made do inst:Destroy() end
			for _, j in jobs do
				if j.p.Parent then j.p.Color, j.p.Transparency = j.c0, j.t0 end
			end
			for _, mv in movers do
				if mv.j and mv.j.Parent then mv.j.C1 = mv.c1 end
				if mv.p and mv.p.Parent then mv.p.CFrame = mv.cf end
			end
		end,
	}
end

-------------------------------------------------------------------------------- Kontext für Vorschau
function SpecialFx.ctx(Kit, folder: Instance, scale: number?)
	local Clock = Kit.Clock
	local ctx = { folder = folder, q = 2, s = scale or 1, screen = false, tier = 3 }
	ctx.n = function(k) return math.max(1, math.floor(k + 0.5)) end
	ctx.add = function() end
	ctx.alive = function() return folder.Parent ~= nil end
	ctx.later = function(sec, fn)
		Clock.delay(sec, function()
			local ok, err = pcall(fn)
			if not ok then warn("[SpecialFx] " .. tostring(err)) end
		end)
	end
	ctx.step = function(fn)
		local t = 0
		local stop
		stop = Clock.listen(function(dt)
			t += dt
			local ok, keep = pcall(fn, dt, t)
			if not ok or not keep then
				if stop then stop() end
				if not ok then warn("[SpecialFx] " .. tostring(keep)) end
			end
		end)
	end
	return ctx
end

-------------------------------------------------------------------------------- Angriffe
local ATTACK = {}

-- Lineare Bewegung eines Teils über die Angriffs-Uhr
local function fly(Kit, ctx, p: BasePart, a: Vector3, b: Vector3, secs: number, arc: number?, done: (() -> ())?)
	ctx.step(function(_, t)
		if p.Parent == nil then return false end
		local k = math.min(t / secs, 1)
		local pos = a:Lerp(b, k) + V3(0, (arc or 0) * 4 * k * (1 - k), 0)
		local nxt = a:Lerp(b, math.min(k + 0.02, 1)) + V3(0, (arc or 0) * 4 * (k + 0.02) * (1 - k - 0.02), 0)
		p.CFrame = if (nxt - pos).Magnitude > 1e-3 then CFrame.lookAt(pos, nxt) else CF(pos)
		if k >= 1 then
			if done then done() end
			return false
		end
		return true
	end)
end

local function neon(Kit, ctx, props)
	props.Material = Enum.Material.Neon
	return Kit.part(ctx, props)
end

-- Weiches Überschwingen (wächst über 1 hinaus und federt zurück)
local function backOut(x: number): number
	x = math.clamp(x, 0, 1) - 1
	return 1 + 2.70158 * x * x * x + 1.70158 * x * x
end

-- Ziel einfärben (Teile-Farben zur Mischfarbe hin), Rückgabe: Funktion zum exakten Zurücksetzen
local function tint(model: Model, color: Color3, amount: number)
	local saved = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			saved[d] = d.Color
			d.Color = d.Color:Lerp(color, amount)
		end
	end
	local api = {}
	function api.set(a: number)
		for p, c in saved do
			if p.Parent then p.Color = c:Lerp(color, a) end
		end
	end
	function api.restore()
		for p, c in saved do
			if p.Parent then p.Color = c end
		end
		table.clear(saved)
	end
	return api
end

-- Hinterster sichtbarer Teil (Schwanzspitze). Einmal suchen, Position folgt danach der Animation.
local function tailTipPart(A: Model): BasePart?
	local cf = A:GetPivot()
	local best, bestZ = nil, -math.huge
	for _, d in A:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d ~= A.PrimaryPart then
			local z = cf:PointToObjectSpace(d.Position).Z -- Dino schaut nach -Z, hinten = +Z
			if z > bestZ then
				best, bestZ = d, z
			end
		end
	end
	return best
end

-- Sprung: Angreifer springt im Bogen vor das Ziel (t0..t1), bleibt dort und springt zurück (b0..b1).
-- Nur PivotTo; die Ausgangslage wird am Ende (und bei Abbruch) exakt wiederhergestellt.
local function leap(ctx, A: Model, T: Model, t0: number, t1: number, b0: number, b1: number, height: number): Vector3
	local pv = A:GetPivot()
	local _, sa = bbox(A)
	local _, st = bbox(T)
	local from = pv.Position
	local flat = (T:GetPivot().Position - from) * V3(1, 0, 1)
	local dist = flat.Magnitude
	local stop = math.max(st.X, st.Z) * 0.45 + math.max(sa.X, sa.Z) * 0.3
	local land = if dist > 0.01 then from + flat.Unit * math.max(dist - stop, 0) else from
	local turn = pv - pv.Position
	ctx.step(function(_, t)
		if A.Parent == nil then return false end
		if ctx.alive and not ctx.alive() then
			A:PivotTo(pv)
			return false
		end
		local pos
		if t < t0 then
			pos = from
		elseif t < t1 then
			local k = (t - t0) / (t1 - t0)
			pos = from:Lerp(land, k) + V3(0, height * 4 * k * (1 - k), 0)
		elseif t < b0 then
			pos = land
		elseif t < b1 then
			local k = (t - b0) / (b1 - b0)
			pos = land:Lerp(from, k) + V3(0, height * 2.4 * k * (1 - k), 0)
		else
			A:PivotTo(pv)
			return false
		end
		A:PivotTo(CF(pos) * turn)
		return true
	end)
	return land
end

-- Rune aus drei Strichen (wie auf dem Panzer), liegt in der XZ-Ebene von cf
local function rune(Kit, ctx, cf: CFrame, s: number, color: Color3, life: number): { BasePart }
	return {
		neon(Kit, ctx, { Size = V3(0.18 * s, 0.12, 1.1 * s), Color = color, CFrame = cf, Life = life, FadeIn = 0.06 }),
		neon(Kit, ctx, { Size = V3(0.18 * s, 0.12, 0.65 * s), Color = color, CFrame = cf * CF(0.22 * s, 0, -0.2 * s) * CFrame.Angles(0, 0.8, 0), Life = life, FadeIn = 0.06 }),
		neon(Kit, ctx, { Size = V3(0.18 * s, 0.12, 0.65 * s), Color = color, CFrame = cf * CF(-0.22 * s, 0, 0.22 * s) * CFrame.Angles(0, 0.8, 0), Life = life, FadeIn = 0.06 }),
	}
end

-- Echtes Terrain-Wasser für kurze Zeit. Der Terrain-Zustand im Bereich wird vorher gelesen und danach exakt
-- zurückgeschrieben (auch bei Abbruch des Effekts). Rückgabe nil, wenn Terrain nicht lesbar ist.
local function waterTerrain(ctx, base: Vector3, radius: number, maxH: number)
	local terrain = workspace.Terrain
	local lo = V3(math.floor((base.X - radius - 4) / 4) * 4, math.floor((base.Y - 4) / 4) * 4, math.floor((base.Z - radius - 4) / 4) * 4)
	local hi = V3(math.ceil((base.X + radius + 4) / 4) * 4, math.ceil((base.Y + maxH + 8) / 4) * 4, math.ceil((base.Z + radius + 4) / 4) * 4)
	local region = Region3.new(lo, hi)
	local ok, mats, occ = pcall(terrain.ReadVoxels, terrain, region, 4)
	if not ok then
		return nil
	end
	local api = { done = false }
	function api.set(h: number, r: number)
		if api.done then return end
		terrain:WriteVoxels(region, 4, mats, occ)
		if h > 0.6 and r > 0.6 then
			terrain:FillCylinder(CF(base + V3(0, h * 0.5, 0)), h, r, Enum.Material.Water)
		end
	end
	function api.restore()
		if api.done then return end
		api.done = true
		pcall(terrain.WriteVoxels, terrain, region, 4, mats, occ)
	end
	local con
	con = ctx.folder.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			api.restore()
			con:Disconnect()
		end
	end)
	return api
end

-- Pilz aus Blöcken (Stiel, Ring, leuchtende Lamellen, gestufter Hut mit weissen Tupfen). api.set(k) = Wachstum 0..1(+)
local function mushroom(Kit, ctx, base: Vector3, h: number, r: number, capColor: Color3, gillColor: Color3, life: number)
	local items, spots = {}, {}
	local cream = rgb(245, 238, 222)
	local function add(p: BasePart, off: Vector3, size: Vector3)
		table.insert(items, { p = p, off = off, size = size })
		return p
	end
	local function mk(color: Color3, isNeon: boolean?)
		local props = { Size = V3(0.1, 0.1, 0.1), Color = color, CFrame = CF(base), Life = life }
		return if isNeon then neon(Kit, ctx, props) else Kit.part(ctx, props)
	end
	add(mk(cream), V3(0, h * 0.5, 0), V3(r * 0.5, h, r * 0.5))
	add(mk(rgb(225, 215, 195)), V3(0, h * 0.72, 0), V3(r * 0.8, r * 0.1, r * 0.8))
	add(mk(gillColor, true), V3(0, h + r * 0.04, 0), V3(r * 1.75, r * 0.12, r * 1.75))
	add(mk(capColor), V3(0, h + r * 0.24, 0), V3(r * 2.1, r * 0.34, r * 2.1))
	add(mk(capColor), V3(0, h + r * 0.55, 0), V3(r * 1.6, r * 0.3, r * 1.6))
	add(mk(capColor), V3(0, h + r * 0.8, 0), V3(r * 0.95, r * 0.24, r * 0.95))
	for i = 1, 8 do
		local a = i / 8 * TAU + 0.3
		local onTop = i % 2 == 0
		local rr = if onTop then r * 0.55 else r * 0.92
		local y = if onTop then h + r * 0.72 else h + r * 0.43
		table.insert(spots, add(mk(WHITE), V3(math.cos(a) * rr, y, math.sin(a) * rr), V3(r * 0.28, r * 0.1, r * 0.28)))
	end
	add(mk(WHITE), V3(0, h + r * 0.94, 0), V3(r * 0.32, r * 0.08, r * 0.32))
	local api = { spots = spots, items = items }
	function api.set(k: number)
		local kk = math.max(k, 0.02)
		for _, it in items do
			if it.p.Parent and not it.loose then
				it.p.Size = it.size * kk
				it.p.CFrame = CF(base + it.off * kk)
			end
		end
	end
	function api.top(k: number): Vector3
		return base + V3(0, (h + r * 0.98) * k, 0)
	end
	api.set(0)
	return api
end

-- 1 Plasmakanone: vier Rohre laden, Zwillings-Salven, Plasma-Einschlag mit Ring und Funken
ATTACK.Mechatyrann = function(Kit, ctx, A, T, u)
	local c = C.Mechatyrann
	local muz = parts(A, "^gunMuz")
	local tgt = center(T)
	for _, m in muz do
		Kit.glow(ctx, m.Position, 3 * u, c[1], { life = 0.55, from = 0.1, to = 1, peak = 0.9 })
		Kit.inward(ctx, m.Position, 3 * u, c[1], 40, 0.5)
	end
	for _, p in parts(A, "^gunRing") do
		Kit.tween(p, 0.5, { Color = WHITE })
	end
	for salvo = 0, 2 do
		ctx.later(0.55 + salvo * 0.22, function()
			for i, m in muz do
				local a = m.Position
				local hit = tgt + V3((rand() - 0.5) * 2 * u, (rand() - 0.5) * 2 * u, (rand() - 0.5) * 2 * u)
				local bolt = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(0.9, 0.9, 0.9) * u, Color = c[1], CFrame = CF(a), Life = 1.2 })
				Kit.trail(bolt, c[1], 0.8 * u, 0.18, WHITE)
				Kit.flash(ctx, a, 2.5 * u, c[1], 0.12)
				local beam = Kit.streak(ctx, a, hit, 0.45 * u, c[1], { life = 0.4 })
				ctx.later(0.12, function() Kit.streakOut(beam, 0.2) end)
				fly(Kit, ctx, bolt, a, hit, 0.18 + i * 0.02, 0, function()
					bolt.Transparency = 1
					Kit.flash(ctx, hit, 4 * u, c[1])
					Kit.sparks(ctx, hit, 8, c[1])
				end)
			end
		end)
	end
	ctx.later(1.35, function()
		local g = ground(T)
		Kit.glow(ctx, tgt, 9 * u, c[1], { life = 0.6, to = 1.4 })
		Kit.star(ctx, tgt, 7 * u, WHITE, { life = 0.5 })
		Kit.softRing(ctx, CF(g + V3(0, 0.2, 0)), 2 * u, 18 * u, c[1], 0.7)
		Kit.softRing(ctx, Kit.facing(tgt, (tgt - center(A)).Unit), 1 * u, 10 * u, WHITE, 0.4)
		Kit.lightning(ctx, tgt + V3(-3 * u, 4 * u, 0), tgt, c[1], 0.3 * u, 1.2 * u, 0.4)
		Kit.lightning(ctx, tgt + V3(3 * u, 4 * u, 2 * u), tgt, c[1], 0.3 * u, 1.2 * u, 0.4)
		Kit.sparks(ctx, tgt, 30, c[1], { speed = 30 * u })
		Kit.light(ctx, tgt, c[1], 30 * u, 0.6, 8)
	end)
	ctx.later(1.6, function()
		for _, p in parts(A, "^gunRing") do Kit.tween(p, 0.6, { Color = c[1] }) end
	end)
end

-- 2 Kometensturz: Kern leuchtet auf, ein Komet stürzt aus dem All auf das Ziel, zwei Splitter folgen
ATTACK.Sternschwinge = function(Kit, ctx, A, T, u)
	local c = C.Sternschwinge
	local nuc = posOf(A, "^nucleus")
	Kit.glow(ctx, nuc, 5 * u, c[1], { life = 0.6, from = 0.2, peak = 0.8 })
	Kit.star(ctx, nuc, 6 * u, WHITE, { life = 0.6, spin = 120 })
	Kit.outward(ctx, nuc, 4 * u, c[1], 40, 0.5)
	local tgt = center(T)
	local g = ground(T)
	local dir = (tgt - center(A)) * V3(1, 0, 1)
	dir = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 0, 1)
	local function comet(delay, size, offset, last)
		ctx.later(delay, function()
			local hit = g + offset
			local from = hit + V3(0, 32 * u, 0) - dir * 18 * u
			local core = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(size, size, size) * u, Color = WHITE, CFrame = CF(from), Life = 1.5 })
			local shell = Kit.part(ctx, { Shape = Enum.PartType.Ball, Size = V3(size, size, size) * u * 1.35, Color = rgb(60, 150, 255), Transparency = 0.45,
				Material = Enum.Material.Neon, CFrame = CF(from), Life = 1.5 })
			Kit.trail(core, c[1], size * 1.4 * u, 0.5, c[2])
			Kit.trail(shell, c[3], size * 0.8 * u, 0.25, c[3])
			local em = emitter(core, { Texture = TEX.fireSpark, Color = cs(c[3], c[1]), Rate = 80, Lifetime = NumberRange.new(0.3, 0.6),
				Speed = NumberRange.new(2 * u, 6 * u), Size = seq({ { 0, size * 0.6 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(30, 30), EmissionDirection = Enum.NormalId.Back })
			local tail = Kit.streak(ctx, from, from, size * 1.3 * u, rgb(60, 150, 255), { life = 1.5 })
			local tail2 = Kit.streak(ctx, from, from, size * 0.8 * u, c[3], { life = 1.5 })
			local travel = (hit - from).Unit
			ctx.step(function()
				if shell.Parent and core.Parent then shell.CFrame = core.CFrame end
				local alive = core.Parent ~= nil and core.Transparency < 1
				if alive then
					Kit.setStreak(tail, core.Position - travel * size * 9 * u, core.Position)
					Kit.setStreak(tail2, core.Position - travel * size * 4 * u, core.Position)
				else
					Kit.streakOut(tail, 0.15)
					Kit.streakOut(tail2, 0.15)
				end
				return alive
			end)
			fly(Kit, ctx, core, from, hit, 0.45, 0, function()
				core.Transparency, shell.Transparency = 1, 1
				em.Enabled = false
				Kit.flash(ctx, hit + V3(0, size * u, 0), size * 6 * u, c[1], 0.2)
				Kit.glow(ctx, hit + V3(0, size * u, 0), size * 8 * u, c[3], { life = 0.7, color2 = c[2] })
				Kit.softRing(ctx, CF(hit + V3(0, 0.3, 0)), size * u, size * 12 * u, c[1], 0.8)
				Kit.sparks(ctx, hit, if last then 50 else 20, c[3], { speed = 35 * u })
				Kit.puff(ctx, hit, if last then 18 else 8, { Texture = TEX.smoke, Color = cs(c[2], rgb(40, 30, 70)), Lifetime = NumberRange.new(0.8, 1.4),
					Speed = NumberRange.new(4 * u, 10 * u), Size = seq({ { 0, 2 * u }, { 1, 5 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }),
					SpreadAngle = Vector2.new(80, 80), EmissionDirection = Enum.NormalId.Top, LightEmission = 0.2 })
				Kit.light(ctx, hit + V3(0, 3 * u, 0), c[1], 40 * u, 0.8, 8)
				if last then
					Kit.star(ctx, hit + V3(0, 3 * u, 0), 12 * u, WHITE, { life = 0.6 })
					for i = 1, 6 do
						local a = i / 6 * TAU
						local r = neon(Kit, ctx, { Size = V3(0.8, 0.8, 0.8) * u, Color = c[3], CFrame = CF(hit + V3(0, u, 0)), Life = 1.2 })
						Kit.toss(r, V3(math.cos(a) * 14 * u, 16 * u, math.sin(a) * 14 * u), 0.9, 50 * u)
						Kit.fade({ r }, 1)
					end
				end
			end)
		end)
	end
	comet(0.45, 1.4, V3(4 * u, 0, -3 * u), false)
	comet(0.65, 1.4, V3(-4 * u, 0, 3 * u), false)
	comet(0.9, 3.2, V3(), true)
end

-- 3 Seelensense: Phantomraptor springt dem Ziel entgegen, zwei Sensenhiebe im Takt der Krallen, Seelen fliegen in seine Laterne, Rücksprung
ATTACK.Phantomraptor = function(Kit, ctx, A, T, u)
	local c = C.Phantomraptor
	local I = SpecialFx.IMPACT.Phantomraptor
	local tgt = center(T)
	Kit.puff(ctx, center(A), 16, { Texture = TEX.smoke, Color = cs(c[1], c[2]), Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(3 * u, 6 * u), Size = seq({ { 0, 2 * u }, { 1, 4 * u } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180) })
	Kit.glow(ctx, posOf(A, "^lcore"), 4 * u, c[1], { life = 0.5 })
	local from = center(A)
	local land = leap(ctx, A, T, I - 0.3, I - 0.02, I + 1.25, I + 1.6, 6 * u)
	-- Geisterspur beim Sprung
	ctx.later(I - 0.3, function()
		local s1 = Kit.streak(ctx, from, from, 2.4 * u, c[1], { life = 0.8 })
		local s2 = Kit.streak(ctx, from, from, 1 * u, WHITE, { life = 0.8 })
		ctx.step(function(_, t)
			local p = center(A)
			Kit.setStreak(s1, from, p)
			Kit.setStreak(s2, from, p)
			if t > 0.32 then
				Kit.streakOut(s1, 0.3)
				Kit.streakOut(s2, 0.25)
				return false
			end
			return true
		end)
		Kit.puff(ctx, from, 14, { Texture = TEX.smoke, Color = cs(c[1], c[3]), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(2 * u, 5 * u),
			Size = seq({ { 0, 1.5 * u }, { 1, 3.5 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 40) })
	end)
	local dir = ((tgt - land) * V3(1, 0, 1))
	dir = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 0, -1)
	local look = CFrame.lookAt(tgt, tgt + dir)
	ctx.later(I, function()
		local s1 = Kit.arc(ctx, look * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(35)), 7 * u, -math.pi * 0.6, math.pi * 0.6, 1.6 * u, c[1], { mode = "moon", life = 0.7 })
		Kit.wipe(s1, 0.4)
		Kit.flash(ctx, tgt, 6 * u, c[1])
		Kit.sparks(ctx, tgt, 14, c[1])
	end)
	ctx.later(I + 0.25, function()
		local s2 = Kit.arc(ctx, look * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(-35)), 7 * u, -math.pi * 0.6, math.pi * 0.6, 1.6 * u, c[1], { mode = "moon", life = 0.7 })
		Kit.wipe(s2, 0.4)
		Kit.flash(ctx, tgt, 7 * u, WHITE)
		Kit.softRing(ctx, Kit.facing(tgt, look.LookVector), u, 14 * u, c[1], 0.5)
		Kit.sparks(ctx, tgt, 20, c[1])
	end)
	-- Seelen in die Laterne (der Raptor steht dabei direkt vor dem Ziel)
	ctx.later(I + 0.4, function()
		for i = 1, 6 do
			ctx.later(i * 0.06, function()
				local a = tgt + V3((rand() - 0.5) * 3 * u, (rand() - 0.2) * 3 * u, (rand() - 0.5) * 3 * u)
				local soul = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(0.7, 0.7, 0.7) * u, Color = c[1], CFrame = CF(a), Life = 1.2 })
				Kit.trail(soul, c[1], 0.7 * u, 0.35, c[2])
				emitter(soul, { Texture = TEX.smoke, Color = cs(c[1], c[2]), Rate = 30, Lifetime = NumberRange.new(0.3, 0.5),
					Speed = NumberRange.new(0.2), Size = seq({ { 0, 0.8 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }) })
				fly(Kit, ctx, soul, a, posOf(A, "^lcore"), 0.4, 4 * u, function()
					soul.Transparency = 1
					Kit.glow(ctx, posOf(A, "^lcore"), 3 * u, c[1], { life = 0.3 })
				end)
			end)
		end
	end)
	ctx.later(I + 1.2, function()
		Kit.star(ctx, posOf(A, "^lcore"), 5 * u, c[1], { life = 0.5 })
		Kit.outward(ctx, posOf(A, "^lcore"), 3 * u, c[1], 30, 0.4)
	end)
end

-- 4 Zeitfessel: Chronodon dreht sich um, stampft rückwärts zum Ziel und schlägt den Stachelschwanz darauf. Der Schwanz bleibt
-- auf dem Ziel liegen, goldene Zeit-Stacheln bohren sich hinein und halten es fest. Während dem Festhalten kein weiterer Treffer:
-- rote Lebenskugeln laufen den echten Schwanz entlang in den Körper (Lebensraub), Chronodon heilt sich. Dann lässt er los und kehrt zurück.
ATTACK.Chronodon = function(Kit, ctx, A, T, u)
	local c = C.Chronodon
	local I = SpecialFx.IMPACT.Chronodon
	local HOLD = 1.5
	local tipP = tailTipPart(A)
	local function tip(): Vector3
		return if tipP and tipP.Parent then tipP.Position else center(A)
	end
	local tgt = center(T)
	local _, ts = bbox(T)
	local R = math.max(ts.X, ts.Z) * 0.42 + 0.8 * u
	local LIFE = c[1]:Lerp(rgb(255, 40, 60), 0.85)
	local function ease(k: number): number
		k = math.clamp(k, 0, 1)
		return k * k * (3 - 2 * k)
	end
	-- Weg: umdrehen, rückwärts stampfen bis die Schwanzspitze über dem Ziel liegt, am Ende zurück an den alten Platz
	local pv = A:GetPivot()
	local off = pv:PointToObjectSpace(tip())
	local rot = (pv - pv.Position) * CFrame.Angles(0, math.pi, 0)
	local dest = V3(tgt.X, pv.Position.Y, tgt.Z) - rot:VectorToWorldSpace(off) * V3(1, 0, 1)
	local T0, T1 = 0.3, I - 0.1
	local R0, R1 = I + HOLD, I + HOLD + 0.45
	ctx.step(function(_, t)
		if A.Parent == nil then return false end
		if (ctx.alive and not ctx.alive()) or t >= R1 then
			A:PivotTo(pv)
			return false
		end
		if t < T0 then
			A:PivotTo(pv * CFrame.Angles(0, math.pi * ease(t / T0), 0))
		elseif t < T1 then
			local k = (t - T0) / (T1 - T0)
			local hop = math.abs(math.sin(k * math.pi * 3)) * 0.5 * u
			A:PivotTo(CF(pv.Position:Lerp(dest, ease(k)) + V3(0, hop, 0)) * rot)
		elseif t < R0 then
			local shake = if t > I and t < I + 0.18 then V3(math.sin(t * 90), 0, math.cos(t * 70)) * 0.15 * u else V3()
			A:PivotTo(CF(dest + shake) * rot)
		else
			local k = ease((t - R0) / (R1 - R0))
			A:PivotTo(CF(dest:Lerp(pv.Position, k)) * rot * CFrame.Angles(0, math.pi * k, 0))
		end
		return true
	end)
	-- Anlauf: Sanduhren glühen, Schwanzspitze lädt sich auf, Staub bei jedem Stampfer
	for _, p in parts(A, "^hg%dsd") do Kit.glow(ctx, p.Position, 2 * u, c[1], { life = 0.5 }) end
	Kit.glow(ctx, tip(), 3 * u, c[1], { life = I, from = 0.1, peak = 0.95 })
	for i = 1, 3 do
		ctx.later(T0 + (T1 - T0) * (i - 0.5) / 3, function()
			Kit.puff(ctx, ground(A), 8, { Texture = TEX.smoke, Color = cs(rgb(150, 140, 120), rgb(90, 85, 80)), Lifetime = NumberRange.new(0.4, 0.7),
				Speed = NumberRange.new(3 * u, 6 * u), Size = seq({ { 0, 1 * u }, { 1, 2.2 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(70, 70) })
		end)
	end
	ctx.later(I, function()
		-- Schlag: Schwanz kracht aufs Ziel
		Kit.flash(ctx, tip(), 6 * u, c[1])
		Kit.sparks(ctx, tip(), 22, c[1], { speed = 24 * u })
		Kit.softRing(ctx, CF(ground(T) + V3(0, 0.3, 0)), R, R * 3, c[1], 0.5)
		Kit.light(ctx, tip(), c[1], 22 * u, 0.5, 5)
		-- Zeit-Stacheln: bohren sich von der Schwanzspitze ins Ziel und folgen dem Schwanz
		local spikes = {}
		local N = 7
		for i = 1, N do
			local a = i / N * TAU
			local dir = V3(math.cos(a) * 0.75, -0.7, math.sin(a) * 0.75).Unit
			table.insert(spikes, { dir = dir, p = neon(Kit, ctx, { Size = V3(0.4, 0.4, 0.1) * u, Color = if i % 2 == 0 then c[3] else c[1], CFrame = CF(tip()), Life = HOLD + 0.4 }) })
		end
		local core = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(1.4, 1.4, 1.4) * u, Color = c[1], CFrame = CF(tip()), Life = HOLD + 0.4 })
		local L = R * 0.95
		ctx.step(function(_, t)
			if core.Parent == nil then return false end
			local k = if t < HOLD then backOut(math.min(t / 0.14, 1)) else math.max(1 - (t - HOLD) / 0.2, 0)
			local o = tip()
			for _, s in spikes do
				local len = math.max(L * k, 0.05)
				s.p.Size = V3(0.42 * u, 0.42 * u, len)
				s.p.CFrame = CFrame.lookAt(o, o + s.dir) * CF(0, 0, -len * 0.5)
			end
			core.CFrame = CF(o)
			core.Size = V3(1, 1, 1) * (1.2 + 0.25 * math.sin(t * 16)) * u
			return t < HOLD + 0.25
		end)
		-- goldene Klammer um das Ziel
		local ring = Kit.hoop(ctx, CF(V3(tgt.X, ground(T).Y + ts.Y * 0.35, tgt.Z)), R * 2.2, c[1], 0.06, 0, HOLD)
		-- Ziel festgenagelt: leicht in den Boden gedrückt, pulsiert rot. Wird am Ende exakt zurückgesetzt.
		local tpv = T:GetPivot()
		local tn = tint(T, rgb(55, 55, 75), 0.35)
		ctx.step(function(_, t)
			if (ctx.alive and not ctx.alive()) or t >= HOLD or T.Parent == nil then
				tn.restore()
				if T.Parent then T:PivotTo(tpv) end
				return false
			end
			tn.set(0.45 + 0.2 * math.sin(t * 14))
			local press = math.min(t / 0.1, 1) * 0.35 * u
			T:PivotTo(tpv * CF(math.sin(t * 50) * 0.06 * u, -press, 0))
			return true
		end)
		-- Lebensraub: Kugeln laufen vom Ziel durch den echten Schwanz in den Körper
		local chain = {}
		for _, n in { "Tail3", "Tail2", "Tail1", "Body" } do
			local p = A:FindFirstChild(n, true)
			if p and p:IsA("BasePart") then table.insert(chain, p) end
		end
		local function path(k: number): Vector3
			local pts = { tgt, tip() }
			for _, p in chain do table.insert(pts, p.Position) end
			local n = #pts - 1
			local x = math.clamp(k, 0, 1) * n
			local i = math.min(math.floor(x) + 1, n)
			return pts[i]:Lerp(pts[i + 1], x - (i - 1))
		end
		for i = 1, 18 do
			ctx.later(0.15 + i * 0.07, function()
				local orb = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(1.5, 1.5, 1.5) * u, Color = LIFE, CFrame = CF(tgt), Life = 0.9 })
				Kit.trail(orb, LIFE, 0.8 * u, 0.2, c[1])
				Kit.glow(ctx, tgt, 2 * u, LIFE, { life = 0.3 })
				ctx.step(function(_, t)
					if orb.Parent == nil then return false end
					local k = math.min(t / 0.6, 1)
					orb.CFrame = CF(path(k) + V3(0, (1.3 + 0.9 * math.sin(k * math.pi)) * u, 0))
					orb.Color = LIFE:Lerp(c[1], k)
					if k >= 1 then
						orb.Transparency = 1
						Kit.glow(ctx, center(A), 2.6 * u, c[1], { life = 0.25 })
						return false
					end
					return true
				end)
			end)
		end
		-- Chronodon heilt sich: goldener Schein und aufsteigende Funken
		ctx.later(0.5, function()
			local body = Kit.anchor(ctx, CF(center(A)), HOLD)
			local _, sa = bbox(A)
			body.Size = V3(sa.X * 0.6, 1, sa.Z * 0.6)
			local e = emitter(body, { Texture = TEX.spark, Color = cs(c[1], rgb(140, 255, 120)), Rate = 45, Lifetime = NumberRange.new(0.7, 1.1),
				Speed = NumberRange.new(3 * u, 6 * u), Size = seq({ { 0, 0.6 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20), LightEmission = 1 })
			e.Shape = Enum.ParticleEmitterShape.Box
			Kit.glow(ctx, center(A), 9 * u, c[1], { life = HOLD - 0.4, hold = true, alpha = 0.6 })
			ctx.later(HOLD - 0.6, function() e.Enabled = false end)
		end)
		-- Loslassen: Stacheln ziehen sich zurück, Sand stiebt
		ctx.later(HOLD, function()
			Kit.star(ctx, tgt, 8 * u, c[1], { life = 0.5 })
			Kit.puff(ctx, tgt, 30, { Texture = TEX.smoke, Color = cs(c[1], rgb(200, 160, 80)), Lifetime = NumberRange.new(0.6, 1.1),
				Speed = NumberRange.new(4 * u, 10 * u), Size = seq({ { 0, 1 * u }, { 1, 2.5 * u } }), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), LightEmission = 0.4 })
			Kit.fade({ core }, 0.2)
			Kit.light(ctx, center(A), c[1], 30 * u, 0.6, 6)
		end)
	end)
end

-- 5 Polarlichtwelle: ein Vorhang aus Nordlicht rollt in Wellen zum Ziel, Eis-Kristalle brechen hervor
ATTACK.Aurorasaurus = function(Kit, ctx, A, T, u)
	local c = C.Aurorasaurus
	local a0 = ground(A)
	local g = ground(T)
	local dir = ((g - a0) * V3(1, 0, 1))
	local dist = dir.Magnitude
	dir = if dist > 0.01 then dir.Unit else V3(0, 0, 1)
	local side = dir:Cross(V3(0, 1, 0))
	for _, p in parts(A, "^aur") do Kit.tween(p, 0.3, { Color = WHITE }) end
	ctx.later(0.3, function()
		local strips = {}
		local N = 16
		for i = 1, N do
			local col = lerpList({ c[1], c[2], c[3] }, i / N)
			local s = neon(Kit, ctx, { Size = V3(1.4 * u, 0.1, 0.25 * u), Color = col, Transparency = 0.25, CFrame = CF(a0), Life = 2.2 })
			table.insert(strips, { p = s, x = (i / N - 0.5) * 12 * u, col = col })
			Kit.trail(s, col, 1.2 * u, 0.25, c[3])
		end
		ctx.step(function(_, t)
			local k = math.min(t / 1.1, 1)
			local center0 = a0:Lerp(g, k)
			for i, s in strips do
				if s.p.Parent == nil then return false end
				local h = (6 + 3 * math.sin(t * 6 + i * 0.7)) * u * (1 - math.max(0, k - 0.85) * 6)
				local wave = math.sin(t * 5 + i * 0.5) * 1.2 * u
				local pos = center0 + side * s.x + dir * wave + V3(0, h * 0.5, 0)
				s.p.Size = V3(1.4 * u, math.max(h, 0.1), 0.25 * u)
				s.p.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, 0, math.sin(t * 4 + i) * 0.12)
			end
			if k >= 1 then
				for _, s in strips do Kit.fade({ s.p }, 0.4) end
				return false
			end
			return true
		end)
	end)
	ctx.later(1.4, function()
		local tgt = center(T)
		Kit.flash(ctx, tgt, 10 * u, c[2])
		Kit.softRing(ctx, CF(g + V3(0, 0.2, 0)), 2 * u, 20 * u, c[1], 0.8, { color2 = c[3] })
		for i = 1, 8 do
			local a = i / 8 * TAU
			local base = g + V3(math.cos(a) * 3.5 * u, 0, math.sin(a) * 3.5 * u)
			local h = (3 + rand() * 3) * u
			local cr = neon(Kit, ctx, { Class = "WedgePart", Size = V3(1 * u, 0.1, 1 * u), Color = c[2], Transparency = 0.2,
				CFrame = CF(base) * CFrame.Angles(0, -a, 0), Life = 1.4 })
			Kit.tween(cr, 0.18, { Size = V3(1 * u, h, 1 * u), CFrame = CF(base + V3(0, h * 0.5, 0)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(math.rad(15), 0, 0) },
				Enum.EasingStyle.Back)
			ctx.later(0.8, function() Kit.fade({ cr }, 0.4) end)
		end
		Kit.puff(ctx, tgt, 30, { Texture = TEX.spark, Color = cs(WHITE, c[2]), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(6 * u, 14 * u),
			Size = ns(0.6 * u), Transparency = seq({ { 0, 0 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -6 * u, 0) })
		Kit.light(ctx, tgt, c[1], 30 * u, 0.8, 6)
	end)
	ctx.later(1.9, function()
		for _, p in parts(A, "^aur") do Kit.tween(p, 0.5, { Color = c[1] }) end
	end)
end

-- 6 Tiefseeflut: Perle lädt, dicker Wasserstrahl, unter dem Ziel schiesst eine Säule aus echtem Wasser hoch (Terrain-Wasser,
-- wird danach exakt zurückgesetzt) und hebt das Ziel im Strudel an, Korallen-Speere, dann bricht die Säule als Flutwelle zusammen
ATTACK.Korallviathan = function(Kit, ctx, A, T, u)
	local c = C.Korallviathan
	local I = SpecialFx.IMPACT.Korallviathan
	local pearl = posOf(A, "^pearl")
	local tgt = center(T)
	local g = ground(T)
	local _, ts = bbox(T)
	local R = math.max(ts.X, ts.Z) * 0.6 + 2 * u
	local H = ts.Y * 1.5 + 4 * u
	local DEEP = rgb(20, 90, 170)
	local FOAM = rgb(225, 250, 255)
	local function glass(props)
		props.Material = Enum.Material.Glass
		props.Transparency = props.Transparency or 0.35
		return Kit.part(ctx, props)
	end
	Kit.glow(ctx, pearl, 4 * u, c[1], { life = I, from = 0.1, peak = 0.9 })
	Kit.inward(ctx, pearl, 5 * u, c[1], 50, I)
	-- Wasser sammelt sich um den Angreifer
	Kit.puff(ctx, ground(A), 24, { Texture = TEX.glow, Color = cs(FOAM, c[1]), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3 * u, 7 * u),
		Size = seq({ { 0, 0.5 * u }, { 1, 0.1 } }), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }), SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Top, Acceleration = V3(0, -15 * u, 0) })
	-- Wasserstrahl
	ctx.later(I - 0.15, function()
		local a, b = posOf(A, "^pearl"), tgt
		local len = (b - a).Magnitude
		local jet = glass({ Shape = Enum.PartType.Cylinder, Size = V3(0.1, 2.6 * u, 2.6 * u), Color = c[2], CFrame = CFrame.lookAt(a, b) * CFrame.Angles(0, math.pi / 2, 0), Life = 0.9, Transparency = 0.5 })
		local core = neon(Kit, ctx, { Shape = Enum.PartType.Cylinder, Size = V3(0.1, 0.9 * u, 0.9 * u), Color = FOAM, CFrame = jet.CFrame, Life = 0.9 })
		ctx.step(function(_, t)
			if jet.Parent == nil then return false end
			local k = math.min(t / 0.15, 1)
			local thin = (if t > 0.45 then math.max(1 - (t - 0.45) / 0.2, 0.05) else 1) * (1 + 0.18 * math.sin(t * 40))
			local l = len * k
			local cf = CFrame.lookAt(a, b) * CF(0, 0, -l * 0.5) * CFrame.Angles(0, math.pi / 2, 0)
			jet.Size = V3(l, 2.6 * u * thin, 2.6 * u * thin)
			core.Size = V3(l, 0.9 * u * thin, 0.9 * u * thin)
			jet.CFrame, core.CFrame = cf, cf
			if t > 0.65 then
				Kit.fade({ jet, core }, 0.1)
				return false
			end
			return true
		end)
		-- Gischt-Spirale um den Strahl
		local foamBits = {}
		for i = 1, 14 do
			table.insert(foamBits, neon(Kit, ctx, { Size = V3(0.5, 0.5, 1.4) * u, Color = if i % 2 == 0 then FOAM else c[1], CFrame = CF(a), Life = 0.75 }))
		end
		local basis = CFrame.lookAt(a, b)
		ctx.step(function(_, t)
			if t > 0.65 then
				Kit.fade(foamBits, 0.1)
				return false
			end
			for i, f in foamBits do
				local s = ((i / 14) + t * 2.2) % 1
				if s * len > len * math.min(t / 0.15, 1) then
					f.Transparency = 1
				else
					f.Transparency = 0
					local ang = s * 30 + i * 0.9
					local p = (basis * CF(math.cos(ang) * 1.5 * u, math.sin(ang) * 1.5 * u, -s * len)).Position
					f.CFrame = CFrame.lookAt(p, p + basis.LookVector)
				end
			end
			return true
		end)
		local src = Kit.anchor(ctx, CFrame.lookAt(a, b), 0.7)
		local spray = emitter(src, { Texture = TEX.glow, Color = cs(FOAM, c[1]), Rate = 140, Lifetime = NumberRange.new(0.2, 0.35),
			Speed = NumberRange.new(len * 2.4), Size = seq({ { 0, 0.6 * u }, { 1, 1.4 * u } }), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(5, 5) })
		ctx.later(0.5, function() spray.Enabled = false end)
		Kit.flash(ctx, a, 4 * u, c[1])
	end)
	-- Wassersäule mit Strudel
	ctx.later(I, function()
		Kit.puff(ctx, tgt, 26, { Texture = TEX.glow, Color = cs(FOAM, c[1]), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(8 * u, 14 * u),
			Size = seq({ { 0, 0.7 * u }, { 1, 0.1 } }), Transparency = seq({ { 0, 0.1 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180), Acceleration = V3(0, -20 * u, 0) })
		local water = waterTerrain(ctx, g, R * 1.2, H)
		-- Ersatz ohne Terrain: Glas-Säule
		local col = if water then nil else glass({ Shape = Enum.PartType.Cylinder, Size = V3(0.1, 0.1, 0.1), Color = c[2], CFrame = CF(g), Life = 2.2 })
		local rings = {}
		for i = 1, 6 do
			local hoop = Kit.hoop(ctx, CF(g), R * (0.9 + i * 0.22) * 2, c[1]:Lerp(FOAM, i / 6), 0.06, 0.15, 2.0)
			table.insert(rings, { p = hoop, h = i })
		end
		local top = Kit.anchor(ctx, CF(g), 2)
		top.Size = V3(R * 1.8, 0.5, R * 1.8)
		local foam = emitter(top, { Texture = TEX.glow, Color = cs(FOAM, c[1]), Rate = 90, Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(5 * u, 11 * u), Size = seq({ { 0, 0.9 * u }, { 1, 0.2 } }), Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), Acceleration = V3(0, -26 * u, 0) })
		foam.Shape = Enum.ParticleEmitterShape.Box
		local bub = emitter(top, { Texture = TEX.glow, Color = cs(WHITE), Rate = 40, Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(2 * u, 5 * u), Size = seq({ { 0, 0.35 * u }, { 1, 0.15 * u } }), Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(30, 30), Acceleration = V3(0, 12 * u, 0) })
		bub.Shape = Enum.ParticleEmitterShape.Box
		local pv = T:GetPivot()
		local last = -1
		local RISE, HOLD, FALL = 0.3, 1.2, 0.3
		ctx.step(function(_, t)
			if top.Parent == nil then
				if water then water.restore() end
				T:PivotTo(pv)
				return false
			end
			local h, r
			if t < RISE then
				local k = backOut(t / RISE)
				h, r = H * k, R * math.min(t / RISE * 1.4, 1)
			elseif t < RISE + HOLD then
				h, r = H * (1 + 0.04 * math.sin(t * 9)), R
			else
				local k = math.min((t - RISE - HOLD) / FALL, 1)
				h, r = H * (1 - k), R * (1 + k * 0.8)
			end
			-- Terrain nur alle 0.05 s neu schreiben
			if water and t - last >= 0.05 then
				last = t
				water.set(h, r)
			elseif col then
				col.Size = V3(math.max(h, 0.1), r * 2, r * 2)
				col.CFrame = CF(g + V3(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			end
			top.CFrame = CF(g + V3(0, h, 0))
			for _, ring in rings do
				if ring.p.Parent then
					ring.p.CFrame = CF(g + V3(0, h * (ring.h / 7), 0)) * CFrame.Angles(0, t * (4 + ring.h), 0)
				end
			end
			-- Ziel treibt in der Säule nach oben und dreht sich
			local lift = math.clamp(h * 0.45 - ts.Y * 0.2, 0, H)
			T:PivotTo(pv * CF(0, lift, 0) * CFrame.Angles(0, math.min(t, RISE + HOLD) * 2.2, 0))
			if t >= RISE + HOLD + FALL then
				if water then water.set(0, 0) water.restore() end
				foam.Enabled, bub.Enabled = false, false
				for _, ring in rings do Kit.fade({ ring.p }, 0.2) end
				T:PivotTo(pv)
				return false
			end
			return true
		end)
		Kit.light(ctx, tgt, c[1], 40 * u, 1.8, 5)
	end)
	-- Korallen-Speere
	ctx.later(I + 0.7, function()
		for i = 1, 10 do
			local a = i / 10 * TAU + rand() * 0.3
			local base = g + V3(math.cos(a) * R * 1.45, 0, math.sin(a) * R * 1.45)
			local h = (4 + rand() * 3) * u
			local sp = Kit.part(ctx, { Class = "WedgePart", Size = V3(0.9 * u, 0.1, 0.9 * u), Color = if i % 2 == 0 then c[3] else rgb(255, 170, 150),
				CFrame = CF(base) * CFrame.Angles(0, -a, 0), Life = 1.2 })
			local tipCF = CFrame.lookAt(base, g + V3(0, h, 0)) * CFrame.Angles(-math.pi / 2, 0, 0)
			Kit.tween(sp, 0.15, { Size = V3(0.9 * u, h, 0.9 * u), CFrame = tipCF * CF(0, h * 0.5, 0) }, Enum.EasingStyle.Back)
			ctx.later(0.8, function() Kit.fade({ sp }, 0.3) end)
		end
		Kit.sparks(ctx, g, 20, c[3], { speed = 20 * u })
	end)
	-- Säule bricht zusammen: Flutwelle aus Wasser-Blöcken
	ctx.later(I + 1.5, function()
		Kit.flash(ctx, tgt, 12 * u, c[1], 0.25)
		Kit.softRing(ctx, CF(g + V3(0, 0.3, 0)), R, R * 5, c[1], 0.9, { color2 = c[2] })
		for i = 1, 22 do
			local a = i / 22 * TAU
			local d = V3(math.cos(a), 0, math.sin(a))
			local w = glass({ Size = V3(2.4 * u, 2.2 * u, 1.2 * u), Color = if i % 2 == 0 then c[2] else DEEP, CFrame = CFrame.lookAt(g + d * R, g + d * (R + 1)), Life = 0.9, Transparency = 0.3 })
			local crest = neon(Kit, ctx, { Size = V3(2.4 * u, 0.35 * u, 1.2 * u), Color = FOAM, CFrame = w.CFrame * CF(0, 1.2 * u, 0), Life = 0.9 })
			ctx.step(function(_, t)
				if w.Parent == nil then return false end
				local k = math.min(t / 0.75, 1)
				local p = g + d * (R + k * R * 3.2) + V3(0, math.sin(k * math.pi) * 1.6 * u + 0.6 * u, 0)
				local cf = CFrame.lookAt(p, p + d) * CFrame.Angles(-k * 0.6, 0, 0)
				w.CFrame = cf
				crest.CFrame = cf * CF(0, 1.15 * u, 0)
				w.Size = V3(2.4 * u * (1 + k), 2.2 * u * (1 - k * 0.6), 1.2 * u)
				crest.Size = V3(2.4 * u * (1 + k), 0.35 * u, 1.2 * u)
				if k >= 1 then
					Kit.fade({ w, crest }, 0.15)
					return false
				end
				return true
			end)
		end
		Kit.puff(ctx, g, 40, { Texture = TEX.smoke, Color = cs(WHITE, c[1]), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(10 * u, 22 * u),
			Size = seq({ { 0, 1.5 * u }, { 1, 4 * u } }), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }), SpreadAngle = Vector2.new(70, 70),
			EmissionDirection = Enum.NormalId.Top, Acceleration = V3(0, -20 * u, 0), LightEmission = 0.4 })
		Kit.light(ctx, tgt, c[1], 40 * u, 0.8, 8)
	end)
end

-- 7 Riesenpilz: Myzelosaurus bäumt sich auf und stampft, leuchtende Myzel-Fäden rasen zum Ziel, ein riesiger Fliegenpilz
-- bricht unter dem Ziel hervor und hebt es hoch, ein Pilzring wächst drumherum, der Riesenpilz explodiert in einer Sporenwolke
ATTACK.Myzelosaurus = function(Kit, ctx, A, T, u)
	local c = C.Myzelosaurus
	local I = SpecialFx.IMPACT.Myzelosaurus
	local a0 = ground(A)
	local g = ground(T)
	local tgt = center(T)
	local _, ts = bbox(T)
	-- Pilze auf dem Rücken pumpen Sporen
	for _, cp in parts(A, "^m%dc$") do
		Kit.puff(ctx, cp.Position, 14, { Texture = TEX.smoke, Color = cs(c[1], rgb(120, 160, 60)), Lifetime = NumberRange.new(0.8, 1.2),
			Speed = NumberRange.new(5 * u, 9 * u), Size = seq({ { 0, 0.8 * u }, { 1, 2.5 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25), LightEmission = 0.5 })
		Kit.glow(ctx, cp.Position, 3 * u, c[1], { life = I })
	end
	-- Stampfer: Myzel-Fäden zum Ziel
	ctx.later(I, function()
		Kit.softRing(ctx, CF(a0 + V3(0, 0.2, 0)), 2 * u, 14 * u, rgb(150, 130, 100), 0.6, { tex = TEX.smoke })
		Kit.puff(ctx, a0, 16, { Texture = TEX.smoke, Color = cs(rgb(150, 135, 110)), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(4 * u, 8 * u),
			Size = seq({ { 0, 1.5 * u }, { 1, 3 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), SpreadAngle = Vector2.new(80, 10), LightEmission = 0 })
		local dir = (g - a0) * V3(1, 0, 1)
		local side = if dir.Magnitude > 0.01 then dir.Unit:Cross(V3(0, 1, 0)) else V3(1, 0, 0)
		for r = -2, 2 do
			local prev = a0 + V3(0, 0.12, 0)
			for i = 1, 12 do
				ctx.later(i * 0.025, function()
					local k = i / 12
					local p = a0:Lerp(g, k) + side * (r * 1.2 * u * math.sin(k * math.pi) + (rand() - 0.5) * 0.9 * u) + V3(0, 0.12, 0)
					local seg = neon(Kit, ctx, { Size = V3(0.22 * u, 0.12, (p - prev).Magnitude + 0.1), Color = if r % 2 == 0 then c[3] else c[1],
						CFrame = CFrame.lookAt((p + prev) / 2, p), Life = 1.6 })
					prev = p
					ctx.later(1.1, function() Kit.fade({ seg }, 0.4) end)
				end)
			end
		end
	end)
	-- Riesenpilz unter dem Ziel
	local GH = ts.Y * 0.8 + 5 * u
	local GR = math.max(ts.X, ts.Z) * 0.6 + 2.5 * u
	local GROW, POP, SINK = I + 0.3, I + 1.15, I + 1.55
	ctx.later(GROW, function()
		local big = mushroom(Kit, ctx, g, GH, GR, c[2], c[3], 2.0)
		local ringM = {}
		for i = 1, 8 do
			local a = i / 8 * TAU + 0.2
			local rr = GR * (1.9 + (i % 2) * 0.5)
			local m = mushroom(Kit, ctx, g + V3(math.cos(a) * rr, 0, math.sin(a) * rr), (2.2 + rand() * 2.2) * u, (0.9 + rand() * 0.7) * u,
				if i % 3 == 0 then rgb(255, 120, 40) else c[2], c[3], 1.8)
			table.insert(ringM, { m = m, d = 0.08 + (i % 4) * 0.05 })
		end
		for _, it in big.items do
			if table.find(big.spots, it.p) then it.loose = false end
		end
		Kit.flash(ctx, g + V3(0, 2 * u, 0), 8 * u, c[1])
		Kit.sparks(ctx, g, 30, c[1], { speed = 25 * u })
		Kit.puff(ctx, g, 24, { Texture = TEX.smoke, Color = cs(rgb(140, 120, 95)), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(6 * u, 12 * u),
			Size = seq({ { 0, 2 * u }, { 1, 4 * u } }), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }), SpreadAngle = Vector2.new(80, 20), LightEmission = 0 })
		local pv = T:GetPivot()
		local tGrow = 0.4
		ctx.step(function(_, t)
			if ctx.alive and not ctx.alive() then
				T:PivotTo(pv)
				return false
			end
			local k
			local age = t + GROW
			if age < POP then
				k = backOut(t / tGrow)
			elseif age < POP + 0.22 then
				k = 1 + 0.14 * math.sin((age - POP) / 0.22 * math.pi)
			elseif age < SINK then
				k = 1
			else
				k = math.max(1 - (age - SINK) / 0.35, 0)
			end
			big.set(k)
			for _, r in ringM do
				local kk = if age < SINK then backOut((t - r.d) / 0.3) else math.max(1 - (age - SINK) / 0.3, 0)
				r.m.set(if t < r.d then 0 else kk)
			end
			-- Ziel steht oben auf dem Hut
			local lift = (big.top(math.min(k, 1)) - g).Y
			T:PivotTo(pv * CF(0, lift, 0))
			if age >= SINK + 0.36 then
				T:PivotTo(pv)
				return false
			end
			return true
		end)
		-- Lamellen pulsieren, dann Sporen-Explosion aus dem Riesenpilz
		ctx.later(POP - GROW + 0.2, function()
			local top = big.top(1)
			Kit.flash(ctx, top, 14 * u, c[1], 0.3)
			Kit.star(ctx, top, 14 * u, c[1], { life = 0.6 })
			Kit.softRing(ctx, CF(top - V3(0, GR * 0.3, 0)), GR, GR * 5, c[1], 0.8, { color2 = c[3] })
			Kit.softRing(ctx, CF(g + V3(0, 0.3, 0)), GR, GR * 6, rgb(150, 190, 80), 1.0, { tex = TEX.smoke })
			Kit.puff(ctx, top, 70, { Texture = TEX.smoke, Color = cs(c[1], rgb(120, 170, 50)), Lifetime = NumberRange.new(1, 1.7),
				Speed = NumberRange.new(10 * u, 24 * u), Size = seq({ { 0, 2.5 * u }, { 1, 7 * u } }), Transparency = seq({ { 0, 0.25 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), Drag = 3, LightEmission = 0.5 })
			Kit.puff(ctx, top, 60, { Texture = TEX.glow, Color = cs(c[1], WHITE), Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(14 * u, 30 * u), Size = seq({ { 0, 0.8 * u }, { 1, 0 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				SpreadAngle = Vector2.new(180, 180), Drag = 2, LightEmission = 1 })
			Kit.sparks(ctx, top, 40, c[1], { speed = 40 * u })
			for _, it in big.items do
				if table.find(big.spots, it.p) and it.p.Parent then
					it.loose = true
					Kit.toss(it.p, (it.p.Position - g) * V3(1, 0, 1) * 2 + V3(0, 14 * u, 0), 0.8, 50 * u)
					Kit.fade({ it.p }, 0.8)
				end
			end
			local hl = Instance.new("Highlight")
			hl.FillColor, hl.OutlineColor, hl.FillTransparency, hl.OutlineTransparency = c[1], c[3], 0.5, 0
			hl.Adornee = T
			hl.Parent = ctx.folder
			Kit.life(hl, 0.9)
			Kit.light(ctx, top, c[1], 50 * u, 1, 9)
		end)
	end)
end

-- 8 Sonnenfackel: Phönix holt Glut in die Brust, speit einen Flammenstrahl, Feuersäule am Ziel
ATTACK.Solarphoenix = function(Kit, ctx, A, T, u)
	local c = C.Solarphoenix
	local mouth = posOf(A, "^beakH")
	local chest = posOf(A, "^ember")
	local tgt = center(T)
	local g = ground(T)
	Kit.glow(ctx, chest, 4 * u, c[1], { life = 0.5, from = 0.1, peak = 0.9 })
	Kit.inward(ctx, chest, 6 * u, c[1], 60, 0.5)
	for _, p in parts(A, "^wf[LR]%d$") do Kit.tween(p, 0.3, { Color = c[2] }) end
	ctx.later(0.5, function()
		local src = Kit.anchor(ctx, CFrame.lookAt(mouth, tgt), 1.4)
		local fire = emitter(src, { Texture = TEX.fire, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.2, c[2]),
			ColorSequenceKeypoint.new(0.6, c[1]), ColorSequenceKeypoint.new(1, c[3]) }), Rate = 160,
			Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new((tgt - mouth).Magnitude * 2.6),
			Size = seq({ { 0, 0.6 * u }, { 0.5, 2.2 * u }, { 1, 3 * u } }), Transparency = seq({ { 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(6, 6), RotSpeed = NumberRange.new(-200, 200),
			Rotation = NumberRange.new(0, 360), LightEmission = 1 })
		local sh = Kit.streak(ctx, mouth, tgt, 2.2 * u, c[1], { life = 1.2, tail = 0.4 })
		Kit.light(ctx, mouth, c[1], 25 * u, 0.9, 6)
		ctx.later(0.6, function()
			fire.Enabled = false
			Kit.streakOut(sh, 0.2)
		end)
	end)
	ctx.later(0.8, function()
		local col = Kit.anchor(ctx, CF(g), 2)
		col.Size = V3(4 * u, 0.5, 4 * u)
		local f = emitter(col, { Texture = TEX.fire, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c[2]), ColorSequenceKeypoint.new(0.5, c[1]),
			ColorSequenceKeypoint.new(1, c[3]) }), Rate = 220, Lifetime = NumberRange.new(0.7, 1), Speed = NumberRange.new(16 * u, 24 * u),
			Size = seq({ { 0, 5 * u }, { 0.6, 4 * u }, { 1, 1 * u } }), Transparency = seq({ { 0, 0 }, { 0.7, 0.3 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(10, 10), RotSpeed = NumberRange.new(-150, 150),
			Rotation = NumberRange.new(0, 360), LightEmission = 1 })
		f.Shape = Enum.ParticleEmitterShape.Box
		Kit.softRing(ctx, CF(g + V3(0, 0.2, 0)), 2 * u, 16 * u, c[1], 0.7, { color2 = c[3] })
		Kit.light(ctx, tgt, c[1], 40 * u, 1.2, 8)
		ctx.later(0.9, function() f.Enabled = false end)
	end)
	ctx.later(1.6, function()
		Kit.flash(ctx, tgt, 12 * u, c[2], 0.25)
		Kit.star(ctx, tgt + V3(0, 2 * u, 0), 10 * u, c[2], { life = 0.5 })
		Kit.sparks(ctx, tgt, 50, c[1], { speed = 35 * u })
		for _, p in parts(A, "^wf[LR]%d$") do Kit.tween(p, 0.5, { Color = c[1] }) end
	end)
end

-- 9 Blütensturm: Ranken wachsen über den Boden zum Ziel, schlingen sich hoch, Blüten gehen auf, Blütenblatt-Sturm
ATTACK.Bluetenhorn = function(Kit, ctx, A, T, u)
	local c = C.Bluetenhorn
	local a0 = ground(A)
	local g = ground(T)
	local _, ts = bbox(T)
	local R = math.max(ts.X, ts.Z) * 0.45 + 1 * u
	local fr = posOf(A, "^frillc$")
	Kit.glow(ctx, fr, 4 * u, c[1], { life = 0.5 })
	local vineCol, leafCol = rgb(60, 140, 50), c[2]
	-- drei Ranken mit Blättern
	local function vine(off, delay)
		ctx.later(delay, function()
			local pts = {}
			local N = 22
			local dir = (g - a0) * V3(1, 0, 1)
			local side = dir.Unit:Cross(V3(0, 1, 0))
			for i = 0, N do
				local k = i / N
				local p
				if k < 0.55 then
					local kk = k / 0.55
					p = a0:Lerp(g, kk) + side * (off + math.sin(kk * 8 + off) * 1.2 * u) + V3(0, 0.3 * u, 0)
				else
					local kk = (k - 0.55) / 0.45
					local a = kk * TAU * 1.6 + off
					p = g + V3(math.cos(a) * R, kk * ts.Y * 0.95 + 0.3 * u, math.sin(a) * R)
				end
				pts[i + 1] = p
			end
			for i = 1, N do
				ctx.later(i * 0.035, function()
					local a, b = pts[i], pts[i + 1]
					local seg = Kit.part(ctx, { Size = V3(0.45 * u, 0.45 * u, (b - a).Magnitude + 0.2 * u), Color = vineCol,
						CFrame = CFrame.lookAt((a + b) / 2, b), Life = 2.6 - i * 0.035 })
					if i % 3 == 0 then
						local lf = Kit.part(ctx, { Class = "WedgePart", Size = V3(0.1, 0.1, 0.1), Color = leafCol,
							CFrame = CFrame.lookAt(a, b) * CF(0.4 * u, 0.2 * u, 0) * CFrame.Angles(0, 0, -0.6), Life = 2.6 - i * 0.035 })
						Kit.tween(lf, 0.15, { Size = V3(0.1 * u, 0.7 * u, 0.9 * u) })
					end
					if i % 5 == 0 or i == N then
						local big = i == N
						local fc = Kit.part(ctx, { Shape = Enum.PartType.Ball, Size = V3(0.1, 0.1, 0.1), Color = c[3], Material = Enum.Material.Neon,
							CFrame = CF(b), Life = 2.6 - i * 0.035 })
						Kit.tween(fc, 0.2, { Size = V3(0.6, 0.6, 0.6) * u * (if big then 1.6 else 1) }, Enum.EasingStyle.Back)
						for pi = 1, 5 do
							local pa = pi / 5 * TAU
							local pet = Kit.part(ctx, { Size = V3(0.1, 0.1, 0.1), Color = if pi % 2 == 0 then c[1] else rgb(255, 180, 215),
								CFrame = CF(b) * CFrame.Angles(0, pa, 0) * CF(0, 0, -0.4 * u), Life = 2.6 - i * 0.035 })
							local sz = (if big then 1.8 else 1.1) * u
							Kit.tween(pet, 0.25, { Size = V3(sz * 0.6, 0.12 * u, sz), CFrame = CF(b) * CFrame.Angles(0, pa, 0) * CF(0, 0, -sz * 0.55) * CFrame.Angles(0.35, 0, 0) },
								Enum.EasingStyle.Back)
						end
					end
				end)
			end
		end)
	end
	vine(-2 * u, 0.3)
	vine(0, 0.4)
	vine(2 * u, 0.5)
	-- Blütenblatt-Sturm
	ctx.later(1.75, function()
		local tgt = center(T)
		local hub = Kit.anchor(ctx, CF(g), 1.4)
		hub.Size = V3(R * 2.5, 0.5, R * 2.5)
		local storm = emitter(hub, { Texture = TEX.glow, Color = cs(c[1], rgb(255, 210, 230)), Rate = 200, Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(6 * u, 12 * u), Size = ns(0.6 * u), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), RotSpeed = NumberRange.new(-300, 300),
			Rotation = NumberRange.new(0, 360), Squash = NumberSequence.new(0.6), LightEmission = 0.3, Drag = 1 })
		storm.Shape = Enum.ParticleEmitterShape.Box
		ctx.later(0.6, function() storm.Enabled = false end)
		Kit.flash(ctx, tgt, 8 * u, c[1])
		Kit.softRing(ctx, CF(g + V3(0, 0.2, 0)), R, R * 4, c[1], 0.7, { color2 = c[3] })
		Kit.star(ctx, tgt, 8 * u, c[3], { life = 0.5 })
	end)
end

-- 10 Runenschwanz: Runenpanzer dreht sich, die Schwanzspitze zieht eine Spur aus Runen, Schwanzschlag auf den Boden,
-- eine Welle aus Runensteinen bricht zum Ziel, Runenkreis, Steinsäulen sperren das Ziel ein, Runen-Explosion
ATTACK.Runenpanzer = function(Kit, ctx, A, T, u)
	local c = C.Runenpanzer
	local I = SpecialFx.IMPACT.Runenpanzer
	local a0 = ground(A)
	local g = ground(T)
	local tipP = tailTipPart(A)
	local function tip(): Vector3
		return if tipP and tipP.Parent then tipP.Position else center(A)
	end
	for _, p in parts(A, "^mr") do Kit.tween(p, 0.3, { Color = WHITE }) end
	for _, p in parts(A, "^menT") do Kit.glow(ctx, p.Position, 3 * u, c[1], { life = 0.5 }) end
	for _, p in parts(A, "^rc") do Kit.glow(ctx, p.Position, 3 * u, c[1], { life = I + 0.2, from = 0.2, peak = 0.9 }) end
	-- Runenspur der Schwanzspitze während der Drehung
	local nextDrop = I - 0.5
	ctx.step(function(_, t)
		if t > I + 0.05 then return false end
		if t >= nextDrop then
			nextDrop = t + 0.035
			local p = tip()
			local f = CF(p) * CFrame.Angles(rand() * TAU, rand() * TAU, 0)
			local r = rune(Kit, ctx, f, 1.1 * u, if rand() < 0.5 then c[1] else WHITE, 0.7)
			ctx.later(0.3, function() Kit.fade(r, 0.35) end)
			local spark = neon(Kit, ctx, { Shape = Enum.PartType.Ball, Size = V3(0.5, 0.5, 0.5) * u, Color = c[1], CFrame = CF(p), Life = 0.5 })
			Kit.fade({ spark }, 0.45)
		end
		return true
	end)
	ctx.later(I - 0.4, function()
		local _, sa = bbox(A)
		Kit.hoop(ctx, CF(a0 + V3(0, 0.2, 0)), math.max(sa.X, sa.Z) * 1.25, c[1], 0.05, 0, 0.9)
		Kit.light(ctx, center(A), c[1], 30 * u, 0.9, 5)
	end)
	-- Schwanzschlag
	ctx.later(I, function()
		local hit = tip()
		local base = V3(hit.X, a0.Y, hit.Z)
		Kit.flash(ctx, hit, 7 * u, c[1])
		Kit.softRing(ctx, CF(base + V3(0, 0.2, 0)), 2 * u, 14 * u, c[3], 0.5, { tex = TEX.smoke })
		Kit.softRing(ctx, CF(base + V3(0, 0.3, 0)), u, 10 * u, c[1], 0.4)
		Kit.sparks(ctx, hit, 24, c[1], { speed = 26 * u })
		Kit.puff(ctx, base, 16, { Texture = TEX.smoke, Color = cs(rgb(160, 150, 140)), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(4 * u, 8 * u),
			Size = seq({ { 0, 1.5 * u }, { 1, 3 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), SpreadAngle = Vector2.new(80, 10), LightEmission = 0 })
		-- Welle aus Runensteinen zum Ziel
		local dir = (g - base) * V3(1, 0, 1)
		local flat = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 0, -1)
		local side = flat:Cross(V3(0, 1, 0))
		local n = 9
		for i = 1, n do
			ctx.later(i * 0.04, function()
				local k = i / (n + 1)
				local p = base:Lerp(g, k) + side * (if i % 2 == 0 then 1 else -1) * 0.8 * u
				local h = (1.2 + k * 2.6) * u
				local face = CFrame.lookAt(p, p - flat)
				local st = Kit.part(ctx, { Size = V3(1.3 * u, 0.1, 0.9 * u), Color = rgb(150, 152, 165), CFrame = face, Life = 1.1 })
				local gl = rune(Kit, ctx, face * CF(0, 0.1, -0.46 * u) * CFrame.Angles(math.pi / 2, 0, 0), 0.9 * u, c[1], 1.1)
				local up = face * CF(0, h * 0.5, 0)
				Kit.tween(st, 0.12, { Size = V3(1.3 * u, h, 0.9 * u), CFrame = up }, Enum.EasingStyle.Back)
				for j, r in gl do
					local rel = (face * CF(0, 0.1, -0.46 * u)):ToObjectSpace(r.CFrame)
					Kit.tween(r, 0.12, { CFrame = face * CF(0, h * 0.62, -0.46 * u) * rel }, Enum.EasingStyle.Back)
				end
				Kit.puff(ctx, p, 5, { Texture = TEX.smoke, Color = cs(rgb(150, 145, 140)), Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(2 * u, 5 * u),
					Size = seq({ { 0, 1 * u }, { 1, 2 * u } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), SpreadAngle = Vector2.new(60, 60),
					EmissionDirection = Enum.NormalId.Top, LightEmission = 0 })
				ctx.later(0.55, function()
					Kit.fade({ st }, 0.35)
					Kit.fade(gl, 0.35)
				end)
			end)
		end
	end)
	-- Runenkreis am Ziel
	ctx.later(I + 0.4, function()
		local _, ts = bbox(T)
		local R = math.max(ts.X, ts.Z) * 0.6 + 2 * u
		Kit.hoop(ctx, CF(g + V3(0, 0.15, 0)), R * 2, c[1], 0.06, 0, 1.4)
		Kit.hoop(ctx, CF(g + V3(0, 0.16, 0)), R * 1.55, c[1], 0.04, 0, 1.4)
		for i = 1, 8 do
			local a = i / 8 * TAU
			local f = CF(g + V3(math.cos(a) * R * 0.88, 0.2, math.sin(a) * R * 0.88)) * CFrame.Angles(0, -a, 0)
			local r = rune(Kit, ctx, f, 1.1 * u, c[1], 1.4)
			ctx.later(0.95, function() Kit.fade(r, 0.4) end)
		end
		Kit.glow(ctx, g + V3(0, 0.5, 0), R * 2, c[1], { life = 0.8, hold = true, alpha = 0.5 })
		-- Steinsäulen
		ctx.later(0.35, function()
			local tgt = center(T)
			for i = 1, 6 do
				local a = i / 6 * TAU + 0.3
				local base = g + V3(math.cos(a) * R * 0.55, 0, math.sin(a) * R * 0.55)
				local h = (3 + rand() * 2.5) * u
				local st = Kit.part(ctx, { Size = V3(1.2 * u, 0.1, 1.2 * u), Color = rgb(120, 122, 132), CFrame = CF(base) * CFrame.Angles(0, a, 0), Life = 1.2 })
				local run = neon(Kit, ctx, { Size = V3(1.25 * u, 0.1, 0.2 * u), Color = c[1], CFrame = CF(base) * CFrame.Angles(0, a, 0), Life = 1.2 })
				local lean = CFrame.Angles((rand() - 0.5) * 0.4, 0, (rand() - 0.5) * 0.4)
				Kit.tween(st, 0.15, { Size = V3(1.2 * u, h, 1.2 * u), CFrame = CF(base + V3(0, h * 0.5, 0)) * CFrame.Angles(0, a, 0) * lean }, Enum.EasingStyle.Back)
				Kit.tween(run, 0.15, { Size = V3(1.25 * u, h * 0.5, 0.2 * u), CFrame = CF(base + V3(0, h * 0.5, 0)) * CFrame.Angles(0, a, 0) * lean * CF(0, 0, -0.55 * u) }, Enum.EasingStyle.Back)
				ctx.later(0.7, function() Kit.fade({ st, run }, 0.35) end)
			end
			Kit.flash(ctx, tgt, 10 * u, c[1])
			Kit.star(ctx, tgt, 9 * u, c[1], { life = 0.5 })
			Kit.sparks(ctx, g, 30, c[2], { speed = 30 * u })
			Kit.light(ctx, tgt, c[1], 30 * u, 0.7, 6)
		end)
		-- Runen-Explosion
		ctx.later(0.85, function()
			local tgt = center(T)
			Kit.outward(ctx, tgt, 4 * u, c[1], 40, 0.5)
			for i = 1, 10 do
				local a = i / 10 * TAU
				local r = rune(Kit, ctx, CF(tgt) * CFrame.Angles(math.pi / 2, a, 0), 1.3 * u, if i % 2 == 0 then c[1] else WHITE, 0.9)
				for _, s in r do
					Kit.toss(s, V3(math.cos(a) * 16 * u, 10 * u, math.sin(a) * 16 * u), 0.7, 30 * u)
				end
				Kit.fade(r, 0.7)
			end
			for _, p in parts(A, "^mr") do Kit.tween(p, 0.5, { Color = c[1] }) end
		end)
	end)
end

-------------------------------------------------------------------------------- Normalangriffe (nur wo nötig)
--[[
	SpecialFx.normal(Kit, ctx, id, actor, target, impact) – Zusatz zum Normalangriff (impact = Sekunden bis Treffer,
	aus der Animations-Spur). Andere Dinos: nil, dann reicht der normale Treffer-Effekt.
]]
local NORMAL = {}

-- Phantomraptor springt beim Normalangriff nach vorn, drei Krallen-Schnitte am Ziel
NORMAL.Phantomraptor = function(Kit, ctx, A, T, u, I)
	local c = C.Phantomraptor
	leap(ctx, A, T, math.max(I - 0.25, 0), I, I + 0.55, I + 0.85, 4 * u)
	ctx.later(I, function()
		local tgt = center(T)
		local dir = ((tgt - center(A)) * V3(1, 0, 1))
		dir = if dir.Magnitude > 0.01 then dir.Unit else V3(0, 0, -1)
		local look = CFrame.lookAt(tgt, tgt + dir)
		for k = -1, 1 do
			local s = Kit.arc(ctx, look * CF(k * 0.7 * u, 0, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.rad(60)), 3.5 * u,
				-math.pi * 0.35, math.pi * 0.35, 0.35 * u, c[1], { mode = "blade", life = 0.35 })
			Kit.wipe(s, 0.25)
		end
		Kit.sparks(ctx, tgt, 12, c[1])
	end)
end

-- Schwanzschwung mit Bogen-Spur an der Schwanzspitze; Treffer-Funken am Ziel
local function tailSwipe(Kit, ctx, A, T, u, I, color: Color3, color2: Color3, runes: boolean)
	local tipP = tailTipPart(A)
	if not tipP then return end
	local prev = tipP.Position
	ctx.step(function(_, t)
		if tipP.Parent == nil or t > I + 0.15 then return false end
		local p = tipP.Position
		if t > I - 0.3 and (p - prev).Magnitude > 0.05 then
			local seg = neon(Kit, ctx, { Size = V3(0.5 * u, 0.15 * u, (p - prev).Magnitude + 0.1), Color = color, CFrame = CFrame.lookAt((p + prev) / 2, p), Life = 0.4 })
			Kit.fade({ seg }, 0.35)
		end
		prev = p
		return true
	end)
	ctx.later(I, function()
		local tgt = center(T)
		Kit.flash(ctx, tgt, 5 * u, color)
		Kit.sparks(ctx, tgt, 14, color2, { speed = 20 * u })
		Kit.softRing(ctx, Kit.facing(tgt, (tgt - center(A)).Unit), u, 7 * u, color, 0.35)
		if runes then
			local r = rune(Kit, ctx, CF(tgt) * CFrame.Angles(math.pi / 2, 0, 0), 1.6 * u, color, 0.5)
			Kit.fade(r, 0.45)
		end
	end)
end

NORMAL.Chronodon = function(Kit, ctx, A, T, u, I)
	tailSwipe(Kit, ctx, A, T, u, I, C.Chronodon[1], C.Chronodon[2], false)
end

NORMAL.Runenpanzer = function(Kit, ctx, A, T, u, I)
	tailSwipe(Kit, ctx, A, T, u, I, C.Runenpanzer[1], WHITE, true)
end

function SpecialFx.normal(Kit, ctx, id: string, actor: Model, target: Model, impact: number?)
	local fn = NORMAL[id]
	if not fn then return false end
	fn(Kit, ctx, actor, target, unit(actor) * (ctx.s or 1), impact or 0.35)
	return true
end

function SpecialFx.attack(Kit, ctx, id: string, actor: Model, target: Model)
	local fn = ATTACK[id]
	if not fn then return false end
	fn(Kit, ctx, actor, target, unit(actor) * (ctx.s or 1))
	return true
end

return SpecialFx
