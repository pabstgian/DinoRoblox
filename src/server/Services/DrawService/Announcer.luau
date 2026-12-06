--!strict
--[[
	Announcer.luau – Server-Ansagen bei seltenen Zügen (Teil von DrawService, Agent 15).

	- Ab Seltenheiten mit Rarities.serverAnnouncement = true (Standard: Legendär, Mythisch, Secret).
	- Secret: SOFORT an alle (Sonder-Flags secret/stopMusic/rainbowBeam), ohne Warteschlange.
	- Alle anderen: Warteschlange, höchstens eine Ansage pro Draw.announcements.minIntervalSeconds.
	  Seltenere zuerst, bei gleicher Seltenheit die ältere zuerst.
	- Stauen sich Ansagen (ab bundleThreshold oder über maxQueue), werden alle wartenden
	  Legendären zu EINER Ansage gebündelt ("5 LEGENDÄRE Züge: Anna (T-Rex), …").
	  Mythische werden nie gebündelt.

	Remote: Draw.Announcement (Server -> alle Clients), Felder siehe docs/systeme/Draw.md.
]]

local Players = game:GetService("Players")

local Announcer = {}

type Entry = { [string]: any }

local remote: RemoteEvent? = nil
local queue: { Entry } = {}
local lastSentAt = -math.huge
local running = false

local Rarities: any = nil
local Draw: any = nil

local function fill(template: string, values: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = values[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

local function send(entry: Entry)
	lastSentAt = os.clock()
	if remote then
		remote:FireAllClients(entry)
	end
end

--- Bündelt alle wartenden Einträge einer Seltenheit (einzelne und schon gebündelte) zu einem.
local function bundle(rarityId: string)
	local settings = Draw.announcements
	local rest: { Entry } = {}
	local people: { Entry } = {}
	local count = 0
	local template: Entry? = nil
	for _, entry in queue do
		if entry.rarity == rarityId then
			template = template or entry
			if entry.kind == "bundle" then
				count += entry.count
				for _, person in entry.entries do
					table.insert(people, person)
				end
			else
				count += 1
				table.insert(people, {
					userId = entry.userId,
					displayName = entry.displayName,
					dinoId = entry.dinoId,
					dinoName = entry.dinoName,
					variant = entry.variant,
				})
			end
		else
			table.insert(rest, entry)
		end
	end
	if template == nil or count < 2 then
		return
	end

	local names: { string } = {}
	local maxNames = math.max(settings.bundleMaxNames or 4, 1)
	for index = 1, math.min(#people, maxNames) do
		local person = people[index]
		table.insert(names, `{person.displayName} ({person.dinoName})`)
	end
	local namesText = table.concat(names, ", ")
	if count > #names then
		namesText ..= fill(settings.bundleMoreTemplate or " und {count} weitere", { count = count - #names })
	end
	local plural = (settings.pluralNames and settings.pluralNames[rarityId]) or template.rarityAnnounceName

	-- höchstens 10 Personen mitschicken (Anzeige), Zähler bleibt exakt
	local shortList: { Entry } = {}
	for index = 1, math.min(#people, 10) do
		shortList[index] = people[index]
	end

	table.insert(rest, {
		kind = "bundle",
		text = fill(settings.bundleTemplate, { count = count, rarity = plural, names = namesText }),
		rarity = rarityId,
		rarityName = template.rarityName,
		rarityAnnounceName = template.rarityAnnounceName,
		rarityOrder = template.rarityOrder,
		color = template.color,
		count = count,
		entries = shortList,
		secret = false,
		stopMusic = false,
		rainbowBeam = false,
		displaySeconds = settings.displaySeconds,
		queuedAt = template.queuedAt,
	})
	queue = rest
end

local function popNext(): Entry?
	if #queue == 0 then
		return nil
	end
	local best = 1
	for index = 2, #queue do
		if queue[index].rarityOrder > queue[best].rarityOrder then
			best = index
		end
	end
	return table.remove(queue, best)
end

local function step()
	local settings = Draw.announcements
	if #queue == 0 then
		return
	end
	if os.clock() - lastSentAt < settings.minIntervalSeconds then
		return
	end
	if #queue >= settings.bundleThreshold then
		bundle("Legendary")
	end
	local entry = popNext()
	if entry then
		send(entry)
	end
end

--- Startet die Warteschlange. Einmal aus DrawService:Start() aufrufen.
function Announcer.start(announcementRemote: RemoteEvent, rarities: any, drawConfig: any)
	remote = announcementRemote
	Rarities = rarities
	Draw = drawConfig
	if running then
		return
	end
	running = true
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(step)
			if not ok then
				warn(`[DrawService] Ansage-Warteschlange: {err}`)
			end
		end
	end)
end

--[[
	Meldet einen Zug. card = Kartendaten aus dem Zieh-Ergebnis (dinoId, name, rarity, variant,
	variantName). Macht nichts, wenn die Seltenheit keine Ansage hat.
]]
function Announcer.announce(player: Player, card: { [string]: any })
	if Rarities == nil or Draw == nil then
		return
	end
	local rarityDef = Rarities.get(card.rarity)
	if rarityDef == nil or not rarityDef.serverAnnouncement then
		return
	end
	local isSecret = card.rarity == "Secret"
	local dinoText = card.name
	if card.variant ~= nil and card.variant ~= "None" then
		dinoText = `{card.variantName}-{card.name}`
	end
	local displayName = if player.Parent == Players then player.DisplayName else player.Name

	local entry: Entry = {
		kind = "single",
		text = fill(Rarities.announceTemplate, {
			player = displayName,
			rarity = rarityDef.announceName,
			dino = dinoText,
		}),
		userId = player.UserId,
		playerName = player.Name,
		displayName = displayName,
		dinoId = card.dinoId,
		dinoName = card.name,
		rarity = card.rarity,
		rarityName = rarityDef.displayName,
		rarityAnnounceName = rarityDef.announceName,
		rarityOrder = rarityDef.order,
		color = rarityDef.color,
		variant = card.variant,
		variantName = card.variantName,
		secret = isSecret,
		-- Secret: ganzer Server sieht einen Regenbogenstrahl, die Musik stoppt
		stopMusic = isSecret,
		rainbowBeam = isSecret,
		displaySeconds = Draw.announcements.displaySeconds,
		queuedAt = os.clock(),
	}

	if isSecret then
		send(entry)
		return
	end

	table.insert(queue, entry)
	if #queue > Draw.announcements.maxQueue then
		bundle("Legendary")
	end
	-- Nur Mythische und trotzdem zu viele: älteste Legendäre/gebündelte zuerst bleiben,
	-- Mythische werden nie verworfen (sehr selten). Harte Grenze gegen Speicherwachstum:
	while #queue > Draw.announcements.maxQueue * 4 do
		table.remove(queue, 1)
	end
end

--- Anzahl wartender Ansagen (für Tests/Debug).
function Announcer.getQueueLength(): number
	return #queue
end

return Announcer
