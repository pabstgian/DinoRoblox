--!strict
--[[
	Logic – Zeitplan, Anmeldung, Gruppen, gemeinsames Boss-Leben und Belohnung des Event-Bosses (21.12.2026).
	Kein Zugriff auf Roblox-Dienste: alles kommt über `deps` (siehe ChristmasBossService.dependencies), darum ohne Spieltest
	prüfbar. step() alle 0,25 s aufrufen.

	Gemeinsames Leben: jede Gruppe hat ihren eigenen Kampf. Ihr Boss hat das Leben des GANZEN Bosses (Gruppen-Leben geteilt
	durch ihren Anteil an allen Spielern). Der Schaden jeder Gruppe zählt also anteilig; der Schaden der anderen wird jede
	Sekunde abgezogen. Fällt eine Gruppe aus oder gehen Spieler, zählt der Schaden der übrigen entsprechend mehr.

	22.12.2026: je Boss eine eigene Instanz (Santa und Krampus). Sie kennen sich nur über deps.otherJoining (nie zwei
	Ansagen gleichzeitig) und deps.ready (engaged: niemand ist bei zwei Bossen angemeldet, gesperrt oder im Kampf).
]]
local Logic = {}
Logic.__index = Logic

local MAX_GROUP = 4
local LOCK_SECONDS = 5 -- so lange vor dem Start sind Angemeldete gesperrt (keine neuen Eier, Kämpfe, Händel)
local WAIT_SECONDS = 6 -- so lange wartet der Start höchstens auf offene Eier-Animationen
local ALLY_SECONDS = 1
local FIGHT_LIMIT = 330 -- Config.Battle.maxDurationSeconds (300) + Vorlauf
local OVER_SECONDS = 10

local TEXT = {
	joined = "You're in! {name} is coming.",
	closed = "The battle has already started. Come back for the next one!",
	busy = "You were busy when the battle started. Join the next one!",
	failed = "The battle could not start for you. Join the next one!",
	pending = "Your team is out, but the others fight on! You get your presents when the battle ends.",
}

function Logic.new(deps: any): any
	local self: any = setmetatable({}, Logic)
	self.deps = deps
	self.nextAt = nil :: number?
	self:clear()
	return self
end

function Logic:clear()
	self.phase = "wait"
	self.startsAt = nil
	self.joined = {} -- { Spieler } in Reihenfolge der Anmeldung
	self.locked = {} -- [Spieler] = true
	self.groups = {}
	self.total = 0
	self.left = 1
	self.outcome = nil -- "won" | "lost" | "none"
	self.paid = {}
	self.pending = {} -- [Spieler] = { afk }
	self.overUntil = nil
	self.fightUntil = nil
	self.allyAt = 0
end

--- Nach einem Fehler: Sperren lösen, von vorn warten.
function Logic:reset()
	for player in self.locked do
		pcall(self.deps.unlock, player)
	end
	self:clear()
	pcall(self.deps.changed)
end

function Logic:isJoined(player: any): boolean
	return self.phase == "join" and table.find(self.joined, player) ~= nil
end

--- Angemeldet, gesperrt oder gerade im Kampf bei DIESEM Boss? (Ausgeschiedene zählen nicht mehr.)
function Logic:engaged(player: any): boolean
	if self:isJoined(player) or self.locked[player] then
		return true
	end
	for _, group in self.groups do
		if not group.out and table.find(group.members, player) and not self.paid[player] then
			return true
		end
	end
	return false
end

function Logic:view(): any
	local fighting = 0
	for _, group in self.groups do
		if not group.out then
			fighting += group.players
		end
	end
	return {
		phase = self.phase,
		startsAt = self.startsAt,
		joined = #self.joined,
		fighting = fighting,
		left = math.clamp(self.left, 0, 1),
		won = if self.outcome ~= nil then self.outcome == "won" else nil,
		nobody = self.outcome == "none" or nil,
		nextAt = if self.nextAt ~= nil and self.nextAt < math.huge then self.nextAt else nil,
	}
end

---------------------------------------------------------------------------
-- Anmeldung
---------------------------------------------------------------------------

function Logic:join(player: any): (boolean, string)
	if self.phase ~= "join" then
		return false, TEXT.closed
	end
	local welcome = (string.gsub(TEXT.joined, "{name}", self.deps.boss.name))
	if table.find(self.joined, player) then
		return true, welcome
	end
	local why = self.deps.ready(player)
	if why ~= nil then
		return false, why
	end
	table.insert(self.joined, player)
	return true, welcome
end

function Logic:leave(player: any): boolean
	local index = if self.phase == "join" then table.find(self.joined, player) else nil
	if index == nil then
		return false
	end
	table.remove(self.joined, index)
	if self.locked[player] then
		self.locked[player] = nil
		self.deps.unlock(player)
	end
	return true
end

--- Spieler verlässt den Server (den laufenden Kampf beendet BattleService selbst).
function Logic:removed(player: any)
	if self:leave(player) then
		self.deps.changed()
	end
	self.pending[player] = nil
end

---------------------------------------------------------------------------
-- Gruppen
---------------------------------------------------------------------------

--- Ähnlich starke Spieler zusammen, gleich grosse Gruppen (5 -> 3 + 2).
function Logic.split(players: { any }, strength: (any) -> number): { { any } }
	local list = {}
	for i, player in players do
		local ok, value = pcall(strength, player)
		table.insert(list, { player = player, value = if ok and value == value then value else 0, order = i })
	end
	table.sort(list, function(a, b)
		return if a.value == b.value then a.order < b.order else a.value > b.value
	end)
	local count = math.ceil(#list / MAX_GROUP)
	local groups = {}
	local index = 1
	for g = 1, count do
		local size = math.ceil((#list - index + 1) / (count - g + 1))
		local group = {}
		for _ = 1, size do
			table.insert(group, list[index].player)
			index += 1
		end
		table.insert(groups, group)
	end
	return groups
end

function Logic:launch(now: number)
	local deps = self.deps
	local members = {}
	for _, player in self.joined do
		local away = if deps.away ~= nil then deps.away(player) else nil
		if away ~= nil then
			deps.notice(player, away) -- 22.12.2026: nach dem Anmelden in die andere Welt gereist
		elseif self.locked[player] and not deps.opening(player) then
			table.insert(members, player)
		else
			deps.notice(player, TEXT.busy)
		end
	end
	for player in self.locked do
		deps.unlock(player)
	end
	self.locked = {}
	self.groups = {}
	self.left = 1
	self.total = #members
	self.phase = "fight"
	self.fightUntil = now + FIGHT_LIMIT
	self.allyAt = now
	for _, list in Logic.split(members, deps.strength) do
		local group: any = { out = false, players = 0, planned = #list, id = nil, members = list }
		table.insert(self.groups, group)
		-- Wer den Start verhindert, fliegt aus der Gruppe; die anderen starten trotzdem.
		while #list > 0 do
			local id, culprit = deps.start(table.clone(list), group.planned / self.total, function(player: any, info: any): any
				return self:settle(group, player, info)
			end)
			if id ~= nil then
				group.id = id
				group.players = #list
				break
			end
			local index = if culprit ~= nil then table.find(list, culprit) else nil
			if index == nil then
				for _, player in list do
					deps.notice(player, TEXT.failed)
				end
				break
			end
			deps.notice(culprit, TEXT.failed)
			table.remove(list, index)
		end
		if group.id == nil then
			group.out = true
		end
	end
	if self:running() == 0 then
		self.outcome = "none"
	end
	deps.changed()
end

function Logic:running(): number
	local count = 0
	for _, group in self.groups do
		if not group.out then
			count += 1
		end
	end
	return count
end

---------------------------------------------------------------------------
-- Belohnung (genau einmal je Spieler und Boss)
---------------------------------------------------------------------------

function Logic:pay(player: any, afk: boolean): number
	if self.paid[player] then
		return 0
	end
	self.paid[player] = true -- zuerst merken: nie doppelt, auch bei einem Fehler
	local boss = self.deps.boss
	-- Angemeldet, aber nie getippt oder kein Schaden: nur der Trostpreis
	local amount = if self.outcome == "won" and not afk then boss.rewardPresents else boss.losePresents
	return if self.deps.pay(player, amount) then amount else 0
end

--- BattleService: der Kampf ist für diesen Spieler zu Ende. Rückgabe = Zusatz für die Ergebnis-Anzeige.
function Logic:settle(group: any, player: any, info: any): any
	if info.won then
		self.left = 0
		self.outcome = "won"
	end
	if info.forfeited then
		self.paid[player] = true -- aufgegeben oder gegangen: keine Geschenke
		return { presents = 0, bossDown = info.won == true }
	end
	group.out = true
	if self.outcome == nil and self:running() == 0 then
		self.outcome = "lost"
	end
	if self.outcome == nil then
		self.pending[player] = { afk = info.afk == true }
		return { presents = 0, pending = true, message = TEXT.pending }
	end
	return { presents = self:pay(player, info.afk == true), bossDown = self.outcome == "won" }
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------

function Logic:fight(now: number)
	local deps = self.deps
	local active, dealt = 0, 0
	local states = {}
	for _, group in self.groups do
		if not group.out then
			local state = deps.state(group.id)
			if state == nil or state.players == 0 then
				group.out = true
			else
				states[group] = state
				group.players = state.players
				active += state.players
				dealt += math.max(0, (group.hp or state.maxHp) - state.hp) / state.maxHp
				group.hp = state.hp
			end
		end
	end
	if self.outcome == nil then
		if active == 0 then
			self.outcome = "lost"
		else
			self.left -= dealt * math.max(1, self.total / active)
			if self.left <= 0 then
				self.outcome = "won"
			end
		end
	end
	if self.outcome == nil and now >= self.allyAt then
		self.allyAt = now + ALLY_SECONDS
		for group, state in states do
			local extra = math.floor(state.hp - math.max(1, math.ceil(self.left * state.maxHp)))
			if extra >= 1 then
				deps.hurt(group.id, extra)
				group.hp = state.hp - extra
			end
		end
		deps.changed()
	end
	if self.outcome == "won" then
		self.left = 0
		for group in states do
			deps.hurt(group.id, math.huge) -- beendet den Kampf als Sieg (settle bezahlt)
		end
	end
	if self.outcome ~= nil or now >= self.fightUntil then
		if self:running() > 0 and now < self.fightUntil then
			return -- eine Gruppe rechnet noch ab
		end
		self.outcome = self.outcome or "lost"
		local waiting = self.pending
		self.pending = {}
		for player, info in waiting do
			deps.result(player, self.outcome == "won", self:pay(player, info.afk))
		end
		self.phase = "over"
		self.overUntil = now + OVER_SECONDS
		deps.changed()
	end
end

--- Nur Admin-Panel: Anmeldung sofort öffnen, der Kampf beginnt nach `seconds`. false = läuft schon oder Event aus.
function Logic:force(seconds: number): boolean
	if self.phase ~= "wait" or not self.deps.active() then
		return false
	end
	local now = self.deps.now()
	self.phase = "join"
	self.startsAt = now + seconds
	-- Im eigenen Takt bleiben (halber Abstand zum anderen Boss), aber nicht gleich danach noch einer
	local every = self.deps.boss.intervalSeconds
	local nextAt = self.nextAt or now + every
	while nextAt < now + every / 2 do
		nextAt += every
	end
	self.nextAt = nextAt
	self.deps.changed()
	return true
end

function Logic:step()
	local deps = self.deps
	local boss = deps.boss
	local now = deps.now()
	local active = deps.active()
	if self.phase == "fight" then
		self:fight(now) -- läuft auch nach dem Event-Ende fertig
		return
	elseif self.phase == "over" then
		if now >= self.overUntil then
			self:clear()
			deps.changed()
		end
		return
	end
	if not active then
		if self.phase == "join" or self.nextAt ~= nil then
			self.nextAt = nil
			self:reset()
		end
		return
	end
	if self.phase == "wait" then
		if self.nextAt == nil then
			self.nextAt = now + boss.firstDelaySeconds
			deps.changed()
		elseif now >= self.nextAt then
			-- Kein Boss mehr, der erst nach dem Event-Ende fertig wäre (dann gäbe es keine Geschenke).
			if now + boss.joinSeconds + WAIT_SECONDS + FIGHT_LIMIT > deps.endsAt then
				self.nextAt = math.huge
			elseif deps.playerCount() == 0 then
				return
			elseif deps.otherJoining ~= nil and deps.otherJoining() then
				self.nextAt += boss.intervalSeconds -- nie zwei Ansagen gleichzeitig (nur nach dem Admin-Test möglich)
			else
				self.phase = "join"
				self.startsAt = now + boss.joinSeconds
				self.nextAt = now + boss.intervalSeconds
			end
			deps.changed()
		end
		return
	end
	-- Anmeldung läuft
	if now < self.startsAt - LOCK_SECONDS then
		return
	end
	local waiting = false
	for _, player in self.joined do
		if not self.locked[player] then
			if deps.busy(player) then
				waiting = true
				continue
			end
			self.locked[player] = true
			deps.lock(player)
		end
		if deps.opening(player) then
			waiting = true
		end
	end
	if now >= self.startsAt and (not waiting or now >= self.startsAt + WAIT_SECONDS) then
		self:launch(now)
	end
end

return Logic
