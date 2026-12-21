--!strict
-- Server-only. DevConsoleService authorizes the caller and supplies the Player.
-- Only dinosaur stand eggs are eligible. Pass, product and dragon shells are separate.
local Eggs = require(game:GetService("ReplicatedStorage").Shared.Config.Eggs) :: any
local Data = require(script.Parent.Data) :: any
local ConsoleEggs = {}

local function standEgg(egg: any): boolean
	return egg ~= nil and (egg.kind == "Coins" or egg.kind == "Fossils" or egg.kind == "Special")
end

function ConsoleEggs.catalog(player: Player): { any }
	local rows = {}
	local profile = Data.getProfile(player)
	if not profile then
		return rows
	end
	for _, egg in Eggs.list do
		if standEgg(egg) then
			table.insert(rows, {
				id = egg.id,
				name = egg.displayName,
				age = egg.age,
				kind = egg.kind,
				slot = egg.slot,
				unlocked = Eggs.isUnlockedIn(profile.ageProgress, egg.id),
			})
		end
	end
	return rows
end

local messages: { [string]: string } = {
	invalidEgg = "Dieses Ei ist gerade nicht verfügbar.",
	left = "Dein Spielstand ist nicht verfügbar.",
	notLoaded = "Dein Spielstand wird noch geladen.",
	busy = "Beende zuerst den Kampf, Handel oder das Öffnen.",
}

function ConsoleEggs.open(player: Player, key: any, amount: any): { ok: boolean, message: string }
	local egg = if type(key) == "string" then Eggs.get(key) else nil
	if not standEgg(egg) then
		return { ok = false, message = "Wähle ein Dino-Ei aus." }
	end
	if amount ~= 1 and amount ~= 3 then
		return { ok = false, message = "Wähle 1 oder 3 Eier." }
	end
	if not Data.isLoaded(player) then
		return { ok = false, message = messages.notLoaded }
	end
	-- The draw service rechecks capacity after its asynchronous pass lookups.
	local full = if amount == 1 then "Du brauchst 1 freien Platz." else "Du brauchst 3 freie Plätze."
	if Data.getFreeSlots(player) < amount then
		return { ok = false, message = full }
	end

	local draw = require(script.Parent.Services.DrawService) :: any
	local ran, ok, code = pcall(draw.grantConsoleEgg, player, key, amount)
	if not ran then
		warn(`[ConsoleEggs] {key} für {player.UserId}: {ok}`)
		return { ok = false, message = "Fehler beim Öffnen. Prüfe dein Inventar." }
	end
	if not ok then
		if code == "inventoryFull" or code == "packFull" then
			return { ok = false, message = full }
		end
		return { ok = false, message = messages[code] or "Öffnen fehlgeschlagen." }
	end
	return { ok = true, message = `{amount}× {egg.displayName} geöffnet.` }
end

return ConsoleEggs
