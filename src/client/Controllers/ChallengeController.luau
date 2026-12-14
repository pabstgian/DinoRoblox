--!strict
--[[
	ChallengeController – in der Lobby zu einem anderen Spieler hinlaufen und ihn herausfordern (13.12.2026, Wunsch
	des Nutzers: "wenn mehrere Spieler in der Lobby sind, zu jemandem ranlaufen und ihn herausfordern").

	Jeder andere Spieler bekommt LOKAL (nur auf diesem Client, nichts wird repliziert) einen ProximityPrompt
	"Herausfordern" an seiner Figur. Taste F (E bleibt für Eier). Auslösen ruft BattleUIController.challenge(userId):
	derselbe Freundeskampf wie der Knopf "Herausfordern" im Kampf-Menü (Remote Battle.InviteFriend). Der Server
	prüft alles (Team, im Kampf, Einladungen aus, Spam-Schutz). Der andere Spieler bekommt das bekannte Fenster
	"Annehmen / Ablehnen".

	Prompt aus, solange: man selber oder das Ziel im Kampf ist (Attribut "InBattle"), die Kampf-Ansicht offen ist
	oder schon eine eigene Herausforderung läuft (dann steht beim Ziel "Wartet auf Antwort …").
	Den Stil zeichnet PromptController (alle Prompts bekommen Style = Custom).
]]

local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer

local PROMPT_NAME = "ChallengePrompt"
local ATTR_BATTLE = "InBattle"
local SETTINGS = {
	actionText = "Herausfordern",
	waitingText = "Wartet auf Antwort …",
	key = Enum.KeyCode.F,
	gamepadKey = Enum.KeyCode.ButtonY,
	--- Abstand in Studs, ab dem der Hinweis erscheint (gemessen ab dem Anker über dem Kopf).
	distance = 12,
	--- 13.12.2026 (Wunsch des Nutzers: "die F sollte höher oben sein, man sollte es sehen"): Der Prompt hing am
	--- HumanoidRootPart, sein Hinweis (PromptController, nicht AlwaysOnTop) stand so auf Halshöhe und wurde vom
	--- Kopf und Körper des anderen Spielers verdeckt. Jetzt an einem eigenen Attachment so viele Studs über der
	--- Körpermitte, also über dem Kopf.
	anchorHeight = 3,
	holdSeconds = 0.25,
	--- Wie oft die Zustände (Kampf, laufende Herausforderung) nachgeführt werden.
	refreshSeconds = 0.4,
}

local ChallengeController = {}

local battleUI: any = nil
local prompts: { [Player]: ProximityPrompt } = {}

local function getBattleUI(): any
	if battleUI == nil then
		local module = script.Parent:FindFirstChild("BattleUIController")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then
				battleUI = result
			end
		end
	end
	return battleUI
end

local function inBattle(player: Player): boolean
	return player:GetAttribute(ATTR_BATTLE) == true
end

local ANCHOR_NAME = "ChallengeAnchor"

local function removePrompt(player: Player)
	local prompt = prompts[player]
	prompts[player] = nil
	if prompt then
		local anchor = prompt.Parent
		prompt:Destroy()
		if anchor ~= nil and anchor:IsA("Attachment") and anchor.Name == ANCHOR_NAME then
			anchor:Destroy()
		end
	end
end

local function attach(player: Player, character: Model)
	removePrompt(player)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil or not root:IsA("BasePart") or player.Parent ~= Players or player.Character ~= character then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = SETTINGS.actionText
	prompt.ObjectText = player.DisplayName
	prompt.KeyboardKeyCode = SETTINGS.key
	prompt.GamepadKeyCode = SETTINGS.gamepadKey
	prompt.MaxActivationDistance = SETTINGS.distance
	prompt.HoldDuration = SETTINGS.holdSeconds
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Enabled = false
	-- Anker über dem Kopf (lokal, nur auf diesem Client), siehe SETTINGS.anchorHeight
	local anchor = Instance.new("Attachment")
	anchor.Name = ANCHOR_NAME
	anchor.Position = Vector3.new(0, SETTINGS.anchorHeight, 0)
	anchor.Parent = root
	prompt.Parent = anchor
	prompts[player] = prompt
	local userId = player.UserId
	prompt.Triggered:Connect(function()
		local ui = getBattleUI()
		if ui and type(ui.challenge) == "function" then
			ui.challenge(userId)
		end
	end)
end

local function track(player: Player)
	if player == localPlayer then
		return
	end
	player.CharacterAdded:Connect(function(character: Model)
		attach(player, character)
	end)
	if player.Character then
		task.spawn(attach, player, player.Character)
	end
end

local function refresh()
	local ui = getBattleUI()
	local blocked = inBattle(localPlayer)
	if ui and type(ui.isInBattleView) == "function" and ui.isInBattleView() then
		blocked = true
	end
	local waitingFor: number? = nil
	if ui and type(ui.outgoingChallenge) == "function" then
		waitingFor = ui.outgoingChallenge()
	end
	for player, prompt in prompts do
		if player.Parent ~= Players or prompt.Parent == nil then
			prompts[player] = nil
			continue
		end
		local waiting = waitingFor == player.UserId
		prompt.ActionText = if waiting then SETTINGS.waitingText else SETTINGS.actionText
		prompt.Enabled = not blocked and not inBattle(player) and (waitingFor == nil or waiting)
	end
end

function ChallengeController:Start()
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(removePrompt)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn(`[Challenge] {tostring(err)}`)
			end
			task.wait(SETTINGS.refreshSeconds)
		end
	end)
end

return ChallengeController
