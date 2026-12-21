--!strict
--[[
	BattleUIController/Portrait.luau – kleines Dino-Bild für die Kampf-HUD (P2-UI Kampf 09.12.2026).

	Rundes Kästchen im Kit-Stil (Seltenheits-Verlauf, dicker dunkler Rand) mit dem Dino als ViewportFrame
	(DinoBuilder, Detail "low", statisch; gebaut über eine Warteschlange, ein Modell pro Frame), Level-Marke unten
	und K.O.-Zustand (grau, rotes Kreuz). Ohne DinoBuilder bleibt ein Dino-Emoji stehen.

	    local p = Portrait.new(parent, { size = 78, layoutOrder = 1 })
	    p.set({ id = "Velociraptor", level = 7, rarity = "Rare" })   -- Eintrag aus Started.units[].dinos
	    p.setKo(true)
	    p.frame / p.destroy()

	Blickrichtung wie Kit.card (UIStyle/Kit/Card.luau). STUDIO-TEST: Bildausschnitt mit echten Modellen.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local Theme = Kit.Theme
local K = Settings.kampf

local Portrait = {}

local CAMERA_DIRECTION = Vector3.new(-0.75, 0.35, -1).Unit
local CAMERA_FOV = 30
local CAMERA_FIT = 0.85

local dinoBuilder: any = nil
local function builder(): any
	if dinoBuilder == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local modules = shared and shared:FindFirstChild("Modules")
		local module = modules and modules:FindFirstChild("DinoBuilder")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			dinoBuilder = if ok then result else false
		end -- fehlt das Modul noch, beim nächsten Mal erneut versuchen
	end
	return if dinoBuilder == false then nil else dinoBuilder
end

type Job = { viewport: ViewportFrame, token: number, dinoId: string, placeholder: GuiObject, tries: number? }
local queue: { Job } = {}
local tokens: { [ViewportFrame]: number } = setmetatable({}, { __mode = "k" }) :: any
local connection: RBXScriptConnection? = nil

local startQueue: () -> ()

--- 19.12.2026 (Nutzer: nach dem Rebirth blieb ein Dino-Bild beim Platzhalter): klappt ein Bau nicht (Karte gerade
--- ausgehängt, Modul noch nicht da, Fehler), wird er später wiederholt, solange die Karte noch diesen Dino will.
local MAX_TRIES = 12
local function retryLater(job: Job)
	job.tries = (job.tries or 0) + 1
	if (job.tries :: number) > MAX_TRIES then
		return
	end
	task.delay(math.min(0.25 * (job.tries :: number), 2), function()
		if tokens[job.viewport] == job.token then
			table.insert(queue, job)
			startQueue()
		end
	end)
end

local function buildJob(job: Job)
	if tokens[job.viewport] ~= job.token then
		return
	end
	local DB = builder()
	if DB == nil or not job.viewport:IsDescendantOf(game) then
		retryLater(job)
		return
	end
	local ok, model = pcall(DB.build, job.dinoId, {
		variant = "None",
		scale = 1,
		detail = "low",
		animated = false,
		anchored = true,
		castShadow = false,
	})
	if not ok or typeof(model) ~= "Instance" then
		retryLater(job)
		return
	end
	pcall(function()
		CollectionService:RemoveTag(model, DB.Settings.tag)
	end)
	local old = job.viewport:FindFirstChildOfClass("Model")
	if old then
		old:Destroy()
	end
	model:PivotTo(CFrame.new())
	model.Parent = job.viewport
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.Magnitude / 2, 0.5)
	local camera = job.viewport.CurrentCamera
	if camera then
		local distance = radius / math.sin(math.rad(CAMERA_FOV / 2)) * CAMERA_FIT
		camera.CFrame = CFrame.lookAt(box.Position + CAMERA_DIRECTION * distance, box.Position)
	end
	job.placeholder.Visible = false
end

local function process()
	local job = table.remove(queue, 1)
	if job then
		buildJob(job)
	end
	if #queue == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

startQueue = function()
	if connection == nil then
		connection = RunService.Heartbeat:Connect(process)
	end
end

local function request(viewport: ViewportFrame, dinoId: string, placeholder: GuiObject)
	local token = (tokens[viewport] or 0) + 1
	tokens[viewport] = token
	table.insert(queue, { viewport = viewport, token = token, dinoId = dinoId, placeholder = placeholder })
	startQueue()
end

--- Farbpaar (oben, unten) einer Seltenheit wie die Kit-Karten.
local function rarityPair(rarity: string?): any
	local ok, colors = pcall(Theme.cardColors, rarity or "Common")
	if ok and type(colors) == "table" and colors.top then
		return colors
	end
	return { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom }
end

--[[
	opts: size (Zahl, virtuell), position, anchor, layoutOrder, zIndex, parent-Frame.
	Rückgabe { frame, set(dino), setKo(on), setActive(on), destroy }.
]]
function Portrait.new(parent: Instance, opts: { [string]: any }): any
	local size: number = opts.size or 78
	local z: number = opts.zIndex or 2
	local frame: Frame = Kit.new("Frame", {
		Name = opts.name or "Portrait",
		Size = UDim2.fromOffset(size, size),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z,
		corner = Theme.corner.card,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.card },
	}, parent)
	local gradient: UIGradient = Kit.new("UIGradient", { Rotation = 90 }, frame)
	local placeholder = Kit.text({
		Name = "Placeholder",
		text = "🦖",
		size = math.floor(size * 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = z + 1,
	}, frame)
	local viewport: ViewportFrame = Kit.new("ViewportFrame", {
		Name = "Dino",
		Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromOffset(3, 3),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -1, -0.5),
		ZIndex = z + 1,
	}, frame)
	local camera = Instance.new("Camera")
	camera.FieldOfView = CAMERA_FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local level = Kit.text({
		Name = "Level",
		text = "",
		size = math.max(11, math.floor(size * 0.2)),
		font = "number",
		color = Theme.colors.level,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.new(1, 0, 0.3, 0),
		ZIndex = z + 3,
	}, frame)
	local ko: Frame = Kit.new("Frame", {
		Name = "KO",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = K.hud.ko,
		BackgroundTransparency = 0.25,
		ZIndex = z + 4,
		Visible = false,
		corner = Theme.corner.card,
	}, frame)
	Kit.text({
		Name = "Cross",
		text = "✖",
		size = math.floor(size * 0.62),
		color = K.hud.hpLow,
		Size = UDim2.fromScale(1, 1),
		ZIndex = z + 5,
	}, ko)
	local currentId: string? = nil

	local handle = {}
	handle.frame = frame
	function handle.set(dino: any)
		if type(dino) ~= "table" then
			return
		end
		local colors = rarityPair(dino.rarity)
		gradient.Color = ColorSequence.new(colors.top, colors.bottom)
		level.Text = if dino.level ~= nil then `Lv. {dino.level}` else ""
		if type(dino.id) == "string" and dino.id ~= currentId then
			currentId = dino.id
			placeholder.Visible = true
			request(viewport, dino.id, placeholder)
		end
	end
	function handle.setKo(on: boolean)
		ko.Visible = on
		viewport.ImageColor3 = if on then Color3.fromRGB(90, 90, 90) else Color3.new(1, 1, 1)
	end
	function handle.destroy()
		frame:Destroy()
	end
	return handle
end

return Portrait
