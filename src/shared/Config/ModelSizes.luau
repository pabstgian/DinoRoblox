--!strict
--[[
	ModelSizes.luau – Grössenfaktor pro Dino (zentral änderbar, ohne die Modelle neu zu bauen).

	Endgrösse eines Dinos im Spiel:
	    Modell (base_scale im Rezept tools/modelgen/dinos/<Id>.py)
	  × ModelSizes.get(<Id>)                         (diese Datei)
	  × Rarities[...].modelScale                     (Seltenheit)
	  × Leveling.getLevelScale(level)                (Wachstum beim Leveln)

	- default   gilt für jeden Dino ohne eigenen Eintrag (1 = Modell wie gebaut).
	- perDino   eigener Faktor pro Dino-ID, z. B. Dreadnoughtus = 1.2 macht ihn 20 % grösser.
	            Gilt überall (Ziehen, Begleiter, Park, Kampf), weil alle Stellen DinoBuilder.scaleFor nutzen.
	- min/max   Schutzgrenzen gegen Tippfehler.

	Hybride und spätere Event-Dinos können hier ebenfalls eingetragen werden (Schlüssel = Modell-/Dino-ID).
]]

local ModelSizes = {
	default = 1,
	min = 0.25,
	max = 4,

	perDino = {
		-- Beispiel: TyrannosaurusRex = 1.1,
	} :: { [string]: number },
}

--- Grössenfaktor für eine Dino-ID (default, wenn kein Eintrag; begrenzt auf min..max).
function ModelSizes.get(dinoId: string?): number
	local f = if dinoId then ModelSizes.perDino[dinoId] else nil
	if type(f) ~= "number" then
		f = ModelSizes.default
	end
	return math.clamp(f :: number, ModelSizes.min, ModelSizes.max)
end

return ModelSizes
