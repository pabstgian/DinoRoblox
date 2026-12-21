--!strict
--[[
	ParkThemes.luau – die drei Parks (21.12.2026, Wunsch des Nutzers): Dino-Park, Drachen-Park, Unterwasser-Park.

	Gleiche Funktionen, gleicher Grundriss und gleiche Regeln (Config/Park, Config/ParkTycoon), eigener Stil. Jeder Park hat
	seinen eigenen Ausbau und seine eigenen ausgestellten Tiere.

	Nummern der Parzellen: 1..40 Dino, 41..80 Drachen, 81..120 Unterwasser. Aus der Nummer folgt der Park (ParkThemes.of) und
	der Platz in der Welt (Config/Park getPlotCFrame). Im Spielstand (profile.park.placements) stehen die Plätze je Park mit
	eigenem Anfangsbuchstaben (`prefix`: "p1", "d1", "o1"); übers Netz und beim Client heissen sie immer "p1".."p60".
]]

local Dragons = require(script.Parent.Dragons) :: any
local SeaRelease = require(script.Parent.SeaRelease) :: any

local rgb = Color3.fromRGB

local ParkThemes = {}

--- Parzellen je Park (gleich viele wie Config/Park world.maxPlots).
ParkThemes.perTheme = 40
ParkThemes.order = { "dino", "dragon", "ocean" }

export type Theme = {
	id: string,
	--- Anfangsbuchstabe der Plätze im Spielstand und Name in profile.extra für den Ausbau.
	prefix: string,
	extraKey: string,
	name: string,
	--- Mitte der ersten Parzelle (Y durch 4 teilbar: Terrain-Raster).
	origin: Vector3?,
	--- Währung des Ausbaus: Preis × priceFactor in Coins bzw. Dragon Scales.
	currency: string,
	priceFactor: number,
	--- "all" = für alle offen, "timeMachine" = sobald die Drachenwelt offen ist, "sea" = mit der Unterwasserwelt
	--- (Schalter Config/SeaRelease: bis dahin nur im Studio, im echten Spiel ist nichts davon zu sehen).
	access: string,
	lockedText: string,
	color: Color3,
	dark: Color3,
	--- Namen der Stufen und Kauf-Schilder (leer = wie Dino-Park).
	titles: { [string]: string },
	stages: { [string]: { string } },
}

ParkThemes.themes = {
	dino = {
		id = "dino", prefix = "p", extraKey = "ParkTycoon", name = "Dino Park", origin = nil,
		currency = "coins", priceFactor = 1, access = "all", lockedText = "",
		color = rgb(110, 214, 82), dark = rgb(46, 120, 40), titles = {}, stages = {},
	},
	dragon = {
		id = "dragon", prefix = "d", extraKey = "ParkTycoonDragon", name = "Dragon Park", origin = Vector3.new(6000, 600, 9000),
		-- gleiche Preise wie im Dino-Park, umgerechnet wie alles in der Drachenwelt (Config/Dragons coinFactor)
		currency = "scales", priceFactor = 50000, access = "timeMachine", lockedText = "Unlock the Time Machine first",
		color = rgb(255, 184, 48), dark = rgb(168, 34, 34),
		titles = { area = "EXPAND ISLAND", fence = "ENCLOSURE", water = "DRAGON SPRING", ice = "FROST PEAK", rock = "CRYSTAL GARDEN" },
		stages = {
			area = { "Small Island", "Cloud Meadow", "Bamboo Grove", "Blossom Valley", "Temple Land", "Great Sky Land", "Dragon Realm" },
			fence = { "Dragon Claws", "Jade Railing", "Temple Wall", "Storm Wall", "Dragon Fortress" },
			water = { "Little Spring", "Lotus Pond", "Lake with Pier", "Dragon Falls", "Spring Paradise" },
			ice = { "Snowfield", "Frozen Lake", "Ice Cave", "Ice Towers", "Ice Palace" },
			rock = { "Crystal Rocks", "Crystal Garden", "Glowing Crystals", "Crystal Arches" },
		},
	},
	ocean = {
		id = "ocean", prefix = "o", extraKey = "ParkTycoonOcean", name = "Ocean Park", origin = Vector3.new(6000, 0, -9000),
		currency = "coins", priceFactor = 1, access = "sea", lockedText = "Coming with the underwater world",
		color = rgb(60, 204, 224), dark = rgb(18, 82, 140),
		titles = { area = "EXPAND REEF", fence = "ENCLOSURE", water = "CORAL VOLCANO", ice = "DEEP SEA CORNER", rock = "SUNKEN CITY" },
		stages = {
			area = { "Small Reef", "Seagrass Meadow", "Kelp Forest", "Coral Valley", "Wide Reef", "Great Barrier", "Ocean Realm" },
			fence = { "Shell Posts", "Coral Fence", "Ruin Wall", "Electric Eels", "Shell Fortress" },
			water = { "Bubble Spring", "Anemone Spring", "Lava Pool", "Coral Volcano", "Volcano Paradise" },
			ice = { "Glow Sand", "Glow Lake", "Deep Sea Cave", "Glow Forest", "Angler Cave" },
			rock = { "Reef Rocks", "Old Pillars", "Treasure Crystals", "Sunken Temple" },
		},
	},
} :: { [string]: Theme }

--- Park-Art zu einer Parzellen-Nummer.
function ParkThemes.of(plotIndex: number): string
	return ParkThemes.order[math.floor((plotIndex - 1) / ParkThemes.perTheme) + 1] or "dino"
end

function ParkThemes.get(plotIndex: number): Theme
	return ParkThemes.themes[ParkThemes.of(plotIndex)]
end

--- Nummern der Parzellen eines Parks: erste, letzte.
function ParkThemes.range(id: string): (number, number)
	local at = table.find(ParkThemes.order, id) or 1
	return (at - 1) * ParkThemes.perTheme + 1, at * ParkThemes.perTheme
end

--- Alle Parzellen zusammen.
function ParkThemes.maxIndex(): number
	return #ParkThemes.order * ParkThemes.perTheme
end

--- true bei einer bekannten Park-Art (Anfragen vom Client).
function ParkThemes.isTheme(id: any): boolean
	return type(id) == "string" and ParkThemes.themes[id] ~= nil
end

--- Spielstand-Schlüssel eines Platzes ("p3" im Drachen-Park -> "d3") und zurück.
function ParkThemes.toStore(id: string, slotKey: string): string
	return ParkThemes.themes[id].prefix .. string.sub(slotKey, 2)
end
function ParkThemes.fromStore(id: string, storeKey: string): string?
	if string.sub(storeKey, 1, 1) ~= ParkThemes.themes[id].prefix then
		return nil
	end
	return "p" .. string.sub(storeKey, 2)
end
--- Park-Art eines Spielstand-Schlüssels (nil = unbekannt).
function ParkThemes.themeOfKey(storeKey: any): string?
	if type(storeKey) ~= "string" then
		return nil
	end
	local first = string.sub(storeKey, 1, 1)
	for _, id in ParkThemes.order do
		if ParkThemes.themes[id].prefix == first then
			return id
		end
	end
	return nil
end

--- Darf der Spieler in diesen Park (Server und Client rechnen gleich, die Attribute setzt der Server)?
function ParkThemes.isOpen(id: string, player: Player): boolean
	local access = ParkThemes.themes[id].access
	if access == "all" then
		return true
	elseif access == "timeMachine" then
		return Dragons.live == true and (player:GetAttribute("TimeMachine") == "open" or type(player:GetAttribute(Dragons.worldAttribute)) == "string")
	end
	return SeaRelease.available()
end

--- Steht dieser Park überhaupt in der Auswahl?
function ParkThemes.isVisible(id: string): boolean
	return ParkThemes.themes[id].access ~= "sea" or SeaRelease.available()
end

--- Titel des Kauf-Schilds und Name einer Stufe.
function ParkThemes.title(id: string, line: string, default: string): string
	return ParkThemes.themes[id].titles[line] or default
end
function ParkThemes.stageName(id: string, line: string, n: number, default: string): string
	local list = ParkThemes.themes[id].stages[line]
	return (list and list[n]) or default
end

--- Bodenform der schwebenden Drachen-Insel: > 0 = so viele Studs innerhalb des Rands, < 0 = ausserhalb (lokal).
--- Server (Terrain) und Client (Bäume, Wolken am Rand) rechnen mit derselben Funktion.
ParkThemes.island = {
	margin = 26, -- Wiese rund um die gekaufte Fläche
	plaza = { x0 = -86, x1 = 86, z0 = 150, z1 = 250 }, -- Vorplatz mit Rand
	depth = 64, -- grösste Dicke des Felsens unter der Wiese
}

return ParkThemes
