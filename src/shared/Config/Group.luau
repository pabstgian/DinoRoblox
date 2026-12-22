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
	--- 19.12.2026: eigene Lage je Zeitalter (in der Eiszeit steht am üblichen Platz das Zelt).
	--- 22.12.2026 (Wunsch des Nutzers): weiter rechts und an die Wand, vorher { -74, -13 } halb vor dem Park-Zugang.
	--- Kreide ebenso: am üblichen Platz schwebt der Meteor-Splitter vor der Tafel.
	ages = { Eiszeit = { pos = { -79, -22 }, face = 98 }, Kreide = { pos = { -79, -23 }, face = 98 } },
}

--- Belohnung (Format wie Config/IndexRewards.luau).
--- 20.12.2026 (Wunsch des Nutzers): prozentual, damit sie auch spät im Spiel etwas bringt. GroupRewardService rechnet
--- beim Abholen: Münzen = der grösste Wert aus amount, percent % des Münzstands und eggs × Preis des letzten Münz-Eis im
--- höchsten offenen Zeitalter. Fossilien = der grössere Wert aus amount und percent % des Stands.
--- Der Trank ist ein echter ×2-Trank (der Zeit-Boost "Luck2x" wirkt seit dem 10.12. nicht mehr auf die Eier).
--- Ändert sich etwas, auch die Texte auf dem Board anpassen (ServerStorage.GroupBoard).
Group.rewards = {
	{ kind = "Potion", potionId = "LuckPotion", seconds = 15 * 60, text = "2× Luck 15 min", icon = "luckPotion" },
	{ kind = "Coins", amount = 5000, percent = 25, eggs = 3, text = "{amount} coins", icon = "coins" },
	{ kind = "Currency", amount = 75, percent = 25, text = "{amount} fossils", icon = "currency" },
}

Group.texts = {
	boardTitle = "Join the group!",
	boardSubtitle = "Get this reward:",
	boardLike = "Do you like the game? Give it a 👍",
	boardHint = "Go to the board and press E",
	promptAction = "Claim reward",
	promptObject = "Group Reward",
	promptClaimed = "Already claimed",
	label = "Group Reward",
	done = "Thanks for joining! Your group reward is here.",
	notInGroup = "Join the group first, then you get the reward.",
	stillNotInGroup = "Not recognized as a member yet. Try again in a moment (or rejoin the server).",
	alreadyClaimed = "You already claimed the group reward.",
	notReady = "The group reward is coming soon.",
	failed = "That didn't work. Try again in a moment.",
}

return Group
