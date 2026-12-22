--!strict
--[[
	BattleUIController/Coach.luau – Kampf-Training im ersten Kampf (13.12.2026, Wunsch des Nutzers: "im Kampf noch
	zeigen, wie alles funktioniert: erst die normale Attacke mit 1, 2, 3, dann das Blocken (Q), dann die Super (R)").

	Läuft nur, wenn der Server es meldet (Battle.Started coach = true, BattleService/TutorialService.isFirstBattle).
	Texte und Zahlen: Config/Tutorial.luau, Tutorial.battleCoach. Eine Tafel rechts in der Kampf-Ansicht (Kit-Band
	"battle"), drei Lektionen nacheinander:
	  1 Angriff  bis battleCoach.attackRatings Kreise bewertet sind
	  2 Blocken  bis einmal geblockt wurde oder eine Vorwarnung vorbei ist (ohne Vorwarnung nach blockWaitSeconds)
	  3 Super    wartet auf die volle Leiste ("Jetzt drücken"), fertig sobald die Super ausgelöst ist
	init.luau meldet die Ereignisse (onPattern, onRating, onBlockWarning, onBlockPressed, onBlockResult, onSuper,
	onSuperUsed) und ruft update(now) jedes Bild. Die Tafel zeigt nur an, sie entscheidet nichts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript) :: any
local Settings = require(script.Parent:WaitForChild("Settings") :: ModuleScript) :: any

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tutorial") :: ModuleScript) :: any

local Theme = Kit.Theme
local TC = Theme.colors
local KH = Settings.kampf.hud

local Coach = {}
Coach.__index = Coach

local STAGES = { "attack", "block", "super" }

local function config(): any
	local c = TutorialConfig.battleCoach
	return if type(c) == "table" then c else {}
end

local function num(value: any, fallback: number): number
	return if type(value) == "number" and value == value then value else fallback
end

--- Kampf-Training für eine Kampf-Ansicht. startAt = Kampfbeginn (Server-Uhr); vorher bleibt die Tafel unsichtbar.
function Coach.new(startAt: number): any
	local cfg = config()
	local text = if type(cfg.text) == "table" then cfg.text else {}
	local self: any = setmetatable({}, Coach)
	self.cfg = cfg
	self.text = text
	self.startAt = startAt
	self.stageIndex = 1
	self.ratings = 0
	self.patternActive = false
	self.warningUntil = nil
	self.blockSeen = false
	self.blockWaitUntil = nil
	self.superFull = false
	self.nextStageAt = nil
	self.doneAt = nil
	self.closed = false

	local compact = Kit.isCompact()
	self.compact = compact
	local width = if compact then 230 else 320

	local frame: Frame = Kit.new("Frame", {
		Name = "BattleCoach",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = if compact then UDim2.new(1, -8, 0.46, 0) else UDim2.new(1, -16, 0.55, 0),
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
		ZIndex = 40,
		corner = 14,
		pad = { l = 12, r = 12, t = 10, b = 12 },
		list = { dir = "V", gap = 6, ha = "Center" },
	}, Kit.screen("battle"))
	Kit.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(TC.panelTop, TC.panelBottom),
	}, frame)
	Kit.new("UIStroke", { Color = TC.outline, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	self.scale = Kit.new("UIScale", { Scale = 1 }, frame)
	self.frame = frame

	local fullWidth = UDim2.new(1, 0, 0, 0)
	self.header = Kit.text({
		Name = "Header",
		text = "",
		font = "title",
		size = if compact then 12 else 14,
		color = TC.accent,
		Size = fullWidth,
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		ZIndex = 41,
	}, frame)
	self.title = Kit.text({
		Name = "Title",
		text = "",
		font = "title",
		size = if compact then 22 else 28,
		Size = fullWidth,
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		ZIndex = 41,
	}, frame)
	self.body = Kit.text({
		Name = "Body",
		text = "",
		size = if compact then 14 else 17,
		Size = fullWidth,
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 3,
		ZIndex = 41,
	}, frame)
	self.keys = Kit.text({
		Name = "Keys",
		text = "",
		font = "title",
		size = if compact then 14 else 17,
		color = TC.outline,
		textStroke = false,
		BackgroundColor3 = TC.accent,
		BackgroundTransparency = 0,
		Size = UDim2.fromOffset(0, if compact then 24 else 30),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 4,
		ZIndex = 41,
		corner = 8,
		pad = { l = 10, r = 10 },
	}, frame)
	Kit.new("UIStroke", { Color = TC.outline, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, self.keys)
	self.status = Kit.text({
		Name = "Status",
		text = "",
		font = "title",
		size = if compact then 17 else 22,
		Size = fullWidth,
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		LayoutOrder = 5,
		ZIndex = 41,
	}, frame)
	self.statusScale = Kit.new("UIScale", { Scale = 1 }, self.status)

	self:_render()
	return self
end

function Coach:_stage(): string
	return STAGES[self.stageIndex] or "done"
end

--- Nächste Lektion nach kurzem Lob (praiseSeconds), nach der letzten der Schluss-Text.
function Coach:_complete(now: number, message: string?)
	if self.nextStageAt ~= nil or self.doneAt ~= nil then
		return
	end
	self.praise = message or self.text.praise or ""
	if self.stageIndex >= #STAGES then
		self.stageIndex = #STAGES + 1
		self.doneAt = now + num(self.cfg.doneSeconds, 3.5)
	else
		self.nextStageAt = now + num(self.cfg.praiseSeconds, 1.4)
	end
	self:_render()
end

function Coach:_render()
	local t = self.text
	local stage = self:_stage()
	if stage == "done" then
		self.header.Text = t.header or ""
		self.title.Text = t.done or ""
		self.title.TextColor3 = TC.check
		self.body.Visible = false
		self.keys.Visible = false
		self.status.Visible = false
		return
	end
	self.header.Text = string.format("%s · %s", t.header or "", string.format(t.stepOf or "%d/3", self.stageIndex))
	self.body.Visible = true
	self.keys.Visible = not Kit.isTouch() -- am Handy gibt es keine Tasten
	self.status.Visible = true
	local status, statusColor = "", TC.text
	if self.nextStageAt ~= nil then
		status, statusColor = self.praise or "", TC.check
	end
	if stage == "attack" then
		self.title.Text = t.attackTitle or ""
		self.title.TextColor3 = TC.accent
		self.body.Text = t.attackBody or ""
		self.keys.Text = t.attackKeys or ""
		if self.nextStageAt == nil then
			local need = math.max(1, math.floor(num(self.cfg.attackRatings, 3)))
			status = string.format(t.attackProgress or "%d/%d", math.min(self.ratings, need), need)
		end
	elseif stage == "block" then
		self.title.Text = t.blockTitle or ""
		self.title.TextColor3 = KH.block
		self.body.Text = t.blockBody or ""
		self.keys.Text = t.blockKeys or ""
		if self.nextStageAt == nil and self.warningUntil ~= nil then
			status, statusColor = t.blockNow or "", KH.block
		end
	elseif stage == "super" then
		self.title.Text = t.superTitle or ""
		self.title.TextColor3 = KH.superFull
		self.body.Text = t.superBody or ""
		self.keys.Text = t.superKeys or ""
		if self.nextStageAt == nil and self.superFull then
			status, statusColor = t.superNow or "", KH.superFull
		end
	end
	self.status.Text = status
	self.status.TextColor3 = statusColor
	self.status.Visible = status ~= ""
end

---------------------------------------------------------------------------
-- Ereignisse (von init.luau)
---------------------------------------------------------------------------

--- Eigene Kombo-Kreise erscheinen.
function Coach:onPattern()
	self.patternActive = true
end

--- Ein eigener Kreis wurde bewertet (egal wie gut).
function Coach:onRating(now: number)
	if self:_stage() ~= "attack" or self.nextStageAt ~= nil then
		return
	end
	self.ratings += 1
	if self.ratings >= math.max(1, math.floor(num(self.cfg.attackRatings, 3))) then
		self:_complete(now)
	else
		self:_render()
	end
end

--- Vorwarnung: der Gegner greift den Spieler mit seiner Spezial-Attacke an (Einschlag impactAt).
function Coach:onBlockWarning(now: number, impactAt: number)
	if self:_stage() ~= "block" or self.nextStageAt ~= nil then
		return
	end
	self.warningUntil = math.max(impactAt, now) + 0.35
	self:_render()
end

--- Spieler hat BLOCK gedrückt (Knopf oder Taste Q).
function Coach:onBlockPressed()
	if self:_stage() == "block" and self.warningUntil ~= nil then
		self.blockSeen = true
	end
end

--- Antwort des Servers auf einen Block.
function Coach:onBlockResult(now: number, success: boolean)
	if self:_stage() ~= "block" or self.warningUntil == nil then
		return
	end
	self.warningUntil = nil
	self:_complete(now, if success then nil else self.text.blockMissed)
end

--- Neuer Stand der eigenen Super-Leiste.
function Coach:onSuper(value: number, maxCharge: number)
	local full = value >= maxCharge
	if full ~= self.superFull then
		self.superFull = full
		self:_render()
	end
end

--- Die eigene Super wurde ausgelöst.
function Coach:onSuperUsed(now: number)
	self.superFull = false
	if self:_stage() == "super" then
		self:_complete(now)
	end
end

---------------------------------------------------------------------------
-- Jedes Bild
---------------------------------------------------------------------------

function Coach:update(now: number)
	if self.closed then
		return
	end
	self.frame.Visible = now >= self.startAt
	if not self.frame.Visible then
		return
	end
	local stage = self:_stage()
	-- Lob vorbei: nächste Lektion
	if self.nextStageAt ~= nil and now >= self.nextStageAt then
		self.nextStageAt = nil
		self.stageIndex += 1
		self.warningUntil = nil
		stage = self:_stage()
		if stage == "block" then
			self.blockWaitUntil = now + num(self.cfg.blockWaitSeconds, 20)
		end
		self:_render()
	end
	if stage == "done" then
		if self.doneAt ~= nil and now >= self.doneAt then
			self:destroy()
		end
		return
	end
	if stage == "block" and self.nextStageAt == nil then
		if self.warningUntil ~= nil and now >= self.warningUntil then
			-- Vorwarnung vorbei ohne Antwort auf einen Block: trotzdem weiter
			self.warningUntil = nil
			self:_complete(now, if self.blockSeen then nil else self.text.blockMissed)
		elseif self.warningUntil == nil and self.blockWaitUntil ~= nil and now >= self.blockWaitUntil then
			self:_complete(now, "")
		end
	end
	-- Pulsieren, solange der Spieler jetzt etwas tun soll
	local urgent = (stage == "block" and self.warningUntil ~= nil) or (stage == "super" and self.superFull)
	if urgent and self.nextStageAt == nil then
		local s = 1 + 0.06 * math.sin(now * 10)
		self.scale.Scale = s
		self.statusScale.Scale = 1 + 0.08 * math.sin(now * 10)
	else
		self.scale.Scale = 1
		self.statusScale.Scale = 1
	end
end

--- Kampf vorbei: Tafel weg.
function Coach:destroy()
	if self.closed then
		return
	end
	self.closed = true
	self.frame:Destroy()
end

return Coach
