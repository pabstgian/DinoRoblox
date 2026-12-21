--!strict
-- Session graphics mode. A mode is ready as soon as the client starts.
-- Only a deliberate set() is an override. Input prompts and control sizes
-- continue using the actual input device independently of graphics quality.
local Input = game:GetService("UserInputService")
local DeviceMode = {}

export type Mode = "phone" | "pc"
type Listener = (Mode) -> ()

function DeviceMode.detected(): Mode
	if not Input.TouchEnabled then
		return "pc"
	end
	-- A tablet can have a keyboard or a trackpad attached. A touchscreen
	-- laptop with a full pointer/keyboard setup normally has no gyro.
	if not Input.KeyboardEnabled or Input.MouseEnabled == false or Input.GyroscopeEnabled then
		return "phone"
	end
	return "pc"
end

-- Sample once so touching a laptop screen or pairing a controller cannot
-- silently change the rendering budget during a fight.
local automatic: Mode = DeviceMode.detected()
local override: Mode? = nil
local changed: { Listener } = {}
local picked: { Listener } = {}
local revision = 0

function DeviceMode.get(): Mode
	return override or automatic
end

function DeviceMode.isPhone(): boolean
	return DeviceMode.get() == "phone"
end

-- Existing startup scripts use hasChosen() as a readiness gate. They can
-- proceed on Auto. Settings can distinguish it from an actual selection.
function DeviceMode.hasChosen(): boolean
	return true
end

function DeviceMode.hasExplicitChoice(): boolean
	return override ~= nil
end

local function subscribe(list: { Listener }, fn: Listener): () -> ()
	table.insert(list, fn)
	return function()
		local i = table.find(list, fn)
		if i then
			table.remove(list, i)
		end
	end
end

function DeviceMode.onChanged(fn: Listener): () -> ()
	return subscribe(changed, fn)
end

function DeviceMode.onChosen(fn: Listener): () -> ()
	-- Listeners can load after automatic detection. Replay once when the
	-- subscription is installed, unless superseded by a real selection.
	local unsubscribe = subscribe(picked, fn)
	local active, at = true, revision
	task.defer(function()
		if active and at == revision then
			fn(DeviceMode.get())
		end
	end)
	return function()
		active = false
		unsubscribe()
	end
end

local function apply(choice: Mode?)
	local before = DeviceMode.get()
	if choice == nil then
		automatic = DeviceMode.detected()
	end
	override = choice
	revision += 1
	local mode = DeviceMode.get()
	if before ~= mode then
		for _, fn in table.clone(changed) do
			task.spawn(fn, mode)
		end
	end
	for _, fn in table.clone(picked) do
		task.spawn(fn, mode)
	end
end

function DeviceMode.set(mode: Mode)
	if mode == "phone" or mode == "pc" then
		apply(mode)
	end
end

function DeviceMode.useAutomatic()
	apply(nil)
end

return DeviceMode
