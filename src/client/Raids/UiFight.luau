--!strict
local Input = game:GetService("UserInputService")
local Kit = require(script.Parent.UiKit)
local Boss = require(script.Parent.Boss)
local R, C = Kit.ramps, Kit.C
local UiFight = {}

local function cd(t: number): string
	return string.format("%.1f", math.ceil(math.max(0, t) * 10) / 10)
end

function UiFight.new(parent: GuiObject, send: (string, any?) -> ())
	local size = parent.AbsoluteSize
	local portrait = size.Y > size.X
	local scale = math.min(1.24, size.X / (if portrait then 642 else 923), size.Y / 590)
	local barScale = math.min(1.12, size.X / (if portrait then 670 else 1060), size.Y / 560)
	local top = Kit.pin(parent, "Boss", 592, 115, 0.5, 0, barScale)
	local title = Kit.text(top, "Name", "", 35, 0, 408, 39, 32)
	local clock = Kit.text(top, "Timer", "", 428, 1, 126, 38, 30, C.coins)
	local hp = Kit.bar(top, 20, 42, 552, 26, R.deny)
	local warning = Kit.text(top, "Incoming", "", 8, 71, 576, 39, 29)
	local stats = Kit.pin(parent, "Party", 192, 216, 0, 0.5, barScale)
	local allies = {}
	for i = 1, 4 do
		local y = (i - 1) * 53
		local name = Kit.text(stats, "Name", "", 10, y, 176, 27, 21)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local meter = Kit.box(stats, "Meter", 11, y + 29, 167, 16)
		allies[i] = { name = name, meter = meter, update = Kit.bar(meter, 0, 0, 167, 16, R.confirm) }
	end

	local leave = Kit.pin(parent, "Exit", 128, 60, 1, if portrait then 0.16 else 0, barScale)
	local armed = 0
	local exit = Kit.button(leave, "Leave", "LEAVE", 6, 6, 115, 45, R.deny, function()
		if os.clock() < armed then
			send("Leave", nil)
			armed = 0
		else
			armed = os.clock() + 2.5
		end
	end)
	local bottom = Kit.pin(parent, "Actions", 612, 146, 0.5, 1, scale)
	local team = {}
	for i = 1, 3 do
		local slot = Kit.button(bottom, "Slot" .. i, "", 0, 1, 191, 58, R.info, function() send("Switch", i) end)
		slot.label.Size = UDim2.fromOffset(179, 27)
		team[i] = { slot = slot, hp = Kit.bar(slot.node, 9, 34, 173, 17, R.confirm) }
	end
	local attack = Kit.button(bottom, "Attack", "ATTACK", 8, 70, 191, 65, R.confirm, function() send("Attack", nil) end)
	local special = Kit.button(bottom, "Special", "SPECIAL", 211, 70, 191, 65, R.amber, function() send("Special", nil) end)
	local guard = Kit.button(bottom, "Guard", "GUARD", 414, 70, 191, 65, R.info, function() send("Guard", nil) end)
	local intro = Kit.text(bottom, "Intro", "", 0, 75, 612, 58, 42, C.coins)

	return function(state: any, userId: number, now: number)
		local me: any = nil
		local starting = now < state.startedAt
		local keys = Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		top.Visible, stats.Visible = not starting, not starting
		intro.Visible = starting
		for _, button in { attack, special, guard } do button.node.Visible = not starting end
		if starting then
			intro.Text = `GET READY   {math.ceil(state.startedAt - now)}`
			for _, t in team do t.slot.node.Visible = false end
			return
		end

		title.Text = Boss.info(state.bossId).name
		local left = math.max(0, math.ceil(state.endsAt - now))
		clock.Text = string.format("%d:%02d", math.floor(left / 60), left % 60)
		hp(state.bossHp, state.bossMax, `{state.bossHp} / {state.bossMax}`)
		for i, ally in allies do
			local player = state.players[i]
			ally.meter.Visible = player ~= nil
			ally.name.Visible = player ~= nil
			if player then
				local self = player.userId == userId
				if self then me = player end
				local current = player.team[player.active]
				ally.name.Text = if self then "You" else player.name
				ally.name.TextColor3 = if self then C.coins else C.white
				ally.update(current.hp, current.maxHp, if current.hp <= 0 then "KO" else `{player.damage} damage`)
			end
		end
		if not me then return end
		exit.set(if armed > os.clock() then "SURE?" else "LEAVE", R.deny, true)
		local incoming = state.hitAt - now
		local guarding = me.guardUntil >= state.hitAt
		local knocked = me.team[me.active].hp <= 0
		local ready = incoming <= 1.30 and incoming > 0 and not guarding and me.guardAt <= now
		warning.TextColor3 = if guarding then C.check elseif ready then C.coins elseif state.heavy then C.damage else C.white
		local alert = if guarding then "BLOCKED" elseif ready then "GUARD NOW" elseif state.heavy then "HEAVY" else "INCOMING"
		warning.Text = if knocked then "Team knocked out  •  Spectating" else `{alert}   {state.attackName}   {cd(incoming)}s`

		for i, t in team do
			local dino = me.team[i]
			t.slot.node.Visible = dino ~= nil
			if dino then
				local active = i == me.active
				local key = if keys then `{i}   ` else ""
				local name = dino.id:gsub("(%l)(%u)", "%1 %2")
				t.slot.node.Position = UDim2.fromOffset(8 + (i - 1 + (3 - #me.team) / 2) * 203, 1)
				t.slot.set(key .. name, if dino.hp == 0 then R.inactive elseif active then R.amber else R.info,
					not active and dino.hp > 0 and me.attackAt <= now)
				t.hp(dino.hp, dino.maxHp, if dino.hp > 0 then `{dino.hp} / {dino.maxHp}` else "KO")
			end
		end
		local function ability(button: any, key: string, caption: string, at: number, ramp: any)
			local remaining = at - now
			local enabled = not knocked and remaining <= 0
			local text = if knocked then "KO" elseif enabled then (if keys then key .. "   " else "") .. caption else caption .. " " .. cd(remaining)
			button.set(text, if enabled then ramp else R.inactive, enabled)
		end
		ability(attack, "Q", "ATTACK", me.attackAt, R.confirm)
		ability(special, "E", "SPECIAL", math.max(me.specialAt, me.attackAt), R.amber)
		ability(guard, "F", "GUARD", me.guardAt, if ready then R.amber else R.info)
	end
end
return UiFight
