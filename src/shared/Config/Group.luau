--!strict
--[[
	Group.luau – Gruppen-Board in der Lobby (13.12.2026, Idee #29 in docs/RETENTION_IDEEN.md, Wunsch des Nutzers).

	Wird NICHT in Config/init.luau eingetragen (Ordnerregel). Direkt laden:

	    local Group = require(game:GetService("ReplicatedStorage").Shared.Config.Group)

	Regeln (der Server entscheidet alles, Services/GroupRewardService):
	- Belohnung NUR für den Beitritt zur Roblox-Gruppe `groupId`, EINMAL pro Spieler (profile.extra.GroupReward).
	  Der Server prüft die Mitgliedschaft selbst (Player:IsInGroupAsync).
	- "Like das Spiel" steht nur als Aufruf auf dem Board, OHNE Belohnung: Ob jemand das Spiel geliked oder
	  favorisiert hat, lässt sich nicht prüfen, und Belohnungen für Likes/Favoriten verstossen gegen die
	  Roblox-Regeln.
	- Das Board ist ein Modell in Workspace (nur in der Ortsdatei, Workspace.Lobby.GroupBoard). Sein ProximityPrompt
	  trägt das CollectionService-Tag `promptTag`. Wer nicht in der Gruppe ist, bekommt den Beitritts-Dialog von
	  Roblox (GroupService:PromptJoinAsync, GroupRewardController) und kann danach gleich abholen.
]]

local Group = {}

--- ID der Roblox-Gruppe des Spiels. 0 = noch nicht eingetragen (Board zeigt "bald", Abholen abgelehnt).
--- OFFEN: Der Nutzer trägt hier die Gruppen-ID ein (Zahl aus dem Gruppen-Link roblox.com/communities/<ID>/...).
Group.groupId = 0

--- An/aus.
Group.enabled = true

--- CollectionService-Tag des ProximityPrompts auf dem Board.
Group.promptTag = "GroupRewardPrompt"

--- Board in der Lobby: Vorlage ServerStorage.<template> (Modell nur in der Ortsdatei). GroupRewardService stellt beim
--- Start eine Kopie in die Lobby JEDES Zeitalters (Ordner Workspace.GroupBoards), nichts von der Map wird verschoben.
---   pos    { x, z } relativ zum Nullpunkt des Zeitalters (wie Config/Map.luau stations). Nordwest-Ecke des Platzes,
---          links neben der Eier-Tribüne (frei bis auf einen Pflanzkübel dahinter).
---   face   Blickrichtung der Tafel in Grad, im Uhrzeigersinn ab Norden (90 = Osten), schräg zur Platzmitte.
---   floorY Höhe des Bodens (Platz = 0).
Group.board = {
	template = "GroupBoard",
	pos = { -66, -38 },
	face = 112,
	floorY = 0,
}

--- Belohnung (Format wie Config/IndexRewards.luau). Vorschlag des Nutzers: "Luck-Booster oder noch ein Ei".
--- 2× Glück 15 Min. ist der Zeit-Boost der Spielzeit-Belohnungen (Trank-Eintrag Boost_Luck2x); dazu ein Dino wie
--- aus einem Gratis-Ei.
Group.rewards = {
	{ kind = "Boost", passKey = "Luck2x", seconds = 15 * 60, text = "2× Glück 15 Min.", icon = "luckBoost" },
	{ kind = "Dino", rarity = "Epic", count = 1, text = "1 Episch-Dino (Gratis-Ei)", icon = "egg" },
}

Group.texts = {
	boardTitle = "Tritt der Gruppe bei!",
	boardSubtitle = "Hol dir diese Belohnung:",
	boardLike = "Gefällt dir das Spiel? Gib ihm ein 👍",
	boardHint = "Geh zum Board und drück E",
	promptAction = "Belohnung abholen",
	promptObject = "Gruppen-Belohnung",
	promptClaimed = "Schon abgeholt",
	label = "Gruppen-Belohnung",
	done = "Danke fürs Beitreten! Deine Gruppen-Belohnung ist da.",
	notInGroup = "Tritt zuerst der Gruppe bei, dann bekommst du die Belohnung.",
	stillNotInGroup = "Noch nicht als Mitglied erkannt. Versuch es gleich nochmal (oder tritt dem Server neu bei).",
	alreadyClaimed = "Die Gruppen-Belohnung hast du schon abgeholt.",
	notReady = "Die Gruppen-Belohnung kommt bald.",
	failed = "Das hat nicht geklappt. Versuch es gleich noch einmal.",
}

return Group
