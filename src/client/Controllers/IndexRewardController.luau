--!nonstrict
--[[
	IndexRewardController – Index-Belohnung je Seltenheit (13.12.2026, Idee #22, Server: IndexRewardService,
	Werte: Config/IndexRewards).

	Hält den Stand vom Server (Remote IndexReward.State/GetState) und setzt den roten Punkt am HUD-Knopf "Index",
	solange eine Stufe vollständig und noch nicht abgeholt ist. Das Index-Fenster (MenuController/Windows/Lexicon)
	liest den Stand hier und holt über claim() ab.

	API: getState() -> State?, claim(tierId) -> Antwort { ok, code?, message?, state }, onChanged(fn) -> Verbindung
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)

local SYSTEM = "IndexReward"
--- HUD-Knopf (Fenster-ID) für den roten Punkt.
local BADGE_ID = "Lexicon"
--- Der HUD ist beim Start evtl. noch nicht gebaut: Punkt nach diesen Sekunden erneut setzen.
local BADGE_RETRY = { 2, 6, 15 }

local IndexRewardController = {}

local state = nil
local changed = Instance.new("BindableEvent")

local function setBadge()
	local claimable = if type(state) == "table" then tonumber(state.claimable) or 0 else 0
	local menu = script.Parent:FindFirstChild("MenuController")
	if menu == nil then
		return
	end
	local ok, Menu = pcall(require, menu)
	if ok and type(Menu) == "table" and type(Menu.setBadge) == "function" then
		pcall(Menu.setBadge, BADGE_ID, if claimable > 0 then tostring(claimable) else nil)
	end
end

local function apply(newState)
	if type(newState) ~= "table" then
		return
	end
	state = newState
	setBadge()
	changed:Fire(state)
end

function IndexRewardController.getState()
	return state
end

function IndexRewardController.onChanged(fn)
	return changed.Event:Connect(fn)
end

--- Abholen (wartet auf den Server). Rückgabe: Antwort-Tabelle des Servers.
function IndexRewardController.claim(tierId: string)
	local ok, result = pcall(function()
		return Net.func(SYSTEM, "Claim"):InvokeServer(tierId)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, code = "failed" }
	end
	apply(result.state)
	return result
end

--- Stand neu holen (z. B. beim Öffnen des Index-Fensters). Wartet.
function IndexRewardController.refresh()
	local ok, result = pcall(function()
		return Net.func(SYSTEM, "GetState"):InvokeServer()
	end)
	if ok then
		apply(result)
	end
	return state
end

function IndexRewardController:Start()
	local ok, event = pcall(Net.event, SYSTEM, "State")
	if ok and event then
		event.OnClientEvent:Connect(apply)
	else
		warn("[IndexReward] Remote fehlt (Dienst nicht da?)")
		return
	end
	IndexRewardController.refresh()
	for _, seconds in BADGE_RETRY do
		task.delay(seconds, setBadge)
	end
end

return IndexRewardController
