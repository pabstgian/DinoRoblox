--!strict
--[[
	Zones – baut jede Interaktions-Zone als Model.

	Vertrag (docs/SCHNITTSTELLEN.md, Welle 3): ein `Model` mit Attribut `Zone` (z. B. "Portal_Trias",
	"Battle", "Lab", "Park", "Trade", "Shop", "VipLounge", "Leaderboards", "Lexicon") und einer
	ProximityPrompt (Name "ZonePrompt") am unsichtbaren Teil `PromptAnchor` (= PrimaryPart).

	Weitere Attribute am Model: DisplayName, ActionText, AccentColor (Color3), Kind, PortalId (nur Portale).
	Tag "LobbyZone" auf dem Model (Client findet Zonen darüber, auch bei Streaming).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local PortalBuilder = require(script.Parent.PortalBuilder)
local Stations = require(script.Parent.Stations)
local BoardHall = require(script.Parent.BoardHall)
local VipBuilder = require(script.Parent.VipBuilder)

local Portals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Portals") :: ModuleScript) :: any

local Zones = {}

local V3 = Vector3.new

--- Ursprung einer Station: Position auf dem Ring, Blick (-Z) zur Mitte.
function Zones.originFor(def: any): CFrame
	local a = math.rad(def.angle)
	local pos = V3(math.sin(a) * def.radius, 0, -math.cos(a) * def.radius)
	return CFrame.lookAt(pos, Vector3.zero)
end

--- Baut eine Zone unter `parent`. Rückgabe: das Model.
function Zones.build(def: any, parent: Instance, config: any, rng: Random): Model
	local portal: any = if def.portalId then Portals.get(def.portalId) else nil
	local info: any = config.text.zones[def.zone]

	local displayName: string
	local action: string
	local subtitle: string?
	if def.kind == "Portal" then
		displayName = if portal then portal.displayName else def.zone
		action = config.text.portalAction
		subtitle = config.portalLook[def.portalId].tagline
	else
		displayName = info.name
		action = info.action
		subtitle = info.sub
	end

	local model = Instance.new("Model")
	model.Name = def.zone
	model:SetAttribute("Zone", def.zone)
	model:SetAttribute("Kind", def.kind)
	model:SetAttribute("DisplayName", displayName)
	model:SetAttribute("ActionText", action)
	model:SetAttribute("AccentColor", def.color)
	if def.portalId then
		model:SetAttribute("PortalId", def.portalId)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local ctx = Build.ctx(model, Zones.originFor(def))

	-- Bauplan je Art
	local anchorLocal: Vector3? = nil
	if def.kind == "Portal" then
		PortalBuilder.build(ctx, def.portalId, portal, config, rng)
	elseif def.kind == "Leaderboards" then
		anchorLocal = BoardHall.build(ctx, def, info, config, rng)
	elseif def.kind == "Vip" then
		anchorLocal = VipBuilder.build(ctx, def, info, config, rng)
	else
		local builder = Stations.builders[def.kind]
		if builder then
			anchorLocal = builder(ctx, def, info, config, rng)
		else
			warn(`[Lobby] Kein Bauplan für Zone {def.zone} (Art {def.kind}).`)
		end
	end

	-- schwebender Name
	Build.billboard(
		ctx,
		"Label",
		V3(0, def.labelHeight, 0),
		displayName,
		subtitle,
		def.color,
		config.labels.maxDistance,
		config.labels.size
	)

	-- Prompt-Anker (unsichtbar) und ProximityPrompt
	local anchorPos = anchorLocal or V3(0, 2.5, -(def.front + 1))
	local anchor = Build.marker(ctx, "PromptAnchor", anchorPos, nil)
	local prompt = Build.prompt(anchor, displayName, action, config.prompt)
	if def.kind == "Vip" then
		-- Zutritt entscheidet der Server (LobbyService): Besitzer werden versetzt, andere bekommen den Hinweis.
		prompt:SetAttribute("LobbyAction", "VipEnter")
	end
	model.PrimaryPart = anchor

	CollectionService:AddTag(model, "LobbyZone")
	model.Parent = parent
	return model
end

return Zones
