--!strict
local Kit = require(script.Parent.UiKit)
local Boss = require(script.Parent.Boss)
local C, R = Kit.C, Kit.ramps

local UiLobby = {}
local ids = { "CinderKing", "Frostveil", "Stormhorn" }
local prizes = { "12,000 coins + 2 Special Eggs", "18,000 coins + 3 Special Eggs", "25,000 coins + 4 Special Eggs" }
local tiers = { "I", "II", "III" }

local function portrait(parent: Frame, id: string, w: number, h: number)
	local view = Instance.new("ViewportFrame")
	view.Name = "Portrait"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(w, h)
	view.Ambient = Color3.fromRGB(181, 179, 188)
	view.LightColor = Color3.fromRGB(255, 246, 221)
	view.LightDirection = Vector3.new(-0.5, -1, 0.7)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 31
	camera.Parent = view
	view.CurrentCamera = camera
	local model = Boss.build(id, 12)
	model.Parent = view
	local cf, size = model:GetBoundingBox()
	local focus = cf.Position
	local distance = math.max(size.Y * 1.24, math.max(size.X, size.Z) * h / w) * 1.88 + 1.2
	camera.CFrame = CFrame.lookAt(focus + Vector3.new(-0.84, 0.24, -0.57).Unit * distance, focus)
	view.Parent = parent
end

local function shell(parent: GuiObject, width: number, height: number)
	parent.BackgroundTransparency = 0.36
	local size = parent.AbsoluteSize
	local panel = Kit.pin(parent, "RaidPanel", width, height, 0.5, 0.5, math.min(1.16, (size.X - 18) / width, (size.Y - 14) / height))
	panel.BackgroundTransparency = 0
	Kit.round(panel, 19, 4)
	Kit.tint(panel, {top = C.panelTop, bottom = C.panelBottom})
	local head = Kit.box(panel, "Header", -3, -2, width + 6, 63, C.white, 17, 4)
	Kit.tint(head, Kit.families.progress)
	Kit.text(head, "Title", "BOSS RAIDS", 48, 4, width - 96, 54, 42)
	return panel
end

function UiLobby.new(parent: GuiObject, send: (string, any?) -> (), close: () -> ())
	local tall = parent.AbsoluteSize.X < parent.AbsoluteSize.Y
	local w, h = if tall then 454 else 934, if tall then 744 else 516
	local panel = shell(parent, w, h)
	Kit.button(panel, "Close", "X", w - 52, 7, 44, 44, R.deny, close)
	local status = Kit.text(panel, "Status", "Looking for parties…", 8, 67, w - 16, 34, 24, C.textOnLight)
	local cards = {}
	local joined: string? = nil
	for i, id in ids do
		local info = Boss.info(id)
		local x, y = if tall then 13 else 14 + (i - 1) * 306, if tall then 108 + (i - 1) * 157 else 108
		local cw, ch = if tall then 428 else 294, if tall then 147 else 299
		local card = Kit.box(panel, id, x, y, cw, ch, C.white, 14, 3)
		Kit.tint(card, {top = info.color, bottom = info.color:Lerp(C.outline, 0.55)})
		local preview = Kit.box(card, "Boss", 0, if tall then 0 else 30, if tall then 172 else cw, if tall then ch else 147)
		local ok, err = pcall(portrait, preview, id, preview.Size.X.Offset, preview.Size.Y.Offset)
		if not ok then warn("[Raids] Portrait", id, err) end
		local tx = if tall then 172 else 8
		local tw = cw - tx - 8
		Kit.text(card, "BossName", tiers[i] .. "   " .. info.name, tx, 3, tw, 37, 30)
		Kit.text(card, "Reward", prizes[i], tx, if tall then 41 else 171, tw, 29, 20, C.coins)
		local party = Kit.text(card, "Party", "", tx, if tall then 68 else 201, tw, 28, 19)
		local button = Kit.button(card, "Join", "…", tx + 4, ch - (if tall then 53 else 65), tw - 8, if tall then 46 else 55, R.inactive, function()
			if not joined then send("Join", id) end
		end)
		cards[id] = { party = party, button = button }
	end
	local footer = Kit.box(panel, "Footer", 12, if tall then 583 else 416, w - 24, if tall then 149 else 91)
	local details = Kit.text(footer, "Rules", "First win per boss each UTC day. Repeat wins give half the coins and 1 Coin Egg.", 0, 3, w - 24, if tall then 72 else 37, 21, C.textOnLight)
	details.TextWrapped = true
	local hint = Kit.text(footer, "Hint", "Bring your equipped team. The party leader starts the raid.", 0, if tall then 78 else 42, w - 24, if tall then 62 else 39, 22, C.textOnLight)
	hint.TextWrapped = true
	local names = Kit.text(footer, "Members", "", 0, 0, w - 24, if tall then 81 else 32, 21, C.textOnLight)
	names.TextWrapped = true
	local bottom = if tall then 88 else 39
	local leave = Kit.button(footer, "Leave", "LEAVE", w / 2 - 211, bottom, 135, 50, R.deny, function() send("Leave", nil) end)
	local start = Kit.button(footer, "Start", "START RAID", w / 2 - 62, bottom, 247, 50, R.confirm, function() send("Start", nil) end)
	leave.node.Visible, start.node.Visible = false, false

	return function(rooms: any, userId: number)
		joined = nil
		for _, id in ids do
			local room = rooms[id]
			if room then
				for _, member in room.members do
					if member.userId == userId then joined = id end
				end
			end
		end
		for _, id in ids do
			local card, room = cards[id], rooms[id]
			local count = if room then #room.members else 0
			local locked = room and (room.active or count >= 4)
			card.party.Text = if count > 0 then `{room.members[1].name}  •  {count}/4` else "No party yet"
			if joined == id then
				card.button.set("YOUR PARTY", R.amber, false)
			elseif locked then
				card.button.set(if room.active then "IN BATTLE" else "FULL", R.inactive, false)
			else
				card.button.set(if room then "JOIN PARTY" else "CREATE PARTY", if joined then R.inactive elseif room then R.confirm else R.info, joined == nil)
			end
		end
		details.Visible, hint.Visible = not joined, not joined
		leave.node.Visible, start.node.Visible = joined ~= nil, joined ~= nil
		names.Visible = joined ~= nil
		if not joined then
			status.Text = "Choose a boss  •  2–4 players"
			return
		end
		local mine = rooms[joined]
		local list = {}
		for _, p in mine.members do
			table.insert(list, if p.userId == mine.leader then p.name .. " (leader)" else p.name)
		end
		names.Text = table.concat(list, "   •   ")
		local leader = mine.leader == userId
		local solo = #list < 2
		status.Text = if solo then "You need at least one more player" else `{#list}/4 players  •  {Boss.info(joined).name}`
		local caption = if solo then "NEED 2 PLAYERS" elseif not leader then "WAIT FOR LEADER" else "START RAID"
		start.set(caption, if leader and not solo then R.confirm else R.inactive, leader and not solo)
	end
end

return UiLobby
