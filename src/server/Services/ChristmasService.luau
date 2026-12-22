--!strict
--[[
	ChristmasService – Konto, Shop und tägliches Geschenk des Weihnachts-Events (21.12.2026). Werte: Config/Christmas.
	Andere Teile (fallende Geschenke, Boss, Codes) rufen nur die öffentlichen Funktionen auf.

	Öffentlich (mit Punkt, wartet nie ausser openEggs):
	    ChristmasService.isActive(): boolean
	    ChristmasService.addPresents(player, amount, reason?) -> (ok, Guthaben)      nur solange das Event läuft
	    ChristmasService.getPresents(player): number
	    ChristmasService.owns(player, id): boolean                                    gekauftes Ding aus Config.shop
	    ChristmasService.addEggs(player, count, world?) -> boolean                    Eier in die Warteschlange, gehen von selbst auf
	        world = "dino" | "dragon"; fehlt sie, gilt die Welt, in der der Spieler gerade ist

	Zwei Eier (22.12.2026, Wunsch des Nutzers): jede Welt hat ihr eigenes (Cfg.eggFor). Die Warteschlange merkt sich je Ei die
	Welt: extra.Christmas.eggs = Dino-Eier (auch alle alten), eggsDragon = Drachen-Eier. Die Welt bestimmt nur der Server.

	Remotes (System "Christmas"): Func GetState() -> State | Func Buy(id) -> { ok, message, state }
	    Func ClaimDaily() -> { ok, message, reward?, state } | Event State(state)
	State = { active, endsAt, presents, owned = { [id] = true }, eggs, eggsDragon, world,
	    daily = { ready, index (1..7 = nächstes), nextAt } }
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg: any = require(Shared:WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript)
local Rides: any = require(Shared:WaitForChild("Config"):WaitForChild("ChristmasRides") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local Data: any = require((script.Parent :: Instance).Parent:WaitForChild("Data") :: ModuleScript)

local DAY = 86400
local MAX_PRESENTS = 1e7
local ChristmasService = {}
local remotes: { [string]: any } = {}
local opening: { [Player]: boolean } = {}
--- Feld der Warteschlange im Spielstand je Welt
local EGG_FIELDS: { [string]: string } = { dino = "eggs", dragon = "eggsDragon" }

local function service(name: string): any
	local module = (script.Parent :: Instance):FindFirstChild(name)
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

--- Eintrag im Spielstand (nur innerhalb von Data.update anlegen).
local function record(profile: any): any
	local r = profile.extra.Christmas
	if type(r) ~= "table" then
		r = {}
		profile.extra.Christmas = r
	end
	r.year = Cfg.year
	r.presents = math.clamp(math.floor(tonumber(r.presents) or 0), 0, MAX_PRESENTS)
	r.total = math.max(math.floor(tonumber(r.total) or 0), 0)
	for _, field in EGG_FIELDS do
		r[field] = math.max(math.floor(tonumber(r[field]) or 0), 0)
	end
	for _, key in { "owned", "daily" } do
		if type(r[key]) ~= "table" then
			r[key] = {}
		end
	end
	return r
end

local function peek(player: Player): any
	local profile = Data.getProfile(player)
	local r = profile and type(profile.extra) == "table" and profile.extra.Christmas
	return if type(r) == "table" then r else {}
end

function ChristmasService.isActive(): boolean
	return Cfg.isActive()
end

function ChristmasService.getPresents(player: Player): number
	return math.max(math.floor(tonumber(peek(player).presents) or 0), 0)
end

function ChristmasService.owns(player: Player, id: string): boolean
	local owned = peek(player).owned
	return type(owned) == "table" and owned[id] == true
end

local function buildState(player: Player): any
	local r = peek(player)
	local daily = if type(r.daily) == "table" then r.daily else {}
	local today = math.floor(os.time() / DAY)
	return {
		active = Cfg.isActive(),
		endsAt = Cfg.endAt,
		presents = ChristmasService.getPresents(player),
		owned = if type(r.owned) == "table" then r.owned else {},
		eggs = tonumber(r.eggs) or 0,
		eggsDragon = tonumber(r.eggsDragon) or 0,
		world = Rides.worldOf(player),
		daily = {
			ready = Cfg.isActive() and daily.day ~= today,
			index = (tonumber(daily.count) or 0) % #Cfg.daily + 1,
			nextAt = (today + 1) * DAY,
		},
	}
end

local function push(player: Player)
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute(Cfg.presentsAttribute, ChristmasService.getPresents(player))
	for _, item in Cfg.shop do
		if item.once then
			player:SetAttribute(Cfg.ownedPrefix .. item.id, if ChristmasService.owns(player, item.id) then true else nil)
		end
	end
	if remotes.State then
		remotes.State:FireClient(player, buildState(player))
	end
end

function ChristmasService.addPresents(player: Player, amount: number, _reason: string?): (boolean, number)
	if not Cfg.isActive() or type(amount) ~= "number" or amount ~= amount or amount < 1 then
		return false, ChristmasService.getPresents(player)
	end
	local n = math.floor(amount)
	local ok = Data.update(player, function(profile: any)
		local r = record(profile)
		r.presents = math.min(r.presents + n, MAX_PRESENTS)
		r.total += n
	end)
	push(player)
	return ok, ChristmasService.getPresents(player)
end

--- Welt des nächsten offenen Eis: zuerst die, in der der Spieler gerade ist. nil = keine offenen Eier.
local function nextEgg(player: Player): string?
	local here = Rides.worldOf(player)
	for _, world in { here, if here == "dragon" then "dino" else "dragon" } do
		if (tonumber(peek(player)[EGG_FIELDS[world]]) or 0) > 0 then
			return world
		end
	end
	return nil
end

--- Offene Eier nacheinander öffnen. Bei vollem Inventar bleiben sie gespeichert.
local function openEggs(player: Player): string?
	if opening[player] then
		return nil
	end
	opening[player] = true
	local code: string? = nil
	while player.Parent == Players do
		local world = nextEgg(player)
		if world == nil then
			break
		end
		local field = EGG_FIELDS[world]
		local draw = service("DrawService")
		if draw == nil or type(draw.grantChristmasEggs) ~= "function" then
			code = "eggNotReady"
			break
		end
		-- zuerst abziehen (nie doppelt), bei Fehler zurückgeben
		local taken, had = Data.update(player, function(profile: any)
			local r = record(profile)
			if r[field] < 1 then
				return false
			end
			r[field] -= 1
			return true
		end)
		if not (taken and had) then
			break
		end
		local called, ok, why = pcall(draw.grantChristmasEggs, player, 1, world)
		if not (called and ok == true) then
			Data.update(player, function(profile: any)
				record(profile)[field] += 1
			end)
			code = if called and why == "inventoryFull" then "inventoryFull" else "failed"
			if not called then
				warn(`[Christmas] Ei für {player.Name}: {ok}`)
			end
			break
		end
		task.wait(0.5)
	end
	opening[player] = nil
	push(player)
	return code
end

function ChristmasService.addEggs(player: Player, count: number, world: string?): boolean
	local field = EGG_FIELDS[world or Rides.worldOf(player)] or "eggs"
	local n = math.clamp(math.floor(tonumber(count) or 0), 0, 50)
	if n < 1 then
		return false
	end
	local ok = Data.update(player, function(profile: any)
		record(profile)[field] += n
	end)
	if ok then
		task.defer(openEggs, player)
	end
	return ok
end

--- Robux-Kauf (MonetizationService): Ding dauerhaft geben. Wartet nie. true = gespeichert (auch wenn schon im Besitz).
function ChristmasService.grantItem(player: Player, id: string): boolean
	local item = Cfg.shopById[id]
	if item == nil or not item.once then
		return false
	end
	local ok = Data.update(player, function(profile: any)
		record(profile).owned[id] = true
	end)
	if ok then
		task.defer(push, player)
	end
	return ok
end

local function eggReady(world: string): boolean
	local draw = service("DrawService")
	if draw == nil or type(draw.grantChristmasEggs) ~= "function" then
		return false
	end
	if type(draw.christmasEggReady) == "function" then
		local ok, ready = pcall(draw.christmasEggReady, world)
		return ok and ready == true
	end
	return true
end

local function reply(player: Player, ok: boolean, message: string, extra: { [string]: any }?): any
	local out: { [string]: any } = { ok = ok, message = message, state = buildState(player) }
	for key, value in extra or {} do
		out[key] = value
	end
	return out
end

--- Belohnungs-Liste (PlaytimeService). Nur nach dem Bezahlen/Merken aufrufen.
--- Zweite Rückgabe: Texte mit den genauen Mengen ("+7,500 coins", "+5,000 Fossils"), nil bei Fehler.
local function grantList(player: Player, list: any, label: string): (boolean, { string }?)
	if list == nil or #list == 0 then
		return true, {}
	end
	local playtime = service("PlaytimeService")
	if playtime == nil then
		return false
	end
	local called, ok, messages = pcall(playtime.grantRewards, player, list, label, true)
	if not (called and ok == true) then
		return false, nil
	end
	return true, if type(messages) == "table" then messages else {}
end

local function buy(player: Player, id: any): any
	local T = Cfg.texts
	local item = if type(id) == "string" then Cfg.shopById[id] else nil
	local world = Rides.worldOf(player) -- 22.12.2026: das Ei der Welt, in der er gerade steht
	if item == nil or item.kind == "robux" then -- robux: Kauf nur über MonetizationService
		return reply(player, false, T.failed)
	elseif not Cfg.isActive() then
		return reply(player, false, T.notActive)
	elseif not Data.isLoaded(player) then
		return reply(player, false, T.wait)
	elseif item.once and ChristmasService.owns(player, item.id) then
		return reply(player, false, T.owned)
	elseif type(item.price) ~= "number" then -- nur für Robux
		return reply(player, false, T.failed)
	elseif item.kind == "egg" then
		if not eggReady(world) then
			return reply(player, false, T.eggNotReady)
		elseif Data.getFreeSlots(player) < 1 then
			return reply(player, false, T.inventoryFull)
		end
	end
	-- bezahlen und Besitz in EINEM Schritt
	local missing = 0
	local ok, paid = Data.update(player, function(profile: any)
		local r = record(profile)
		if item.once and r.owned[item.id] == true then
			return false
		end
		if r.presents < item.price then
			missing = item.price - r.presents
			return false
		end
		r.presents -= item.price
		if item.once then
			r.owned[item.id] = true
		end
		if item.kind == "egg" then
			r[EGG_FIELDS[world]] += 1
		elseif item.kind == "frame" then
			local shop = profile.extra.Shop
			if type(shop) ~= "table" then
				shop = {}
				profile.extra.Shop = shop
			end
			if type(shop.frames) ~= "table" then
				shop.frames = {}
			end
			shop.frames[item.frame] = true
		end
		return true
	end)
	if not (ok and paid) then
		push(player)
		return reply(player, false, if missing > 0 then (string.gsub(T.notEnough, "{missing}", tostring(missing))) else T.failed)
	end
	if item.kind == "rewards" and not grantList(player, item.rewards, item.name) then
		Data.update(player, function(profile: any)
			record(profile).presents += item.price
		end)
		push(player)
		return reply(player, false, T.failed)
	elseif item.kind == "egg" then
		task.defer(openEggs, player)
	elseif item.kind == "frame" then
		local monetization = service("MonetizationService")
		if monetization and type(monetization.chooseFrame) == "function" then
			pcall(monetization.chooseFrame, player, item.frame)
		end
	end
	push(player)
	return reply(player, true, (string.gsub(T.bought, "{name}", if item.kind == "egg" then Cfg.eggFor(world).displayName else item.name)))
end

local function claimDaily(player: Player): any
	local T = Cfg.texts
	if not Cfg.isActive() then
		return reply(player, false, T.notActive)
	elseif not Data.isLoaded(player) then
		return reply(player, false, T.wait)
	end
	local today = math.floor(os.time() / DAY)
	local reward: any = nil
	local index = 1
	local world = Rides.worldOf(player) -- 22.12.2026: Eier der Welt, in der er abholt
	local ok, claimed = Data.update(player, function(profile: any)
		local r = record(profile)
		if r.daily.day == today then
			return false
		end
		local count = math.max(math.floor(tonumber(r.daily.count) or 0), 0)
		index = count % #Cfg.daily + 1
		reward = Cfg.daily[index]
		r.daily.day = today
		r.daily.count = count + 1
		r.presents = math.min(r.presents + (reward.presents or 0), MAX_PRESENTS)
		r.total += reward.presents or 0
		r[EGG_FIELDS[world]] += reward.eggs or 0
		return true
	end)
	if not (ok and claimed) then
		return reply(player, false, T.dailyDone)
	end
	local granted, messages = grantList(player, reward.rewards, "Daily gift")
	if not granted then
		warn(`[Christmas] Tages-Geschenk {index} für {player.Name}: Zusatz nicht vergeben`)
	end
	-- 21.12.2026 (Wunsch des Nutzers): zuerst das Belohnungs-Fenster mit den genauen Mengen, das Ei öffnet sich erst beim
	-- Klick darauf (Remote OpenEggs). Kommt der Klick nie, öffnet der Server nach einer Minute selbst.
	local eggs = reward.eggs or 0
	local texts: { string } = {}
	if (reward.presents or 0) > 0 then
		table.insert(texts, `+{reward.presents} Presents`)
	end
	for _, message in messages or {} do
		table.insert(texts, message)
	end
	if eggs > 0 then
		table.insert(texts, `{eggs}x {Cfg.eggFor(world).displayName}{if eggs > 1 then "s" else ""}`)
		task.delay(60, openEggs, player)
	end
	push(player)
	return reply(player, true, reward.text, {
		reward = { index = index, text = reward.text, texts = texts, eggs = eggs, world = world, big = reward.big == true },
	})
end

--- Offene Weihnachts-Eier jetzt öffnen (Knopf "Open egg!" im Belohnungs-Fenster).
local function openPending(player: Player): any
	task.spawn(openEggs, player)
	return { ok = true }
end

local function handler(name: string, perSecond: number, fn: (Player, ...any) -> any)
	return function(player: Player, ...: any)
		if not Net.rateLimit(player, "Christmas." .. name, perSecond) then
			return reply(player, false, Cfg.texts.wait)
		end
		local ok, result = pcall(fn, player, ...)
		if ok then
			return result
		end
		warn(`[Christmas] {name} für {player.Name}: {result}`)
		return reply(player, false, Cfg.texts.failed)
	end
end

--- Nur Admin-Panel: true/false = Event auf diesem Server erzwingen, nil = nach Zeitplan.
local override: boolean? = nil

local function updateActive()
	local on = Cfg.scheduled()
	if override ~= nil then
		on = override
	end
	Workspace:SetAttribute(Cfg.activeAttribute, on)
end

function ChristmasService.setTestActive(on: boolean?)
	override = on
	updateActive()
	for _, player in Players:GetPlayers() do
		push(player)
	end
end

--- Nur Admin-Panel: Tagesgeschenk wieder bereit (nächster Tag) oder alles vom Event löschen (Dinos bleiben).
function ChristmasService.testReset(player: Player, everything: boolean): boolean
	local ok = Data.update(player, function(profile: any)
		if everything then
			profile.extra.Christmas = nil
			local shop = profile.extra.Shop
			if type(shop) == "table" and type(shop.frames) == "table" then
				shop.frames.Christmas = nil
			end
		else
			record(profile).daily.day = nil
		end
	end)
	push(player)
	return ok
end

function ChristmasService:Init()
	updateActive()
	remotes.State = Net.event("Christmas", "State")
	remotes.GetState = Net.func("Christmas", "GetState")
	remotes.Buy = Net.func("Christmas", "Buy")
	remotes.ClaimDaily = Net.func("Christmas", "ClaimDaily")
	remotes.GetState.OnServerInvoke = handler("GetState", 2, buildState)
	remotes.Buy.OnServerInvoke = handler("Buy", 3, buy)
	remotes.ClaimDaily.OnServerInvoke = handler("ClaimDaily", 1, claimDaily)
	remotes.OpenEggs = Net.func("Christmas", "OpenEggs")
	remotes.OpenEggs.OnServerInvoke = handler("OpenEggs", 1, openPending)
end

function ChristmasService:Start()
	local function added(player: Player)
		if Data.waitForProfile(player, 180) ~= nil then
			push(player)
			if nextEgg(player) ~= nil then
				task.delay(8, openEggs, player)
			end
		end
	end
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(function(player: Player)
		opening[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	while true do
		task.wait(15)
		local before = Cfg.isActive()
		updateActive()
		if before ~= Cfg.isActive() then
			for _, player in Players:GetPlayers() do
				push(player)
			end
		end
	end
end

return ChristmasService
