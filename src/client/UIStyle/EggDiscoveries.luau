--!strict
-- The Index records every species ever found, including variants and trades.
local Remotes = require(script.Parent.Parent.Controllers.MenuController.Remotes)

local EggDiscoveries = {}
local found: { [string]: boolean } = {}
local started = false
local ready = false

function EggDiscoveries.isFound(dinoId: string): boolean
	return ready and found[dinoId] == true
end

-- The Index shares these rate-limited calls. Retry only the missing step.
local function read(name: string, field: string, valid: (any) -> boolean): any
	local delaySeconds = 2.5
	while true do
		local ok, reply = Remotes.invoke("Lexicon", name)
		if ok and type(reply) == "table" and valid(reply[field]) then
			return reply[field]
		end
		task.wait(delaySeconds)
		delaySeconds = math.min(30, delaySeconds * 2)
	end
end

function EggDiscoveries.start(refresh: () -> ())
	if started then return end
	started = true
	task.defer(function()
		-- Listen before reading the collection. Merge discoveries in either
		-- order so a late snapshot cannot hide a newly hatched dinosaur.
		local function discovered(payload: any)
			if type(payload) ~= "table" or type(payload.entries) ~= "table" then return end
			local changed = false
			for _, added in payload.entries do
				local id = if type(added) == "table" then added.id else nil
				if type(id) == "string" and not found[id] then
					found[id] = true
					changed = true
				end
			end
			if ready and changed then refresh() end
		end
		while true do
			local event = Remotes.event("Lexicon", "NewEntry")
			if event then
				event.OnClientEvent:Connect(discovered)
				break
			end
			task.wait(45) -- Remotes caches missing endpoints for 45 seconds.
		end

		-- 20.12.2026: Drachen stehen nicht im Katalog. Neue kommen mit der Öffnung, bekannte mit GetCollection.
		local Dragons = require(game:GetService("ReplicatedStorage").Shared.Config.Dragons) :: any
		if Dragons.live then
			local result = Remotes.event("Draw", "Result")
			if result then
				result.OnClientEvent:Connect(function(payload: any)
					local entries = {}
					for _, card in (if type(payload) == "table" and type(payload.cards) == "table" then payload.cards else {}) do
						if type(card) == "table" and Dragons.dinoOf(card.dinoId) then
							table.insert(entries, { id = card.dinoId })
						end
					end
					discovered({ entries = entries })
				end)
			end
			task.spawn(function()
				for _, id in read("GetCollection", "dragons", function(value) return type(value) == "table" end) do
					found[id] = true
				end
				refresh()
			end)
		end

		local entries = read("GetCatalog", "entries", function(value)
			return type(value) == "table" and #value > 0
		end)
		local masks = read("GetCollection", "masks", function(value)
			return type(value) == "table" or (typeof(value) == "buffer" and buffer.len(value) >= #entries)
		end)
		for index, entry in entries do
			local mask = if typeof(masks) == "buffer" then buffer.readu8(masks, index - 1)
				else tonumber(masks[index]) or 0
			if mask ~= 0 then found[entry.id] = true end
		end
		ready = true
		refresh()
	end)
end

return EggDiscoveries
