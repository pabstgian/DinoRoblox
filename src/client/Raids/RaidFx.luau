--!strict
-- Local presentation only. All paths and sounds use server hit timestamps.
local DeviceMode = require(game:GetService("ReplicatedStorage").Shared.Modules.DeviceMode)
local Draw = require(script.Parent.RaidFxDraw)
local Audio = require(script.Parent.RaidFxAudio)
local SantaFx = require(script.Parent.SantaFx)
local KrampusFx = require(script.Parent.KrampusFx)

local RaidFx = {}
local V, rgb = Vector3.new, Color3.fromRGB
local UP, TAU = Vector3.yAxis, math.pi * 2
local WHITE = rgb(255, 250, 221)
local GOLD = rgb(255, 179, 40)
local themes: { [string]: { Color3 } } = {
	CinderKing = { rgb(255, 77, 19), rgb(255, 195, 46) },
	Frostveil = { rgb(46, 165, 255), rgb(167, 252, 255) },
	Stormhorn = { rgb(159, 79, 255), rgb(255, 218, 62) },
	SantaClausRex = { rgb(232, 34, 50), rgb(150, 228, 255) }, -- 21.12.2026 Weihnachts-Boss (SantaFx)
	KrampusDragon = { rgb(255, 78, 26), rgb(255, 190, 60) }, -- 22.12.2026 Boss der Drachenwelt (KrampusFx)
}
-- Bosse mit eigenen Attacken-Bildern je Attacke
local ownFx: { [string]: any } = { SantaClausRex = SantaFx, KrampusDragon = KrampusFx }
local lead: { [string]: number } = { Intro = 0.9, Result = 0.44, Boss = 1.5 }
type Event = {
	kind: string, at: number, big: boolean, from: Vector3, to: Vector3,
	wound: boolean, hit: boolean,
	skill: string?, points: { Vector3 }?,
}

local function unit(x: number): number
	return math.clamp(x, 0, 1)
end

function RaidFx.new(parent: Instance, bossId: string, frame: CFrame, scale: number)
	local center = Vector3.zero
	local folder = Instance.new("Folder")
	folder.Name = "RaidEffects"
	folder.Parent = parent
	local lite = DeviceMode.isPhone()
	local draw = Draw.new(folder, lite, frame, scale)
	local sound = Audio.new(folder, bossId)
	local palette = themes[bossId] or themes.CinderKing
	local color, glow = palette[1], palette[2]
	local storm, ice = bossId == "Stormhorn", bossId == "Frostveil"
	local ownModule = ownFx[bossId]
	local own: any = if ownModule then ownModule.new(draw, lite) else nil
	local skill: string? = nil
	local events: { Event } = {}
	local fx = {}

	local function floor(pos: Vector3)
		return V(pos.X, center.Y + 1.2, pos.Z)
	end

	local function bolt(a: Vector3, b: Vector3, seed: number, width: number, fade: number)
		local prev = a
		local n = if lite then 5 else 8
		for i = 1, n do
			local u = i / n
			local offset = V(math.sin(i * 18.42 + seed), 0, math.cos(i * 5.1 - seed)) * (math.sin(u * math.pi) * 11)
			local p = a:Lerp(b, u) + offset
			draw.line(prev, p, width, if i % 3 == 1 then glow else WHITE, fade)
			if not lite and i == 4 then
				draw.line(p, p + V(15, -19, 5), width * 0.58, color, fade)
			end
			prev = p
		end
	end

	-- One-sided wedges alternate inclination, with a narrow lit cutting edge.
	local function spike(p: Vector3, height: number, angle: number, fade: number)
		if height < 0.35 then
			return
		end
		local cf = CFrame.new(p) * CFrame.Angles(0, angle, 0) * CFrame.Angles(-0.35, 0, 0)
		draw.part(cf * CFrame.new(0, height / 2, 0), V(0.18, 1, 0.29) * height, color, fade, Enum.PartType.Wedge)
		draw.line((cf * V(0, 0, -0.145 * height)), (cf * V(0, height, 0.145 * height)), height * 0.045, glow, fade)
	end

	local function charge(source: Vector3, u: number, tint: Color3)
		draw.orb(source, 3 + 12 * u, WHITE, 0.78 - 0.68 * u)
		draw.orb(source, 7 + 16 * u, tint, 0.86 - 0.23 * u)
		local n = if lite then 5 else 10
		for i = 1, n do
			local a = TAU * i / n + 4 * u
			local axis = V(math.cos(a), 0.67 * math.sin(a), math.sin(i + a))
			local radius = 7 + (1 - u) * (20 + 7 * math.sin(i))
			draw.line(source + axis * radius, source + axis * (radius + 9), 1.23, tint, 0.9 - u * 0.75)
		end
	end

	-- Three distinct attacks. Ballistic fire, a fan of ice lances, or
	-- stepped lightning. The entire marked strip detonates at the same time.
	local function boss(e: Event, t: number, span: number)
		local base = floor(e.to)
		if own then
			own.attack(e, t, base, span)
			return
		end
		local source = e.from
		local power = if e.big then 1.23 else 1
		if t < 0 then
			local u = unit(1 + t / lead.Boss)
			local pulse = 0.5 + 0.5 * math.sin(20 * u)
			draw.ring(base, 29, span + 18, 1.3 + u * 1.7, color, 0.15 + 0.36 * pulse, true)
			draw.ring(base, 29 + 14 * (1 - u), span + 18 + 24 * (1 - u), 0.9, glow, 0.69 - 0.5 * u)
			if t < -0.18 then
				charge(source, u, glow)
			end
		else
			local r = 1 - (1 - unit(t / 0.59)) ^ 2
			draw.ring(base, 10 + 37 * r, span + 36 * r, 3.1 - 2.9 * r, glow, r * r)
			draw.burst(e.to, t, glow, power, 0.86)
		end
		if t < -0.56 then
			return
		end
		local edge = if lite then 1 else 2
		for i = -edge, edge do
			local point = base + V(i % 2 * 7, 0, span * i / edge)
			local life = unit(t / 0.83)
			if storm then
				if t < 0 then
					local height = 2 + 25 * (1 + t / 0.56) ^ 3
					draw.line(point, point + UP * height, 1.5, glow, 0.3)
				elseif t < 0.34 then
					local flash = math.floor(t * 15)
					bolt(point + V(-27, 135, i * 8), point, flash + i, (if flash % 2 == 0 then 3.6 else 1.1) * power, t / 0.36)
				end
			elseif ice then
				if t < 0 then
					local u = unit((t + 0.56) / 0.56)
					local tip = source:Lerp(point, u ^ 2)
					draw.line(tip, source:Lerp(point, unit(u ^ 2 - 0.36)), 3.2, glow, 0.13)
				else
					local h = (1 - (1 - unit(t / 0.14)) ^ 3) * (1 - life ^ 4)
					spike(point, (34 + 7 * math.sin(i * 4)) * h * power, i * 2, life ^ 3)
					spike(point + V(-7, 0, 6), 24 * h, i * 2 + math.pi, life ^ 3)
				end
			elseif t < 0 then
				local u = unit((t + 0.56) / 0.56)
				local v = unit(u - 0.19)
				local height = 29 + math.abs(i) * 9
				local p = source:Lerp(point, u) + UP * (4 * height * u * (1 - u))
				local trail = source:Lerp(point, v) + UP * (4 * height * v * (1 - v))
				draw.line(trail, p, 3.7, color, 0.18)
				draw.orb(p, power * 9, glow, 0)
			end
			if t >= 0 and life < 1 then
				local h = 4 * life * (1 - life)
				draw.orb(point + UP * (5 + 13 * h), (if ice then 11 else 22) * power * (1 - life ^ 2), color, 0.23 + 0.77 * life)
				for j = 1, (if lite then 2 else 4) do
					local dir = V(math.sin(j + i), 0, math.cos(5 * j - i))
					local pos = point + UP * ((21 + 11 * math.sin(i * j)) * h) + dir * (life * 36)
					draw.part(CFrame.new(pos) * CFrame.Angles(i * 2, life * 7, j), V(2, 5, 2) * power, glow, life ^ 3)
				end
			end
		end
	end

	local function bookend(e: Event, t: number)
		local win = e.kind == "Result" and e.big
		local base = if e.kind == "Result" then floor(e.to) else center + V(-86, 1.2, 0)
		local hue, edge = if win then GOLD else color, if win then WHITE else glow
		if t < 0 then
			local u = unit(1 + t / lead[e.kind])
			charge(e.from, u, hue)
			draw.ring(base, 94 - u * 58, 73 - u * 44, 1.5 + u, hue, 0.65 - 0.42 * u)
			return
		end
		local u = unit(t / 1.28)
		local r = 1 - (1 - u) ^ 3
		draw.burst(e.from, t, edge, if win then 1.65 else 0.71, 0.93)
		draw.ring(base, 32 + 92 * r, 24 + 83 * r, 3.5 - 3 * u, hue, 0.1 + 0.9 * u)
		local rays = if lite then 5 else 9
		for i = 1, rays do
			local a = math.pi * ((i - 1) / (rays - 1) - 0.5)
			local p = base + V(-56 * math.cos(a), 0, 60 * math.sin(a))
			local h = (56 + 48 * math.cos(a) + 10 * (i % 2)) * (1 - (1 - unit(t / 0.26)) ^ 3)
			if storm and not win then
				if t < 0.48 and i % 2 == 1 then
					bolt(p + V(-16, 115, 0), p, i + math.floor(t * 9), 2.1, t / 0.48)
				end
			elseif ice and not win then
				spike(p, h * (1 - u ^ 3), a, u ^ 2)
			else
				local top = p + V(-17, h, math.sin(a) * 19)
				draw.line(p:Lerp(top, u ^ 2), top, (if win then 3 else 6) * (1 - u), hue, 0.18 + 0.82 * u)
				draw.orb(top, (1 - u) * 9, edge, u)
			end
		end
		if win and t < 2.15 then
			local age = t / 2.15
			local n = if lite then 12 else 29
			for i = 1, n do
				local v = age ^ 2
				local p = base + V(77 * math.sin(i * 7), (83 + i % 5 * 9) * (1 - v), 81 * math.cos(i)) * (0.53 + 0.47 * r)
				draw.part(CFrame.new(p) * CFrame.Angles(i, i + 6 * t, i - 4 * t), V(2.2, 4, 0.5), if i % 3 == 0 then WHITE else GOLD, age ^ 4)
			end
		end
	end

	local warning: Event? = nil
	local span = 30
	local function position(world: Vector3): Vector3
		return frame:PointToObjectSpace(world) / scale
	end

	local function positions(list: { Vector3 }?): { Vector3 }
		local result = {}
		for _, world in list or {} do
			table.insert(result, position(world))
		end
		return result
	end

	function fx:cancel()
		warning = nil
	end

	--- Name der laufenden Attacke (nur Bosse mit mehreren Attacken)
	function fx:setSkill(id: any)
		if type(id) == "string" then
			skill = id
		end
	end

	function fx:warn(at: number, heavy: boolean, from: Vector3, to: Vector3, extent: number, points: { Vector3 }?)
		span = math.max(14, extent / scale)
		warning = {
			kind = "Boss", at = at, big = heavy, from = position(from), to = position(to),
			wound = warning ~= nil and warning.wound, hit = false,
			skill = skill, points = positions(points),
		}
	end

	function fx:cue(kind: string, at: number, big: boolean, from: Vector3, to: Vector3, extent: number?, points: { Vector3 }?)
		warning = nil
		if extent then
			span = math.max(14, extent / scale)
		end
		table.insert(events, {
			kind = kind, at = at, big = big, from = position(from), to = position(to),
			wound = false, hit = false,
			skill = skill, points = positions(points),
		})
	end

	function fx:step(now: number)
		-- Server warnings may be delayed, moved or cancelled. Only a native
		-- Strikes impact marker is allowed to release the elemental burst.
		if own then
			own.aura(center + V(-86, 1.2, 0), now % 1000)
		end
		local pending = warning
		if pending and now > pending.at + 0.6 then
			warning = nil
		elseif pending and now >= pending.at - lead.Boss then
			local remaining = pending.at - now
			if not pending.wound and remaining > 0.2 then
				pending.wound = true
				sound("Boss", true, pending.big)
			end
			boss(pending, -math.max(0.01, remaining), span)
		end
		for i = #events, 1, -1 do
			local e = events[i]
			local t = now - e.at
			if t > (if e.kind == "Result" then 2.16 elseif e.kind == "Intro" then 1.3 elseif own then ownModule.life[e.skill or ""] or 1.2 else 0.88) then
				table.remove(events, i)
			elseif t >= -lead[e.kind] then
				if not e.wound and t < -0.15 then
					e.wound = true
					sound(e.kind, true, e.big)
				elseif not e.hit and t >= 0 then
					e.hit = true
					if t < 0.22 then
						sound(e.kind, false, e.big)
					end
				end
				if e.kind == "Boss" then
					boss(e, t, span)
				else
					bookend(e, t)
				end
			end
		end
		draw.finish()
	end

	function fx:destroy()
		table.clear(events)
		folder:Destroy()
	end
	return fx
end
return RaidFx
