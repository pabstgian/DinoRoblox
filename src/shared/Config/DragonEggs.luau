--!strict
--[[
	Config/DragonEggs – welches Drachen-Ei in welchem Ei-Slot der Drachenwelt steht (19.12.2026).

	Provisorisch (Wunsch des Nutzers: "erstmal provisorisch für jeden einen Slot aussuchen, wird nachher angepasst"):
	jede Drachen-Arena zeigt ihre 7 Eier auf der Stufe ihres eigenen Zeitalters. Die übrigen 21 Slots behalten das
	Dino-Ei. Eigen sind Aussehen und Name (seit 19.12.2026 auch beim Öffnen: DrawService.deliver schickt Name und
	Schale mit, DrawUIController/EggShow baut das Modell). Preis, Chancen und Inhalt kommen weiter aus Config/Eggs.

	Links die EggId des Slots (Config/Eggs), rechts das Modell in ServerStorage/MapModels/DragonEggs.
	Umstellen: nur die linke Seite ändern. Gelesen von LobbyDetail/EggDisplays (echte Station) und
	SkyWorldBuilder.lobbyEggs (gespeicherte Deko bis zum ersten Besuch).
]]

local Dragons = (require :: any)(script.Parent:WaitForChild("Dragons"))

local DragonEggs = {}

DragonEggs.folderName = "DragonEggs"

DragonEggs.slots = {
	Tempel = {
		Trias_1 = "Tempel_1", -- Moos-Ei
		Trias_2 = "Tempel_2", -- Fels-Ei
		Trias_3 = "Tempel_3", -- Schlangen-Ei
		Trias_4 = "Tempel_4", -- Masken-Ei
		Trias_5 = "Tempel_5", -- Jade-Ei
		Trias_6 = "Tempel_6", -- Hydra-Ei
		Trias_7 = "Tempel_7", -- Sonnenkaiser-Ei
	},
	Kristall = {
		Jura_1 = "Kristall_1", -- Splitter-Ei
		Jura_2 = "Kristall_2", -- Geoden-Ei
		Jura_3 = "Kristall_3", -- Prisma-Ei
		Jura_4 = "Kristall_4", -- Mondstein-Ei
		Jura_5 = "Kristall_5", -- Opal-Ei
		Jura_6 = "Kristall_6", -- Sternen-Ei
		Jura_7 = "Kristall_7", -- Kristallkönig-Ei
	},
	Feuer = {
		Kreide_1 = "Feuer_1", -- Glut-Ei
		Kreide_2 = "Feuer_2", -- Asche-Ei
		Kreide_3 = "Feuer_3", -- Magma-Ei
		Kreide_4 = "Feuer_4", -- Flammenflügel-Ei
		Kreide_5 = "Feuer_5", -- Obsidian-Ei
		Kreide_6 = "Feuer_6", -- Widderhorn-Ei
		Kreide_7 = "Feuer_7", -- Infernokaiser-Ei
	},
	Eis = {
		Eiszeit_1 = "Eis_1", -- Schneeflaum-Ei
		Eiszeit_2 = "Eis_2", -- Frostflügel-Ei
		Eiszeit_3 = "Eis_3", -- Reif-Ei
		Eiszeit_4 = "Eis_4", -- Gletscher-Ei
		Eiszeit_5 = "Eis_5", -- Tiefeis-Ei
		Eiszeit_6 = "Eis_6", -- Nordlicht-Ei
		Eiszeit_7 = "Eis_7", -- Frostkaiser-Ei
	},
} :: { [string]: { [string]: string } }

--- Anzeigenamen (Schild an der Tribüne, Öffnung, Auto Open).
DragonEggs.names = {
	Tempel_1 = "Moss Egg",
	Tempel_2 = "Rock Egg",
	Tempel_3 = "Serpent Egg",
	Tempel_4 = "Mask Egg",
	Tempel_5 = "Jade Egg",
	Tempel_6 = "Hydra Egg",
	Tempel_7 = "Sun Emperor Egg",
	Kristall_1 = "Shard Egg",
	Kristall_2 = "Geode Egg",
	Kristall_3 = "Prism Egg",
	Kristall_4 = "Moonstone Egg",
	Kristall_5 = "Opal Egg",
	Kristall_6 = "Star Egg",
	Kristall_7 = "Crystal King Egg",
	Feuer_1 = "Ember Egg",
	Feuer_2 = "Ash Egg",
	Feuer_3 = "Magma Egg",
	Feuer_4 = "Flame Wing Egg",
	Feuer_5 = "Obsidian Egg",
	Feuer_6 = "Ram Horn Egg",
	Feuer_7 = "Inferno Emperor Egg",
	Eis_1 = "Snowdown Egg",
	Eis_2 = "Frost Wing Egg",
	Eis_3 = "Hoarfrost Egg",
	Eis_4 = "Glacier Egg",
	Eis_5 = "Deep Ice Egg",
	Eis_6 = "Northern Lights Egg",
	Eis_7 = "Frost Emperor Egg",
} :: { [string]: string }

--- Vorsilbe der Schale beim Öffnen (result.eggShell) und der Kopien in ReplicatedStorage/EggModels.
DragonEggs.shellPrefix = "Drache_"

--- Modellname des Drachen-Eis in diesem Slot (setId = Spieler-Attribut InDrachenwelt), sonst nil.
function DragonEggs.modelName(setId: any, eggId: any): string?
	local slots = if type(setId) == "string" then DragonEggs.slots[setId] else nil
	if slots == nil or type(eggId) ~= "string" then
		return nil
	end
	local own = slots[eggId]
	-- 20.12.2026: mit Drachen-Inhalt (Config/Dragons.live) sind alle 28 Eier jeder Insel Drachen-Eier
	if own == nil and Dragons.live then
		for _, other in DragonEggs.slots do
			own = own or other[eggId]
		end
	end
	return own
end

--- Anzeigename des Drachen-Eis in diesem Slot, sonst nil (dann gilt der Name aus Config/Eggs).
function DragonEggs.displayName(setId: any, eggId: any): string?
	local name = DragonEggs.modelName(setId, eggId)
	return if name then DragonEggs.names[name] else nil
end

--- Vorlage des Drachen-Eis für einen Slot (nur Server und Studio: ServerStorage), sonst nil.
function DragonEggs.template(setId: string?, eggId: string): Model?
	local name = DragonEggs.modelName(setId, eggId)
	if name == nil then
		return nil
	end
	local root = game:GetService("ServerStorage"):FindFirstChild("MapModels")
	local folder = root and root:FindFirstChild(DragonEggs.folderName)
	local model = folder and folder:FindFirstChild(name)
	return if model and model:IsA("Model") then model else nil
end

return DragonEggs
