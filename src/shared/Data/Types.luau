--!strict
-- Gemeinsame Typen der Daten-Module (Agent 2).

export type Params = { [string]: any }

export type Special = {
	id: string,
	name: string,
	description: string,
	power: number,
	type: string,
	params: Params,
}

export type Passive = {
	id: string, -- = Typ-Schlüssel aus SpecialTypes
	type: string, -- identisch mit id
	description: string,
	params: Params,
}

export type DinoStat = {
	rarity: string,
	role: string, -- "Tank" | "Damage" | "Speed" | "Balanced"
	hp: number,
	attack: number,
	defense: number,
	speed: number,
	special: Special,
	fact: string,
	bodyPlan: string,
	diet: string, -- "Fleisch" | "Pflanzen" | "Fisch" | "Allesfresser"
	tags: { string },
	--- 18.12.2026: Limited-Dino aus dem Shop-Paket (Config/Limited.luau, LimitedService); in keinem Ei, nie in Bot-Teams
	limited: boolean?,
}

export type HybridStat = {
	rarity: string,
	hp: number,
	attack: number,
	defense: number,
	speed: number,
	special: Special,
	fact: string,
	passive: Passive,
	diet: string,
	tags: { string },
}

export type Stats = { hp: number, attack: number, defense: number, speed: number }

-- Fehler-Runde C: Typ FantasyDino entfernt (Fantasy-Dinos gibt es nicht mehr, docs/ABGLEICH.md V4).

export type SpecialTypeInfo = {
	usage: { string },
	description: string,
	params: { [string]: string },
}

return {}
