--!strict
--[[
	VipBuilder – die VIP-Lounge (Gold und Purpur).

	Ein geschlossenes Haus: Der Eingang ist ein goldenes Tor (fest, kollidiert). Hinein kommt nur, wer den
	Gamepass "VipLounge" besitzt: Der Server prüft das beim Auslösen des Prompts
	(LobbyService, MonetizationService.ownsPass) und versetzt den Spieler zum Marker `VipInside`.
	Drinnen gibt es einen zweiten Prompt (Attribut LobbyAction = "VipExit"), der zum Marker
	`VipOutside` vor dem Tor zurückversetzt.

	Marker (unsichtbare Teile im Zonen-Model):
	  VipInside   Ziel für Besitzer (Mitte der Charakter-Hüfte, Blick in die Lounge)
	  VipOutside  Ziel beim Verlassen (vor dem Tor, Blick zur Mitte der Lobby)
	  VipExitAnchor  Anker des Austritts-Prompts
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)

local VipBuilder = {}

local V3 = Vector3.new
local NEON = Enum.Material.Neon

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local DETAIL = { collide = false, shadow = false }

--- Gold-Statue des Rex (DinoBuilder). Fehler (fehlendes Modell, API) lassen die Lounge ohne Statue.
local function buildStatue(ctx: Build.Ctx, cfg: any, pedestalTop: number)
	if not cfg.enabled then
		return
	end
	local ok, err = pcall(function()
		local DinoBuilder = require(
			ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript
		) :: any
		local model = DinoBuilder.build(cfg.dinoId, {
			variant = cfg.variant,
			scale = cfg.scale,
			detail = cfg.detail,
			animated = false,
			anchored = true,
			cframe = ctx.origin * CFrame.new(0, pedestalTop, 8),
			parent = ctx.parent,
		})
		model.Name = "VipStatue"
	end)
	if not ok then
		warn("[Lobby] VIP-Statue nicht gebaut: " .. tostring(err))
	end
end

function VipBuilder.build(ctx: Build.Ctx, def: any, info: any, config: any, rng: Random): Vector3?
	local c = config.colors
	local gold = c.gold
	local purple = rgb(88, 50, 130)
	local purpleDark = rgb(58, 30, 86)
	local velvet = rgb(130, 30, 70)
	local warm = rgb(255, 214, 130)

	-- Boden, Teppiche
	Build.box(ctx, "Floor", V3(0, 0, 0), V3(32, 0.6, 26), purpleDark)
	Build.box(ctx, "Carpet", V3(0, 0.6, 0), V3(6, 0.1, 22), rgb(150, 30, 60), nil, DETAIL)
	Build.box(ctx, "CarpetOutside", V3(0, 0, -18), V3(6, 0.3, 8), rgb(150, 30, 60), nil, { shadow = false })

	-- Wände und Dach
	Build.box(ctx, "WallFrontL", V3(-10.25, 0.6, -13.2), V3(11.5, 13.4, 1.6), purple)
	Build.box(ctx, "WallFrontR", V3(10.25, 0.6, -13.2), V3(11.5, 13.4, 1.6), purple)
	Build.box(ctx, "WallFrontTop", V3(0, 10.6, -13.2), V3(34, 3.4, 1.6), purple)
	Build.box(ctx, "WallBack", V3(0, 0.6, 13.2), V3(34, 13.4, 1.6), purple)
	for _, side in { -1, 1 } do
		Build.box(ctx, "WallSide", V3(16.2 * side, 0.6, 0), V3(1.6, 13.4, 26), purple)
		Build.box(ctx, "DoorPillar", V3(5.2 * side, 0.6, -13.2), V3(1.4, 11.4, 2), gold, nil, { reflectance = 0.15 })
	end
	Build.box(ctx, "Roof", V3(0, 14, 0), V3(36, 1.4, 28.4), purpleDark)

	-- Das Tor: fest verschlossen (Zutritt nur per Prompt und Server-Prüfung)
	local door = Build.box(ctx, "Door", V3(0, 0.6, -13.2), V3(9, 10, 0.5), gold, NEON, { transparency = 0.3, shadow = false })
	Build.light(door, gold, 26, 1.1)

	Build.sign(ctx, "Sign", V3(0, 10.9, -14.2), V3(16, 2.8, 0.4), rgb(36, 20, 54), {
		{ text = info.name, color = gold, weight = 1.9 },
		{ text = info.sub, color = rgb(235, 225, 250), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- Einrichtung: zwei Sofas, zwei Tische, vier Säulen, Kronleuchter
	for _, side in { -1, 1 } do
		Build.box(ctx, "CouchSeat", V3(12 * side, 0.7, 0), V3(4, 1.6, 9), velvet)
		Build.box(ctx, "CouchBack", V3(14.2 * side, 0.7, 0), V3(0.8, 3.6, 9), velvet)
		Build.box(ctx, "Table", V3(8 * side, 0.7, 0), V3(3, 1.2, 3), gold, nil, { reflectance = 0.15 })
		for _, z in { -10, 10 } do
			Build.box(ctx, "Column", V3(12.5 * side, 0.6, z), V3(2, 13.4, 2), gold, nil, { reflectance = 0.1 })
		end
	end
	local ring = Build.box(ctx, "ChandelierRing", V3(0, 11.6, 0), V3(6, 0.5, 6), gold, nil, { collide = false, shadow = false, reflectance = 0.2 })
	Build.light(ring, warm, 50, 1.6)
	for _, sx in { -2.2, 2.2 } do
		for _, sz in { -2.2, 2.2 } do
			Build.box(ctx, "ChandelierGem", V3(sx, 10.4, sz), V3(1.2, 1.2, 1.2), rgb(255, 236, 170), NEON, DETAIL)
		end
	end

	-- Sockel mit goldenem Rex
	Build.box(ctx, "PedestalBase", V3(0, 0.6, 8), V3(10, 0.6, 10), rgb(160, 120, 40))
	Build.box(ctx, "Pedestal", V3(0, 1.2, 8), V3(8, 1.4, 8), rgb(250, 246, 235))
	buildStatue(ctx, config.vip.statue, 2.6)

	Build.sign(ctx, "BackSign", V3(0, 5.5, 12.2), V3(14, 3, 0.4), rgb(36, 20, 54), {
		{ text = "VIP", color = gold, weight = 2 },
		{ text = "Danke für deine Unterstützung!", color = rgb(235, 225, 250), weight = 1, font = Enum.Font.GothamBold },
	}, { pixelsPerStud = 30 })

	-- Austritt: Fläche mit Prompt-Anker
	Build.box(ctx, "ExitPad", V3(0, 0.7, -9), V3(6, 0.15, 3), gold, NEON, { collide = false, shadow = false, transparency = 0.3 })
	local exitAnchor = Build.marker(ctx, "VipExitAnchor", V3(0, 2.2, -9), nil)
	local exitCfg = table.clone(config.prompt)
	exitCfg.name = "VipExitPrompt"
	local exitPrompt = Build.prompt(exitAnchor, config.text.vipExitObject, config.text.vipExitAction, exitCfg)
	exitPrompt:SetAttribute("LobbyAction", "VipExit")

	-- Ziele für das Versetzen (Hüfte des Charakters ca. 3.5 Studs über dem Boden)
	Build.marker(ctx, "VipInside", V3(0, 0.7 + 3.5, -6), V3(0, 4.2, 12))
	Build.marker(ctx, "VipOutside", V3(0, 0.3 + 3.5, -20), V3(0, 3.8, -60))
	return nil
end

return VipBuilder
