--!strict
--[[
	Draw.luau – Ziehen: Cooldowns, Triple/Auto/Fast Open, Inventar.

	Der SERVER prüft Cooldown, Inventarplatz und Gamepass-Besitz. Der Client zeigt an.
	Chancen: siehe Rarities.luau, Variants.luau, Luck.luau.
]]

local Draw = {}

--- Gratis-Zug alle N Sekunden (Standard).
Draw.cooldownSeconds = 3

--- Fast Open (Gamepass): kürzerer Cooldown pro Zug.
Draw.fastOpenCooldownSeconds = 1

--- Der Server akzeptiert Züge minimal früher (Netzwerk-Schwankung). Sekunden.
Draw.cooldownToleranceSeconds = 0.15

--- Karten pro Zug ohne Triple Open.
Draw.cardsPerDraw = 1

--- Triple Open (Gamepass): Karten pro Zug. Braucht entsprechend viele freie Inventarplätze.
Draw.tripleOpenCardsPerDraw = 3

--- Auto Open (Gamepass): zieht automatisch weiter, auch wenn der Spieler nichts tut.
Draw.autoOpen = {
	--- Läuft nur mit Gamepass "AutoOpen" (Monetization.luau).
	requiresGamepass = true,
	--- Auto Open stoppt mit Hinweis, sobald das Inventar voll ist.
	stopWhenInventoryFull = true,
}

--- Inventar (Anzahl Karten, die ein Spieler halten kann). OFFEN, Standard.
Draw.inventory = {
	startSlots = 50,
	--- Zusätzliche Plätze durch den Gamepass "Mehr Inventarplätze".
	gamepassExtraSlots = 100,
}

--- Cooldown abhängig vom Besitz von Fast Open.
function Draw.getCooldownSeconds(hasFastOpen: boolean): number
	if hasFastOpen then
		return Draw.fastOpenCooldownSeconds
	end
	return Draw.cooldownSeconds
end

--- Karten pro Zug abhängig vom Besitz von Triple Open.
function Draw.getCardsPerDraw(hasTripleOpen: boolean): number
	if hasTripleOpen then
		return Draw.tripleOpenCardsPerDraw
	end
	return Draw.cardsPerDraw
end

--- Inventargrösse abhängig vom Gamepass.
function Draw.getInventorySlots(hasInventoryGamepass: boolean): number
	if hasInventoryGamepass then
		return Draw.inventory.startSlots + Draw.inventory.gamepassExtraSlots
	end
	return Draw.inventory.startSlots
end

return Draw
