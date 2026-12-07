--!strict
--[[
	DrawUIController/Gui.luau – private UI-Helfer der Zieh-UI (Agent 25).

	Solange die gemeinsamen Bausteine von Agent 28 (src/client/UI/Kit.luau, Theme.luau) fehlen, baut die
	Zieh-UI ihre Elemente hiermit. Nur Instanzen erzeugen, keine Spiel-Logik.
]]

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript)

local Gui = {}

local C = Settings.colors

--- Erzeugt eine Instanz mit Eigenschaften. props.Parent wird zuletzt gesetzt.
function Gui.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst: any = Instance.new(className)
	local parent: Instance? = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				inst[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Gui.corner(parent: Instance, radius: number?): UICorner
	return Gui.new("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

--- Runde Ecken als Anteil (1 = Kreis).
function Gui.round(parent: Instance): UICorner
	return Gui.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

function Gui.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	return Gui.new("UIStroke", {
		Color = color or C.stroke,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Gui.padding(parent: Instance, px: number, py: number?): UIPadding
	local y = py or px
	return Gui.new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
		Parent = parent,
	})
end

function Gui.list(parent: Instance, direction: Enum.FillDirection?, gap: number?, hAlign: Enum.HorizontalAlignment?, vAlign: Enum.VerticalAlignment?): UIListLayout
	return Gui.new("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

function Gui.gradient(parent: Instance, color: ColorSequence?, rotation: number?, transparency: NumberSequence?): UIGradient
	return Gui.new("UIGradient", {
		Color = color or ColorSequence.new(Color3.new(1, 1, 1)),
		Rotation = rotation or 0,
		Transparency = transparency or NumberSequence.new(0),
		Parent = parent,
	})
end

function Gui.textSize(parent: Instance, maxSize: number, minSize: number?): UITextSizeConstraint
	return Gui.new("UITextSizeConstraint", {
		MaxTextSize = maxSize,
		MinTextSize = minSize or 8,
		Parent = parent,
	})
end

--- Text-Label. props überschreiben die Standards.
function Gui.label(props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Settings.font,
		TextColor3 = C.text,
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
		BorderSizePixel = 0,
	}
	for key, value in props do
		base[key] = value
	end
	return Gui.new("TextLabel", base)
end

--- Knopf mit Rückmeldung beim Drücken. onClick wird über Activated aufgerufen (Maus, Touch, Controller).
function Gui.button(props: { [string]: any }, onClick: (() -> ())?): TextButton
	local base: { [string]: any } = {
		BackgroundColor3 = C.button,
		TextColor3 = C.buttonText,
		Font = Settings.font,
		TextSize = 20,
		TextWrapped = true,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		Selectable = true,
		Text = "",
	}
	for key, value in props do
		base[key] = value
	end
	local button: TextButton = Gui.new("TextButton", base)
	Gui.corner(button, 10)
	local scale: UIScale = Gui.new("UIScale", { Parent = button })
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.95 }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	if onClick then
		button.Activated:Connect(function()
			onClick()
		end)
	end
	return button
end

function Gui.tween(inst: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(
		inst,
		TweenInfo.new(math.max(seconds, 0), style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tween:Play()
	return tween
end

--- Regenbogen-Farbverlauf (für Secret, Rainbow).
function Gui.rainbowSequence(offset: number?): ColorSequence
	local o = offset or 0
	local keys = {}
	for i = 0, 6 do
		local t = i / 6
		table.insert(keys, ColorSequenceKeypoint.new(t, Color3.fromHSV((t + o) % 1, 0.85, 1)))
	end
	return ColorSequence.new(keys)
end

--- Farbe heller (amount 0..1 Richtung Weiss).
function Gui.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Gui.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

--- Sekunden als Text: 0.8 -> "0,8 s", 75 -> "1:15".
function Gui.formatSeconds(seconds: number): string
	local s = math.max(seconds, 0)
	if s < 10 then
		return (string.gsub(string.format("%.1f s", s), "%.", ","))
	end
	local total = math.floor(s + 0.5)
	local minutes = total // 60
	local rest = total % 60
	if minutes >= 60 then
		return string.format("%d:%02d:%02d", minutes // 60, minutes % 60, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

local soundFolder: Folder? = nil

--- Spielt einen Sound aus Settings.sounds (leer = stumm). Nur lokal.
function Gui.playSound(key: string, volume: number?, pitch: number?)
	local id = (Settings.sounds :: any)[key]
	if type(id) ~= "string" or id == "" then
		return
	end
	if soundFolder == nil or soundFolder.Parent == nil then
		soundFolder = Gui.new("Folder", { Name = "DrawUISounds", Parent = SoundService })
	end
	local sound: Sound = Gui.new("Sound", {
		SoundId = id,
		Volume = (volume or 1) * Settings.soundVolume,
		PlaybackSpeed = pitch or 1,
		Parent = soundFolder,
	})
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(15, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

--- Kleine Aufräumhilfe: sammelt Verbindungen, Instanzen, Tweens und Funktionen.
export type Maid = {
	give: (self: Maid, item: any) -> any,
	clean: (self: Maid) -> (),
}

local MaidClass = {}
MaidClass.__index = MaidClass

function Gui.maid(): Maid
	return setmetatable({ _items = {} }, MaidClass) :: any
end

function MaidClass.give(self: any, item: any): any
	table.insert(self._items, item)
	return item
end

function MaidClass.clean(self: any)
	local items = self._items
	self._items = {}
	for index = #items, 1, -1 do
		local item = items[index]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			if item:IsA("Tween") then
				item:Cancel()
			end
			item:Destroy()
		elseif kind == "function" then
			local ok, err = pcall(item)
			if not ok then
				warn(`[DrawUI] Aufräumen: {err}`)
			end
		elseif kind == "thread" then
			pcall(task.cancel, item)
		end
	end
end

--- Einfaches Signal (Callbacks).
export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> { Disconnect: (any) -> () },
	Fire: (self: Signal, ...any) -> (),
}

function Gui.signal(): Signal
	local handlers: { [number]: (...any) -> () } = {}
	local nextId = 0
	local signal = {}
	function signal.Connect(_self: any, fn: (...any) -> ())
		nextId += 1
		local id = nextId
		handlers[id] = fn
		return {
			Disconnect = function()
				handlers[id] = nil
			end,
		}
	end
	function signal.Fire(_self: any, ...: any)
		for _, fn in handlers do
			task.spawn(fn, ...)
		end
	end
	return signal :: any
end

return Gui
