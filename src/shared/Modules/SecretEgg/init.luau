--!nonstrict
--[=[
	SecretEgg – Modelle der 5 Secret-Eier (18.12.2026, Entscheid des Nutzers). Jedes Ei hat einen der 5 Ei-Special-Dinos
	als Secret (Chancen: Config/SecretEggs).

	| kind        | Secret-Dino    | Look                                                                  |
	| Schwarzloch | Sternschwinge  | violettes Pixel-Ei, schraege Feuer-Scheibe, Geroell-Sockel            |
	| Sonne       | Solarphoenix   | Glut-Ei vor einem Sonnen-Strahlenkranz, Flammen-Sockel, Glut-Funken   |
	| Muschel     | Korallviathan  | Perlmutt-Ei in offener Riesenmuschel, Korallen, Sand, Luftblasen      |
	| Sanduhr     | Chronodon      | Nachtblau-Gold-Ei im Sanduhr-Gestell, Zahnraeder, rieselnder Sand     |
	| Polarlicht  | Aurorasaurus   | Eis-Ei mit Kristallen, Polarlicht-Vorhaenge, Schnee-Sockel            |

	| Christmas   | (Event-Ei)     | Weihnachts-Ei 21.12.2026: rot, weisses/goldenes/gruenes Band, Nikolausmuetze |
	| ChristmasDragon | (Event-Ei)  | Drachenwelt 22.12.2026: gruene Schuppen, Goldhoerner, rote Fluegel, Muetze    |

	Aufruf: SecretEgg.build(static?, kind?) -> Model (Standard "Schwarzloch"); SecretEgg.animate(model) (nur Client).
	SecretEgg.kinds, SecretEgg.kindForDino[dinoId]. Attribute: SecretEgg = true, SecretEggKind.
	Pivot = Mitte des Eis, vorne = -Z. Bausteine in SecretEgg.Common.
]=]

local SecretEgg = {}

SecretEgg.kinds = { "Schwarzloch", "Sonne", "Muschel", "Sanduhr", "Polarlicht", "Christmas", "ChristmasDragon" }
SecretEgg.kindForDino = {
	Sternschwinge = "Schwarzloch",
	Solarphoenix = "Sonne",
	Korallviathan = "Muschel",
	Chronodon = "Sanduhr",
	Aurorasaurus = "Polarlicht",
}

local function kindModule(kind: string)
	local key = if table.find(SecretEgg.kinds, kind) then kind else "Schwarzloch"
	local child = script:FindFirstChild(key)
	if child == nil then
		key = "Schwarzloch"
		child = script:WaitForChild(key)
	end
	return require(child), key
end

--- Modell eines Secret-Eis. static = true: keine Animation (z. B. Enthuellung, die Teile selbst bewegt).
function SecretEgg.build(static: boolean?, kind: string?): Model
	local mod, key = kindModule(kind or "Schwarzloch")
	local model = mod.build()
	model.Name = "SecretEgg_" .. key
	model:SetAttribute("SecretEgg", true)
	model:SetAttribute("SecretEggKind", key)
	if not static and game:GetService("RunService"):IsClient() then
		SecretEgg.animate(model)
	end
	return model
end

--- Bewegung des Eis (nur Client; endet mit dem Modell).
function SecretEgg.animate(model: Model): RBXScriptConnection?
	local mod = kindModule(model:GetAttribute("SecretEggKind") or "Schwarzloch")
	if type(mod.animate) ~= "function" then
		return nil
	end
	local connection = mod.animate(model)
	if connection then
		model.Destroying:Connect(function()
			connection:Disconnect()
		end)
	end
	return connection
end

return SecretEgg
