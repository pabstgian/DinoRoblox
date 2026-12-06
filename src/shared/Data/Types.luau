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

export type FantasyDino = {
	id: string,
	name: string,
	portal: string,
	rarity: string,
	baseDinoId: string,
	fantasyTheme: string,
	stats: Stats,
	special: Special,
	fact: string,
	diet: string,
	tags: { string },
}

export type SpecialTypeInfo = {
	usage: { string },
	description: string,
	params: { [string]: string },
}

return {}
