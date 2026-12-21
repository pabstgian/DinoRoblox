--!strict
--[[
	SeaWorldBuilder/Leben – Tiere im Wasser: grosse Meeressaurier auf weiten Kreisen, Fischschwärme, Quallen, Mantas und
	Schildkröten. Bewegt werden sie nur im Client (SeaWorldController) über die Attribute am Model:
	  SeaAnim    "orbit" (Kreis um SeaCenter), "school" (Kreis, jeder Fisch wackelt einzeln), "bob" (auf und ab), "wheel" (Drehung)
	  SeaSpeed   Grad je Sekunde      SeaAmp, SeaPeriod, SeaPhase   Auf und Ab
	Der Ordner ist ausserhalb der Zone lokal ausgehängt.
]]

local Leben = {}

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local TAU = math.pi * 2

local BIG = {
	Riff = { "Shonisaurus_swim", "Elasmosaurus_swim", "Mosasaurus_swim", "Liopleurodon_swim", "Elasmosaurus_swim" },
	Stadt = { "Liopleurodon_swim", "Elasmosaurus_swim", "Shonisaurus_swim", "Elasmosaurus_swim", "Mosasaurus_swim" },
	Vulkan = { "Mosasaurus_swim", "Megalodon_swim", "Liopleurodon_swim", "Mosasaurus_swim", "Shonisaurus_swim" },
	Tiefsee = { "Megalodon_swim", "Shonisaurus_swim", "Elasmosaurus_swim", "Megalodon_swim", "Mosasaurus_swim" },
}
local FISH = { "FischClown", "FischDoktor", "FischKaiser", "FischSchwarm" }

function Leben.build(env: any, step: any, rng: any)
	local k, T, th, Sea = env.k, env.T, env.th, env.Sea
	local id = env.set.id
	local cx, cz = Sea.sky.center[1], Sea.sky.center[2]

	local function motion(m: Instance?, kind: string, ctx: any, speed: number, amp: number, period: number)
		if m == nil then
			return
		end
		m:SetAttribute("SeaAnim", kind)
		m:SetAttribute("SeaCenter", (ctx.origin * CF(cx, 0, cz)).Position)
		m:SetAttribute("SeaSpeed", speed)
		m:SetAttribute("SeaAmp", amp)
		m:SetAttribute("SeaPeriod", period)
		m:SetAttribute("SeaPhase", k.range(rng, 0, 100))
	end
	--- Rahmen auf dem Kreis, Blick in Schwimmrichtung (dir = 1: gegen den Uhrzeiger von oben).
	local function onCircle(a: number, r: number, y: number, dir: number): CFrame
		return CF(cx, y, cz) * ANG(0, a, 0) * CF(r, 0, 0) * (if dir > 0 then CFrame.identity else ANG(0, math.pi, 0))
	end

	step("Meeressaurier", nil, function(ctx: any)
		for i, name in BIG[id] do
			local dir = if i % 2 == 0 then -1 else 1
			local r = 400 + i * 38
			local y = ({ 95, 60, 150, 35, 190 })[i]
			local cf = onCircle(i / 5 * TAU, r, y, dir) * ANG(0, 0, 0.12)
			local m = T.model(ctx, name, cf, k.range(rng, 0.95, 1.4), { group = true, shadow = false })
			motion(m, "orbit", ctx, dir * k.range(rng, 2.4, 3.6), 9, k.range(rng, 9, 14))
		end
	end)

	step("Fischschwaerme", nil, function(ctx: any)
		for i = 1, 14 do
			local m = Instance.new("Model")
			m.Name = "Schwarm"
			local sub = k.M.Blocks.sub(ctx, m, nil)
			local dir = if i % 2 == 0 then -1 else 1
			local r = k.range(rng, 250, 420)
			local cf = onCircle(i / 14 * TAU, r, k.range(rng, 6, 130), dir)
			local kind = FISH[i % #FISH + 1]
			for j = 1, 13 do
				local off = V3(k.range(rng, -13, 13), k.range(rng, -7, 7), k.range(rng, -20, 20))
				T.model(sub, kind, cf * CF(off) * ANG(k.range(rng, -0.1, 0.1), k.range(rng, -0.2, 0.2), 0), k.range(rng, 1.1, 1.9))
			end
			m.WorldPivot = ctx.origin * cf
			m.Parent = ctx.parent
			motion(m, "school", ctx, dir * k.range(rng, 5, 9), 4, k.range(rng, 5, 9))
		end
	end)

	step("Quallen", nil, function(ctx: any)
		local n = if id == "Tiefsee" then 24 elseif id == "Riff" then 14 else 11
		for i = 1, n do
			local a = i * 2.39996
			local r = k.range(rng, 310, 460)
			local c = th.coral[i % #th.coral + 1]
			local m = T.model(ctx, "Qualle1", CF(cx + math.cos(a) * r, k.range(rng, 70, 190), cz + math.sin(a) * r) * ANG(k.range(rng, -0.15, 0.15), a, 0), k.range(rng, 0.8, 1.9), {
				group = true,
				colors = { glow_dom = c, glow_rand = c:Lerp(Color3.new(1, 1, 1), 0.55), arm = c:Lerp(Color3.new(1, 1, 1), 0.35) },
			})
			for _, p in if m then m:GetChildren() else {} do
				if p:IsA("BasePart") and p.Name ~= "glow_kern" then
					p.Transparency = 0.2
					if p.Name == "glow_dom" then
						p.Material = Enum.Material.SmoothPlastic
					end
				end
			end
			motion(m, "bob", ctx, k.range(rng, -6, 6), 9, k.range(rng, 7, 13))
		end
	end)

	step("Rochen", nil, function(ctx: any)
		for i = 1, 9 do
			local dir = if i % 2 == 0 then -1 else 1
			local name = if i % 3 == 0 then "Manta" else "Schildkroete"
			local cf = onCircle(i / 9 * TAU + 0.3, k.range(rng, 260, 400), k.range(rng, 40, 150), dir) * ANG(0, 0, dir * 0.15)
			local m = T.model(ctx, name, cf, k.range(rng, 0.9, 1.5), { group = true })
			motion(m, "orbit", ctx, dir * k.range(rng, 2.5, 4.5), 6, k.range(rng, 6, 10))
		end
	end)
end

return Leben
