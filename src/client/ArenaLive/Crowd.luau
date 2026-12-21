--!strict
-- Keep animated supporters outside the arena so a private fight never clones their rigs.
local Workspace = game:GetService("Workspace")
local Fan = require(script.Parent.Fan)
local Outfits = require(script.Parent.Outfits)

local Crowd = {}
Crowd.__index = Crowd

type Seat = {
	cf: CFrame, scale: number, gear: string, home: boolean, seed: number,
}
type Supporter = {
	rig: {step: (any, number, number, Vector3, number) -> (), destroy: (any) -> ()},
	position: Vector3, side: number, offset: number, tick: number,
}

local function shuffle<T>(list: {T}, rng: Random)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Seat parts span one continuous bench between handrails. Sort by stand coordinates
-- so replication order and the translated private arena yield the same seating plan.
local function seating(stands: Instance, center: Vector3, lite: boolean, rng: Random, mixed: boolean): {Seat}
	local seats: {Seat} = {}
	local swap = rng:NextNumber() < 0.5
	for _, name in {"StandSouth", "StandEast", "StandWest"} do
		local stand = stands:FindFirstChild(name)
		if not stand then continue end
		local south = name == "StandSouth"
		local benches: {BasePart} = {}
		for _, part in stand:GetChildren() do
			if part.Name == "Seat" and part:IsA("BasePart") then
				table.insert(benches, part)
			end
		end
		table.sort(benches, function(a, b)
			local p, q = a.Position, b.Position
			if p.Y ~= q.Y then return p.Y < q.Y end
			return if south then p.X < q.X else p.Z < q.Z
		end)
		local extra = rng:NextInteger(1, 4)
		local row, section, height = 0, 0, -math.huge
		for _, bench in benches do
			local pos = bench.Position
			if pos.Y > height + 0.1 then
				row, section, height = row + 1, 0, pos.Y
			end
			section += 1
			local belowBoard = south and math.abs(pos.X - center.X) < 50
			-- Stagger the rear row. Keep the board clear and leave the back
			-- terraces beneath the two shade sails and box seats unoccupied.
			local count = 0
			if row == 1 then
				count = if lite and not south then 3 else 4
			elseif not lite and row == (if belowBoard then 2 else 3) then
				count = 3
			elseif lite and not south and row == 3 and section == extra then
				count = 1
			end
			if count == 0 then continue end

			local sectionHome = (pos.X > center.X) == swap
			local leader = rng:NextInteger(1, count)
			for col = 1, count do
				local home = if mixed then rng:NextNumber() < 0.5 else sectionHome
				local x = ((col - (count + 1) / 2) / 4) * bench.Size.X + rng:NextNumber(-0.45, 0.45)
				local foot = bench.CFrame:PointToWorldSpace(Vector3.new(x, bench.Size.Y / 2, 0))
				local cf = CFrame.lookAt(foot, Vector3.new(center.X, foot.Y, center.Z))
				local gear = "None"
				if col == leader and not belowBoard and (south or row == 1) then
					gear = if (section + row) % 2 == 0 then "Flag" else "Banner"
				elseif (row == 1 and col == leader % count + 1) or (not belowBoard and south and col == 2) then
					gear = "Crest"
				end
				table.insert(seats, {
					cf = cf, home = home, gear = gear,
					scale = if belowBoard then rng:NextNumber(1.42, 1.55) else rng:NextNumber(1.63, 1.83),
					seed = rng:NextInteger(1, 1000000),
				})
			end
		end
	end
	shuffle(seats, rng)
	return seats
end

function Crowd.new(arena: Instance, center: Vector3, seed: number, lite: boolean,
	homeColor: Color3, awayColor: Color3, homeId: number, awayId: number)
	local source = arena:FindFirstChild("Arena") or arena
	local stands = source:FindFirstChild("Stands")
	local rng = Random.new(seed)
	local mixed = seed % 2 == 0
	local seats = if stands then seating(stands, center, lite, rng, mixed) else {}
	local wardrobe = table.clone(Outfits)
	shuffle(wardrobe, rng)
	local folder = Instance.new("Folder")
	folder.Name = "ArenaSupporters"
	folder:SetAttribute("Seating", if mixed then "Mixed" else "Sections")
	folder.Parent = Workspace

	local hidden: {[BasePart]: number} = {}
	local old = source:FindFirstChild("Crowd")
	if old and #seats > 0 then
		for _, part in old:GetDescendants() do
			if part:IsA("BasePart") then
				hidden[part] = part.LocalTransparencyModifier
				part.LocalTransparencyModifier = 1
			end
		end
	end

	local fans: {Supporter} = {}
	return setmetatable({
		folder = folder, fans = fans, seats = seats, hidden = hidden, lite = lite, wardrobe = wardrobe,
		placed = {} :: {[number]:boolean}, tryAfter = 0,
		homeColor = homeColor, awayColor = awayColor, homeId = homeId, awayId = awayId,
	}, Crowd)
end

type State = typeof(Crowd.new(nil :: any, Vector3.zero, 0, false, Color3.new(), Color3.new(), 0, 0))

function Crowd.step(self: State, now: number, intensity: number, focus: Vector3, reaction: number, side: number)
	local fans, seats = self.fans, self.seats
	-- Amortize rig construction across frames without spawning background tasks.
	if #fans < #seats and now >= self.tryAfter then
		local budget = if self.lite then 1 else 2
		local began = os.clock()
		local missing: {[string]:boolean} = {}
		for i, seat in seats do
			if self.placed[i] then continue end
			local outfit = self.wardrobe[(i - 1) % #self.wardrobe + 1]
			local kind = if outfit.female then "Woman" else "Man"
			if missing[kind] then continue end
			local rig = Fan.new(self.folder, seat.cf, seat.scale, outfit,
				if seat.home then self.homeColor else self.awayColor,
				if seat.home then self.homeId else self.awayId, seat.gear, seat.seed, self.lite)
			if not rig then
				missing[kind] = true
				continue
			end
			self.placed[i] = true
			fans[#fans + 1] = {
				rig = rig, position = seat.cf.Position + Vector3.yAxis * 6, side = if seat.home then -1 else 1,
				offset = (seat.seed % 97) / 97, tick = -1,
			}
			budget -= 1
			if budget == 0 or os.clock() - began > .002 then break end
		end
		if budget > 0 and next(missing) then self.tryAfter = now + .25 end
	end

	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view, size = camera.CFrame, camera.ViewportSize
	local tanY = math.tan(math.rad(camera.FieldOfView * 0.5))
	local tanX = tanY * size.X / math.max(size.Y, 1)
	for _, fan in fans do
		local p = view:PointToObjectSpace(fan.position)
		local z = -p.Z
		if z < -14 or math.abs(p.Y) > z * tanY + 18 or math.abs(p.X) > z * tanX + 18 then continue end
		local rate = if z < 150 then 24 elseif z < 290 then 15 else 11
		if self.lite then rate *= 0.7 end
		local tick = math.floor(now * rate + fan.offset)
		if tick == fan.tick then continue end
		fan.tick = tick
		local backing = side == 0 or side == fan.side
		fan.rig:step(now, intensity * (if backing then 1 else 0.65), focus, reaction * (if backing then 1 else 0.22))
	end
end

function Crowd.destroy(self: State)
	for _, fan in self.fans do fan.rig:destroy() end
	for part, previous in self.hidden do
		if part.Parent then part.LocalTransparencyModifier = previous end
	end
	table.clear(self.hidden)
	table.clear(self.seats)
	table.clear(self.fans)
	self.folder:Destroy()
end

return Crowd
