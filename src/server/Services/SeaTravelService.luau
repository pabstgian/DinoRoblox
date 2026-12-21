--!strict
--[[
	SeaTravelService – Reise in die Unterwasserwelt und zurück (21.12.2026, Wunsch des Nutzers).
	Werte und Texte: Shared/Config/Travel (sea, places mit kind = "sea"). Zonen: Config/MapLook/SeaWorld sets.

	Hin: am Reise-Schild wählen (TravelMenuService prüft Sperre, Kampf und Handel), dann SeaTravelService.travel.
	Zurück: im Meer ohne Auswahl in das Kraken-Portal laufen -> Lobby des eigenen Zeitalters. Mit Auswahl am Schild
	führt das Portal ans gewählte Ziel (TravelMenuService).
	Das Zeitalter des Spielers (Attribut Age) bleibt unverändert. Spieler-Attribut Travel.seaAttribute = Zeitalter der Zone.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local Cfg: any = require(ConfigFolder:WaitForChild("Travel") :: ModuleScript)
local Machine: any = require(ConfigFolder:WaitForChild("TimeMachine") :: ModuleScript)
local Sea: any = require(ConfigFolder:WaitForChild("MapLook"):WaitForChild("SeaWorld") :: ModuleScript)
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)

local mapFolder = (script.Parent :: Instance):WaitForChild("MapService")
local Travel: any = require(mapFolder:WaitForChild("Travel") :: ModuleScript)
local Teleport: any = require(mapFolder:WaitForChild("Teleport") :: ModuleScript)

local V3 = Vector3.new
local ATTR: string = Cfg.seaAttribute

local SeaTravelService = {}

local notice: RemoteEvent? = nil

local function tell(player: Player, message: string)
	if notice and player.Parent then
		notice:FireClient(player, { message = message, zone = Cfg.zone })
	end
end

--- Zone zu einem Zeitalter: Ordner und Nullpunkt (Mitte Lobby-Platz auf Bodenhöhe).
local function zoneFor(ageId: string): (Instance?, Vector3?)
	local root = Workspace:FindFirstChild(Sea.folderName)
	for _, set in Sea.sets do
		if set.age == ageId and root then
			local folder = root:FindFirstChild(set.id)
			local origin = if folder then folder:GetAttribute("Origin") else nil
			if folder and typeof(origin) == "Vector3" then
				return folder, origin
			end
		end
	end
	return nil, nil
end

local function landingOf(origin: Vector3): CFrame
	local l = Cfg.sea.landing
	local pos = origin + V3(l[1], l[2], l[3])
	return CFrame.lookAt(pos, V3(origin.X, pos.Y, origin.Z))
end

--- Lobby der Zone und Mitte des Portal-Sockels (oberste Platte, vorne = Süden, dort landet man).
function SeaTravelService.gate(ageId: string): (Instance?, CFrame?)
	local folder, origin = zoneFor(ageId)
	local lobby = if folder then folder:FindFirstChild("Lobby") else nil
	if lobby == nil or origin == nil then
		return nil, nil
	end
	return lobby, CFrame.new(origin + V3(0, Cfg.sea.platform, 0)) * CFrame.Angles(0, math.pi, 0)
end

--- Kraken-Portal der Zone als verkleinerte Vorlage für die Sockel der anderen Orte (Client baut es dort auf).
function SeaTravelService.template(place: any): Model?
	local lobby, frame = SeaTravelService.gate(place.age)
	local portal = if lobby then lobby:FindFirstChild("Portal") else nil
	local kraken = if portal then portal:FindFirstChild("KrakenPortal") else nil
	local swirl = if portal then portal:FindFirstChild("Strudel") else nil
	if frame == nil or kraken == nil or swirl == nil then
		return nil
	end
	local gate = Instance.new("Model")
	gate.Name = place.id
	kraken:Clone().Parent = gate
	local spin = swirl:Clone() :: Model
	for _, name in { "SeaAnim", "SeaSpeed" } do
		spin:SetAttribute(name, nil)
	end
	spin:SetAttribute("Speed", 0.7)
	spin.Parent = gate
	for _, d in gate:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			-- Namen wie beim Zeitalter-Portal: so bleibt der Strudel auch im Christbaum-Tor stehen (ChristmasLobby.fitGate)
			if d.Name == "StrudelSchlund" then
				d.Name = "Trichter"
			elseif d.Name == "StrudelKern" then
				d.Name = "StrudelB"
			end
		end
	end
	-- etwas tiefer als der Sockel, damit die eigene Bodenplatte des Portals darin verschwindet
	gate.WorldPivot = frame + V3(0, 0.15, 0)
	gate:ScaleTo(Cfg.sea.gateScale)
	-- in ein frisches Model mit Massstab 1: ScaleTo rechnet absolut, sonst wird es im Christbaum-Tor zu gross
	local fresh = Instance.new("Model")
	fresh.Name = place.id
	fresh.WorldPivot = gate.WorldPivot
	for _, child in gate:GetChildren() do
		child.Parent = fresh
	end
	gate:Destroy()
	return fresh
end

--- In die Zone zum Zeitalter `ageId`. Rückgabe true, wenn versetzt. Sperren prüft der Aufrufer.
function SeaTravelService.travel(player: Player, ageId: string): boolean
	local _, origin = zoneFor(ageId)
	if origin == nil or not Teleport.to(player, landingOf(origin)) then
		return false
	end
	player:SetAttribute(ATTR, ageId)
	player:SetAttribute(Machine.attributes.world, nil)
	player:SetAttribute("DrachenweltAge", nil)
	return true
end

--- Spieler ist nicht mehr im Meer (Aufrufer hat ihn versetzt).
function SeaTravelService.left(player: Player)
	if player.Parent then
		player:SetAttribute(ATTR, nil)
	end
end

local function home(player: Player)
	local ageId = Travel.getAge(player)
	if Travel.teleportToAge(player, ageId) then
		SeaTravelService.left(player)
		local place = Cfg.byId["age:" .. ageId]
		tell(player, Cfg.fill(Cfg.text.welcome, { name = if place then place.name else ageId }))
	end
end

local function check(player: Player)
	local ageId = player:GetAttribute(ATTR)
	if type(ageId) ~= "string" then
		return
	end
	local _, root = Teleport.characterParts(player)
	local _, origin = zoneFor(ageId)
	if root == nil or origin == nil then
		return
	end
	local away = root.Position - origin
	if V3(away.X, 0, away.Z).Magnitude > Cfg.sea.radius or math.abs(away.Y) > 1000 then
		SeaTravelService.left(player) -- anders weggereist (Park, Rebirth)
	elseif away.Y < -Cfg.sea.fallBelow then
		if Teleport.to(player, landingOf(origin)) then
			tell(player, Cfg.text.seaFallen)
		end
	elseif player:GetAttribute(Cfg.attribute) == nil and not Teleport.isBusy(player) then
		local area, _, frame = Cfg.enter, SeaTravelService.gate(ageId)
		local at = if frame then frame:PointToObjectSpace(root.Position) else nil
		if at and math.abs(at.X) < area.x and math.abs(at.Z) < area.z and at.Y > -2 and at.Y < area.height then
			home(player)
		end
	end
end

--- Name über dem Kraken-Portal; der Client zeigt dort das gewählte Ziel (SeaWorldController).
local function buildLabels()
	local folder = Instance.new("Folder")
	folder.Name = Cfg.sea.labels
	for _, set in Sea.sets do
		local _, origin = zoneFor(set.age)
		if origin then
			local l = Cfg.sea.label
			local anchor = Instance.new("Part")
			anchor.Name = set.age
			anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
			anchor.Transparency = 1
			anchor.Size = V3(1, 1, 1)
			anchor.CFrame = CFrame.new(origin + V3(l[1], l[2], l[3]))
			local gui = Instance.new("BillboardGui")
			gui.Name = "PortalName"
			gui.Size = UDim2.fromOffset(280, 46)
			gui.MaxDistance = 170
			gui.LightInfluence = 0
			local text = Instance.new("TextLabel")
			text.Name = "Text"
			text.BackgroundTransparency = 1
			text.Size = UDim2.fromScale(1, 1)
			text.Font = Enum.Font.LuckiestGuy
			text.TextScaled = true
			text.TextColor3 = Color3.new(1, 1, 1)
			text.Text = Cfg.text.seaExit
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness = Color3.fromHex("#0C0C18"), 3
			stroke.Parent = text
			text.Parent = gui
			gui.Parent = anchor
			anchor.Parent = folder
		end
	end
	folder.Parent = Workspace
end

function SeaTravelService:Start()
	if not (require(ConfigFolder:WaitForChild("SeaRelease") :: ModuleScript) :: any).available() then
		return
	end
	notice = Net.event("Lobby", "Notice")
	buildLabels()
	local function onPlayer(player: Player)
		-- neue Figur erscheint in der Lobby (RespawnLocation)
		player.CharacterAdded:Connect(function()
			SeaTravelService.left(player)
		end)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	task.spawn(function()
		while true do
			task.wait(Cfg.sea.checkEvery)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(check, player)
				if not ok then
					warn(`[SeaTravel] {err}`)
				end
			end
		end
	end)
end

return SeaTravelService
