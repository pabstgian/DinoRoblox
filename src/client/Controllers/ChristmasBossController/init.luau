--!strict
--[[
	ChristmasBossController – Ansage, Countdown und JOIN-Knopf für die Event-Bosse (21.12.2026). Alles kommt vom Server
	(ChristmasBossService, System "ChristmasBoss"); der Kampf selbst läuft in BattleUIController wie ein Raid.
	22.12.2026: zwei Bosse (Santa "dino", Krampus "dragon"), beide in beiden Welten. Es ist immer nur EINE Tafel zu sehen,
	pick() entscheidet welche. Santa kann man nur in der Dino-Welt betreten, Krampus nur in der Drachenwelt: JOIN in der
	falschen Welt sagt gross, wohin man muss (der Server prüft es).

	  Anmeldung      grosse Tafel oben Mitte mit JOIN. Nach dem Anmelden (oder X) nur noch die kleine Tafel.
	  Im Kampf       nur die kleine Tafel ohne Knopf (nichts zum Danebentippen).
	  Eier-Animation kleine Tafel links mit Knopf. Offenes Fenster: nichts, danach wieder die Ansage.
	  Ausgeschieden  kleine Tafel mit dem Leben des Bosses, am Ende die Geschenke.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg: any = require(Shared:WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript)
local Dragons: any = require(Shared:WaitForChild("Config"):WaitForChild("Dragons") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Plate: any = require(script:WaitForChild("Plate") :: ModuleScript)
local NOTICE_SCALE: number = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any

local TOP = 10
local FLASH_SECONDS = 6
local ChristmasBossController = {}

local player = Players.LocalPlayer
local playerGui: any = nil
local view: any = nil
local gui: ScreenGui = nil :: any
-- je Boss: Stand vom Server, mine = angemeldet, dismissed = mit X geschlossen, short = Name auf der kleinen Tafel
local slots: { [string]: any } = {
	dino = { key = "dino", boss = Cfg.bosses.dino, short = "SANTA REX", state = { phase = "wait" }, mine = false, dismissed = false },
	dragon = { key = "dragon", boss = Cfg.bosses.dragon, short = "KRAMPUS", state = { phase = "wait" }, mine = false, dismissed = false },
}
local current: any = slots.dino -- der Boss auf der Tafel
local flash: any = nil -- { key, title, sub, untilTime, travel? } oder { key, hint, untilTime }
-- 22.12.2026: Hinweis nach JOIN in der falschen Welt
local WRONG_WORLD = {
	dino = { "GO TO THE DINO WORLD!", "Only dinos can fight Santa Claus Rex." },
	dragon = { "GO TO THE DRAGON WORLD!", "Only dragons can fight Krampus." },
}
local shown: string? = nil
local shownKey: string? = nil
local ownsInset = false
local joinFunc: any = nil
local busy = false
local wake = Instance.new("BindableEvent")

local Countdown = require(game:GetService("ReplicatedStorage").Shared.Config.CountdownSounds)

local function sound(key: string, volume: number, pitch: number?)
	task.spawn(function()
		pcall(function()
			local controller: any = require(script.Parent:WaitForChild("SoundController", 5) :: ModuleScript)
			controller.play(key, { volume = volume, pitch = pitch })
		end)
	end)
end

local function inBattle(): boolean
	return player:GetAttribute("InBattle") == true or player:GetAttribute("BattleViewOpen") == true
end

local function meteorPlate(name: string): GuiObject?
	local alert = playerGui:FindFirstChild("MeteorAlert")
	if alert and alert.Enabled then
		local plate = alert:FindFirstChild(name)
		if plate and plate.Visible then
			return plate
		end
	end
	return nil
end

-- Andere Meldungen beginnen unter der grossen Tafel (gleiche Attribute wie die Meteor-Ansage).
local function reserve(on: boolean)
	if meteorPlate("Panel") then
		ownsInset = false
		return
	end
	if on then
		local bottom = gui.AbsolutePosition.Y + TOP + (Plate.H + 18) * view.scale.Scale
		ownsInset = true
		playerGui:SetAttribute("DinosaurrMeteorInset", math.max(0, math.ceil(bottom)))
		playerGui:SetAttribute("DinosaurrMeteorHeadline", true)
	elseif ownsInset then
		ownsInset = false
		playerGui:SetAttribute("DinosaurrMeteorInset", nil)
		playerGui:SetAttribute("DinosaurrMeteorHeadline", false)
	end
end

local function fit()
	local size = gui.AbsoluteSize
	if size.X < 1 then
		return
	end
	local width = math.max(size.X * 0.49, size.X - 380)
	view.scale.Scale = math.min(width / (Plate.W + 40), math.clamp(size.Y / 730, 0.85, 1.05)) * NOTICE_SCALE
	view.miniScale.Scale = math.clamp(size.X / 1300, 0.74, 1) * NOTICE_SCALE
end

local function setState(new: any)
	if type(new) ~= "table" then
		return
	end
	local slot = slots[new.boss or "dino"]
	if slot == nil then
		return
	end
	if new.phase == "join" then
		if slot.state.phase ~= "join" or slot.state.startsAt ~= new.startsAt then
			slot.dismissed = false
			flash = nil
			sound("mythicRumble", 0.8)
		end
		slot.mine = new.you == true
	elseif new.phase == "wait" then
		slot.mine = false
	end
	slot.state = new
	wake:Fire()
end

--- Welcher Boss kommt auf die Tafel? Offene Anmeldung zuerst (die eigene vor der fremden), dann der eigene Kampf.
local function pick(): any
	if flash ~= nil and flash.title ~= nil then
		return slots[flash.key]
	end
	local best, rank = current, 0
	for _, key in { "dino", "dragon" } do
		local slot = slots[key]
		local phase = slot.state.phase
		local value = 0
		if phase == "join" then
			value = if slot.mine then 4 elseif not slot.dismissed then 3 else 1
		elseif phase == "fight" and slot.mine then
			value = 2
		end
		if value > rank then
			best, rank = slot, value
		end
	end
	return best
end

local function join()
	local slot = current
	if busy or slot.state.phase ~= "join" or slot.mine then
		return
	end
	busy = true
	task.spawn(function()
		local ok, reply = pcall(joinFunc.InvokeServer, joinFunc, true, slot.key)
		busy = false
		if ok and type(reply) == "table" then
			setState(reply.state)
			if reply.wrongWorld == true then
				local words = WRONG_WORLD[slot.key]
				flash = { key = slot.key, title = words[1], sub = words[2], untilTime = os.clock() + 4, travel = true }
				sound("error", 0.6)
			elseif reply.ok ~= true and type(reply.message) == "string" then
				view.sub.Text = reply.message
				flash = { key = slot.key, hint = reply.message, untilTime = os.clock() + 3 }
			end
		end
		wake:Fire()
	end)
end

local function showFlash(key: string, title: string, sub: string)
	flash = { key = key, title = title, sub = sub, untilTime = os.clock() + FLASH_SECONDS }
	wake:Fire()
end

--- Welche Tafel jetzt? "big" | "flash" | "mini" | "miniJoin" | nil
local function decide(): string?
	local state, mine, dismissed = current.state, current.mine, current.dismissed
	if not Cfg.isActive() and state.phase ~= "fight" and flash == nil then
		return nil
	end
	local battle = inBattle()
	local reveal = playerGui:FindFirstChild("DrawReveal")
	local opening = reveal ~= nil and reveal:IsA("ScreenGui") and reveal.Enabled
	local quiet = playerGui:GetAttribute("DinosaurrOverlayQuiet") == true or playerGui:GetAttribute("DinosaurrEggPreview") == true
	if flash ~= nil and flash.title ~= nil and not quiet then
		return "flash"
	end
	if state.phase == "join" then
		if battle then
			return "mini"
		elseif opening then
			return if mine or dismissed then "mini" else "miniJoin"
		elseif quiet then
			return nil
		end
		return if mine or dismissed then "mini" else "big"
	elseif state.phase == "fight" and mine and not battle and not quiet and Workspace:GetServerTimeNow() > (state.startsAt or 0) + 12 then
		return "mini"
	end
	return nil
end

local function place(look: string?)
	local big = look == "big" or look == "flash"
	local small = look == "mini" or look == "miniJoin"
	if look ~= shown or current.key ~= shownKey then
		local wasBig, wasSmall = view.frame.Visible, view.mini.Visible
		shown, shownKey = look, current.key
		view.frame.Visible = big
		view.mini.Visible = small
		gui.Enabled = big or small
		if big or small then
			Plate.paint(view, current.key)
		end
		view.join.Visible = look == "big"
		view.close.Visible = look == "big"
		view.info.Visible = look == "big";
		(view.fill.Parent :: Frame).Visible = look == "big"
		view.title.Size = UDim2.fromOffset(if look == "big" then 330 else 480, 40)
		view.sub.Size = UDim2.fromOffset(if look == "big" then 330 else 480, if look == "big" then 24 else 30)
		if small then
			Plate.compactJoin(view, look == "miniJoin")
		end
		if big and not wasBig then
			view.frame.Position = UDim2.new(0.5, 0, 0, -170)
		elseif small and not wasSmall then
			view.mini.Position = UDim2.new(1, Plate.MINI_W, 0, 9)
		end
	end
	if big then
		local meteor = meteorPlate("Panel")
		local top = if meteor then meteor.AbsolutePosition.Y - gui.AbsolutePosition.Y + meteor.AbsoluteSize.Y + 14 else TOP
		local goal = UDim2.new(0.5, 0, 0, top)
		if view.goal ~= goal then
			view.goal = goal
			TweenService:Create(view.frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = goal }):Play()
		end
	else
		view.goal = nil
	end
	if small then
		local left = inBattle() or look == "miniJoin" or playerGui:GetAttribute("DinosaurrOverlayQuiet") == true
		local under = if meteorPlate("Compact") then 58 else 0
		-- Kampf am Handy: unter den Reserve-Dinos (dort steht nichts), mit Meteor-Timer eins höher
		local low = inBattle() and gui.AbsoluteSize.Y < 520
		view.mini.AnchorPoint = Vector2.new(if left then 0 else 1, 0)
		view.mini.Position = if left then UDim2.new(0, 30, if low then 0.62 else 0.34, if low then -under else under) else UDim2.new(1, -12, 0, 9 + under)
	end
	reserve(big)
end

local function draw(look: string?)
	if look == nil then
		return
	end
	local state, mine, boss = current.state, current.mine, current.boss
	local now = Workspace:GetServerTimeNow()
	if look == "flash" then
		view.title.Text = flash.title
		view.sub.Text = flash.sub
		return
	end
	local left = math.max(0, (state.startsAt or now) - now)
	if state.phase == "fight" then
		view.miniTitle.Text = string.upper(boss.name)
		view.miniTime.Text = `{math.ceil((state.left or 0) * 100)}%`
		view.miniFill.Size = UDim2.fromScale(math.clamp(state.left or 0, 0, 1), 1)
		return
	end
	local share = math.clamp(left / boss.joinSeconds, 0, 1)
	local clock = if left > 0 then string.format("%d:%02d", math.ceil(left) // 60, math.ceil(left) % 60) else "GO!"
	local count = tonumber(state.joined) or 0
	view.miniTitle.Text = if mine then "YOU'RE IN!" else current.short
	view.miniTime.Text = clock
	view.miniFill.Size = UDim2.fromScale(share, 1)
	view.title.Text = string.upper(boss.name) .. "!"
	view.sub.Text = if flash ~= nil and flash.hint and flash.key == current.key then flash.hint
		else `Beat him together! Win {boss.rewardPresents} {Cfg.currency.emoji}`
	view.fill.Size = UDim2.fromScale(share, 1)
	view.info.Text = `{clock}  ·  {count} {if count == 1 then "player" else "players"}`
	view.pulse.Scale = 1 + 0.035 * math.sin(os.clock() * 6)
end

local function loop()
	local lastSecond = -1
	while true do
		if flash ~= nil and os.clock() >= flash.untilTime then
			flash = nil
		end
		current = pick()
		local look = decide()
		place(look)
		draw(look)
		if current.state.phase == "join" and current.mine and look ~= nil then
			local startsAt = current.state.startsAt
			local left = startsAt - Workspace:GetServerTimeNow()
			local second = math.ceil(left)
			if second ~= lastSecond then
				Countdown.play("boss", second, sound) -- Klang: Config/CountdownSounds
			end
			lastSecond = second
		end
		local idle = flash == nil
		for _, slot in slots do
			idle = idle and (slot.state.phase == "wait" or slot.state.phase == "over")
		end
		if idle then
			wake.Event:Wait() -- nichts zu zeigen: keine Arbeit
		else
			task.wait(if look == "big" then 1 / 20 else 0.15)
		end
	end
end

function ChristmasBossController:Start()
	playerGui = player:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "ChristmasBossAlert"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 46
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	view = Plate.build(gui)
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	view.join.Activated:Connect(join)
	view.miniJoin.Activated:Connect(join)
	view.close.Activated:Connect(function()
		current.dismissed = true
	end)

	joinFunc = Net.func("ChristmasBoss", "Join")
	Net.event("ChristmasBoss", "State").OnClientEvent:Connect(setState)
	Net.event("ChristmasBoss", "Notice").OnClientEvent:Connect(function(text: any, key: any)
		local slot = slots[key or "dino"]
		if type(text) == "string" and slot then
			showFlash(slot.key, string.upper(slot.boss.name), text)
		end
	end)
	Net.event("ChristmasBoss", "Result").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		local presents = tonumber(result.presents) or 0
		local reward = if presents > 0 then `  +{presents} {Cfg.currency.emoji}` else ""
		local slot = slots[result.boss or "dino"] or slots.dino
		if result.won == true then
			showFlash(slot.key, slot.short .. " IS DOWN!", "The whole server won together!" .. reward)
			sound("victory", 0.8)
		else
			showFlash(slot.key, "HE GOT AWAY!", "Try again next time." .. reward)
		end
	end)
	player:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(function()
		if flash ~= nil and flash.travel then
			flash = nil -- angekommen: gleich wieder die Tafel mit JOIN
		end
		wake:Fire()
	end)
	Workspace:GetAttributeChangedSignal(Cfg.activeAttribute):Connect(function()
		wake:Fire()
	end)
	task.spawn(function()
		local ok, first = pcall(function()
			return Net.func("ChristmasBoss", "GetState"):InvokeServer()
		end)
		if ok and type(first) == "table" then
			for key, slot in slots do
				if slot.state.phase == "wait" then
					setState((first.bosses or {})[key])
				end
			end
		end
	end)
	loop()
end

return ChristmasBossController
