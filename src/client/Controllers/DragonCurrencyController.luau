--!strict
--[[
	DragonCurrencyController – Drachenwelt: "Dragon Scales" statt Münzen, "Dragon Crystals" statt Fossilien
	(21.12.2026, Wunsch des Nutzers).

	Hier nur die Anzeige. Scales und Crystals haben ein eigenes Konto (Config/Dragons.inWallet, Server/Data).
	Fast alle Fenster holen die Bilder beim Bauen aus Config/UiIcons.assetIds.coins / currency. Dieser Controller stellt
	die Einträge auf dem Client um, sobald der Spieler die Drachenwelt betritt oder verlässt, und tauscht die Bilder in
	allem, was schon gebaut ist (HUD, Fenster, Schilder der Pets).
	Texte: solange der Spieler in der Drachenwelt ist, werden "coins" und "fossils" in allen Texten der Oberfläche durch
	die neuen Namen ersetzt (Dragons.worldText), auch in Meldungen vom Server. Beim Verlassen kommt der alte Text zurück.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local UiIcons = require(ConfigFolder:WaitForChild("UiIcons") :: ModuleScript) :: any
local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any
local Economy = require(ConfigFolder:WaitForChild("Economy") :: ModuleScript) :: any
local Packs = require(ConfigFolder:WaitForChild("Packs") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local COIN: string = UiIcons.assetIds.coins
local SCALES: string = UiIcons.assetIds.dragonScales
local COIN_EMOJI: string = UiIcons.emoji.coins
local COIN_NAME: string = Economy.coins.displayName
local FOSSIL: string = UiIcons.assetIds.currency
--- 22.12.2026: Bilder des Geld-Tranks (Weihnachts-Shop, Trank-Tasche). Nur für neu gebaute Fenster.
local COIN_STACK: string = UiIcons.assetIds.coinStack
local MONEY_BAG: string = UiIcons.assetIds.moneyBag
local CRYSTALS: string = UiIcons.assetIds.dragonCrystals
local FOSSIL_EMOJI: string = UiIcons.emoji.currency
local FOSSIL_NAME: string = Economy.currency.displayName

local DragonCurrencyController = {}

local active = false

local function swapImages(gui: Instance, images: { [string]: string })
	for _, item in gui:GetDescendants() do
		if item:IsA("ImageLabel") or item:IsA("ImageButton") then
			local new = images[item.Image]
			if new then
				item.Image = new
			end
		end
	end
end

-- Texte -----------------------------------------------------------------------

local watching: { [Instance]: RBXScriptConnection } = {}
--- { alter Text, neuer Text }; schwache Schlüssel: zerstörte Texte verschwinden von selbst
local changed: { [Instance]: { string } } = setmetatable({}, { __mode = "k" }) :: any
local guiConnections: { RBXScriptConnection } = {}

--- Sätze aus dem Dino-Lexikon ("Its fossils come from Bavaria") meinen echte Fossilien und bleiben.
local facts: { [string]: boolean }? = nil
local function isFact(text: string): boolean
	local set = facts
	if set == nil then
		set = {}
		local ok, stats = pcall(function()
			return require(Shared:WaitForChild("Data"):WaitForChild("DinoStats") :: ModuleScript) :: any
		end)
		if ok and type(stats) == "table" then
			for _, entry in stats do
				if type(entry) == "table" and type(entry.fact) == "string" then
					(set :: any)[entry.fact] = true
				end
			end
		end
		facts = set
	end
	return (set :: any)[text] == true
end

local function translate(label: any)
	local text: string = label.Text
	if text == "" then
		return
	end
	local new = Dragons.worldText(text)
	if new ~= text and not isFact(text) then
		changed[label] = { text, new }
		label.Text = new
	end
end

local function watch(item: Instance)
	if watching[item] == nil and (item:IsA("TextLabel") or item:IsA("TextButton")) then
		watching[item] = item:GetPropertyChangedSignal("Text"):Connect(function()
			if active then
				translate(item)
			end
		end)
		translate(item)
	end
end

local function unwatch(item: Instance)
	local connection = watching[item]
	if connection then
		watching[item] = nil
		connection:Disconnect()
	end
end

local function startTexts(playerGui: Instance)
	table.insert(guiConnections, playerGui.DescendantAdded:Connect(watch))
	table.insert(guiConnections, playerGui.DescendantRemoving:Connect(unwatch))
	for _, item in playerGui:GetDescendants() do
		watch(item)
	end
end

local function stopTexts()
	for _, connection in guiConnections do
		connection:Disconnect()
	end
	table.clear(guiConnections)
	for item in table.clone(watching) do
		unwatch(item)
	end
	for item, texts in changed do
		if (item :: any).Text == texts[2] then
			(item :: any).Text = texts[1]
		end
	end
	table.clear(changed)
end

-- Umschalten --------------------------------------------------------------------

local function apply()
	local now = Dragons.isActive(localPlayer)
	if now == active then
		return
	end
	active = now
	UiIcons.assetIds.coins = if now then SCALES else COIN
	UiIcons.assetIds.coinStack = if now then SCALES else COIN_STACK
	UiIcons.assetIds.moneyBag = if now then SCALES else MONEY_BAG
	UiIcons.emoji.coins = if now then Dragons.scalesEmoji else COIN_EMOJI
	Economy.coins.displayName = if now then Dragons.scalesName else COIN_NAME
	UiIcons.assetIds.currency = if now then CRYSTALS else FOSSIL
	UiIcons.emoji.currency = if now then Dragons.crystalsEmoji else FOSSIL_EMOJI
	Economy.currency.displayName = if now then Dragons.crystalsName else FOSSIL_NAME
	Packs.currencyNames.Fossils = Economy.currency.displayName
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		swapImages(playerGui, if now then { [COIN] = SCALES, [FOSSIL] = CRYSTALS } else { [SCALES] = COIN, [CRYSTALS] = FOSSIL })
		if now then
			startTexts(playerGui)
		end
	end
	if not now then
		stopTexts()
	end
	local companion = script.Parent and script.Parent:FindFirstChild("CompanionController")
	local coinFx = companion and companion:FindFirstChild("CoinFx")
	if coinFx and coinFx:IsA("ModuleScript") then
		local fx = require(coinFx) :: any
		fx.refreshIcons()
	end
end

function DragonCurrencyController:Init()
	localPlayer:GetAttributeChangedSignal(Dragons.worldAttribute):Connect(apply)
	apply()
end

return DragonCurrencyController
