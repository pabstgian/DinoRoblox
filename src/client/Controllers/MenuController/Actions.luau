--!nonstrict
--[[
	MenuController/Actions.luau – Aktionen auf einem Dino (Agent 28).

	Alle Aktionen sind nur Anfragen an den Server (Remotes aus docs/systeme/Inventory.md, Leveling.md, Companions.md,
	Matchmaking.md/Battle). Der Server prüft alles; der Client zeigt Bestätigungen und das Ergebnis.

	    local actions = Actions.new(ctx)
	    actions.sell(dino)                -- Bestätigungsdialog, dann Inventory.Sell
	    actions.fossilize(dino)           -- Leveling.PrepareFossilize -> Dialog -> ConfirmFossilize
	    actions.toggleCompanion(dino)     -- Companion.Equip / Unequip
	    actions.setLocked(dino, true)     -- Inventory.SetLocked
	    actions.setFavorite(dino, true)   -- Inventory.SetFavorite
	    actions.addToTeam(dino)           -- Battle.SetTeam (hinten anhängen)
	    actions.removeFromTeam(dino)
	    actions.setTeam(uids)             -- Battle.SetTeam, Rückgabe (ok, Text)

	Phase 2 UI (Agent INVENTAR, 09.12.2026): Bestätigungen und Hinweise im neuen Stil (UIStyle/Screens/Inventar/Dialog,
	Band "dialogs", Tafel wächst mit dem Text). APIs unverändert.
]]

local Remotes = require(script.Parent.Remotes)
local State = require(script.Parent.State)
local Util = require(script.Parent.Util)
local DinoInfo = require(script.Parent.DinoInfo)
local Dialog = require(script.Parent.Parent.Parent.UIStyle.Screens.Inventar.Dialog)

local Actions = {}

--- Ab dieser Seltenheit-Stufe warnt der Verkaufsdialog deutlicher (1 = Gewöhnlich ... 7 = Secret). OFFEN.
local SELL_WARN_RARITY_ORDER = 4
--- Teamgrösse (Battle.teamSize = 3). Der Server prüft die Grenze, das ist nur für Hinweise.
local TEAM_SIZE = 3

function Actions.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local actions = {}

	local function dinoLabel(dino): string
		local name = dino.name or Kit.dinoName(dino.dinoId or "")
		return `{name} (Lv {dino.level or 1})`
	end

	---------------------------------------------------------------------------
	-- Verkaufen
	---------------------------------------------------------------------------
	function actions.sell(dino)
		if dino == nil then
			return
		end
		if dino.sellable == false then
			Kit.toast(DinoInfo.blockSentence(dino.name or Kit.dinoName(dino.dinoId or ""), dino.blockReason), "warning")
			return
		end
		task.spawn(function()
			local total: number = dino.sellPrice or 0
			-- Münzen-Wirtschaft 08.12.2026: Verkauf bringt Münzen (PreviewSell.currencyName = "Münzen").
			local _, currencyName = State.getCoins()
			local ok, preview = Remotes.invoke("Inventory", "PreviewSell", "uids", { dino.uid })
			if ok and type(preview) == "table" then
				if (preview.count or 0) <= 0 then
					Kit.toast(DinoInfo.blockSentence(dino.name or Kit.dinoName(dino.dinoId or ""), dino.blockReason), "warning")
					return
				end
				total = tonumber(preview.total) or total
				if type(preview.currencyName) == "string" then
					currencyName = preview.currencyName
				end
			end
			-- Preis 0 (Gewöhnlich bis Selten): Verkauf bleibt erlaubt, macht nur Platz frei.
			local lines = if total > 0
				then { `{dinoLabel(dino)} verkaufen?`, `Du bekommst dafür {Theme.emoji("coins")} {Kit.fmt.int(total)} {currencyName}.` }
				else { `{dinoLabel(dino)} freigeben?`, `Dafür gibt es keine {currencyName}, aber du machst einen Platz frei.` }
			if dino.variant and dino.variant ~= "None" then
				table.insert(lines, `Achtung: Die Variante {Theme.variantName(dino.variant)} bekommst du nur aus Eiern.`)
			elseif (dino.rarityOrder or Theme.rarityOrder(dino.rarity)) >= SELL_WARN_RARITY_ORDER then
				table.insert(lines, "Achtung: Das ist ein seltener Dino.")
			end
			if dino.fossilized then
				table.insert(lines, "Achtung: Dieser Dino ist fossilisiert.")
			end
			if (dino.level or 1) > 1 then
				table.insert(lines, "Sein Level geht verloren.")
			end
			table.insert(lines, "Das kann nicht rückgängig gemacht werden.")
			Dialog.open({
				name = "SellDino",
				title = if total > 0 then "VERKAUFEN" else "FREIGEBEN",
				icon = "sell",
				family = "progress",
				lines = lines,
				yes = { text = if total > 0 then "Verkaufen" else "Freigeben", color = "deny", icon = "sell", sound = "sell" },
				no = { text = "Abbrechen", color = "info" },
				onYes = function()
					Remotes.fire("Inventory", "Sell", { dino.uid })
				end,
			})
		end)
	end

	---------------------------------------------------------------------------
	-- Fossilisieren
	---------------------------------------------------------------------------
	function actions.fossilize(dino)
		if dino == nil then
			return
		end
		task.spawn(function()
			local ok, response = Remotes.invoke("Leveling", "PrepareFossilize", dino.uid)
			if not ok or type(response) ~= "table" then
				Kit.toast("Fossilisieren ist gerade nicht möglich.", "error")
				return
			end
			if response.ok ~= true then
				Dialog.alert({
					title = "FOSSIL",
					icon = "currency",
					text = Util.messageOf(response, "Fossilisieren ist gerade nicht möglich."),
				})
				return
			end
			local token = response.token
			Dialog.open({
				name = "Fossilize",
				title = string.upper(tostring(response.title or "Fossilisieren?")),
				icon = "currency",
				family = "economy",
				lines = response.lines or { `{dinoLabel(dino)} wird fossilisiert.` },
				yes = { text = response.confirmText or "Fossilisieren", color = "amber", icon = "check", width = 240 },
				no = { text = response.cancelText or "Abbrechen", color = "deny" },
				onYes = function()
					task.spawn(function()
						local ok2, result = Remotes.invoke("Leveling", "ConfirmFossilize", dino.uid, token)
						if ok2 and type(result) == "table" and result.ok == true then
							Kit.toast(Util.messageOf(result, "Dino fossilisiert!"), "success", 5)
							-- Sound (SoundController, Config/Sounds "fossilize")
							if type(ctx.callController) == "function" then
								ctx.callController("SoundController", "play", "fossilize")
							end
						else
							Dialog.alert({
								title = "FOSSIL",
								icon = "currency",
								text = Util.messageOf(result, "Fossilisieren ist gerade nicht möglich."),
							})
						end
					end)
				end,
			})
		end)
	end

	---------------------------------------------------------------------------
	-- Pets
	---------------------------------------------------------------------------
	function actions.toggleCompanion(dino)
		if dino == nil then
			return
		end
		task.spawn(function()
			local equip = not dino.companion
			local ok, success, code, text = Remotes.invoke("Companion", if equip then "Equip" else "Unequip", dino.uid)
			if ok and success == true then
				local name = dino.name or Kit.dinoName(dino.dinoId or "")
				Kit.toast(if equip then `{name} ist jetzt dein Pet.` else `{name} wartet jetzt im Inventar.`, "success")
			else
				Kit.toast(if type(text) == "string" and text ~= "" then text else "Das geht gerade nicht.", "warning")
			end
		end)
	end

	function actions.setLocked(dino, locked: boolean)
		if dino == nil then
			return
		end
		Remotes.fire("Inventory", "SetLocked", dino.uid, locked)
	end

	function actions.setFavorite(dino, favorite: boolean)
		if dino == nil then
			return
		end
		Remotes.fire("Inventory", "SetFavorite", dino.uid, favorite)
	end

	---------------------------------------------------------------------------
	-- Team
	---------------------------------------------------------------------------

	--- Team speichern. Rückgabe (ok, Text). Antwort wird in State übernommen.
	function actions.setTeam(uids)
		local ok, response = Remotes.invoke("Battle", "SetTeam", uids)
		if ok and type(response) == "table" and response.ok == true then
			State.applyTeam(response)
			return true, response.teamMessage
		end
		return false, Util.messageOf(response, "Das Team konnte nicht gespeichert werden.")
	end

	function actions.addToTeam(dino)
		if dino == nil then
			return
		end
		local team = State.get("team") or {}
		if table.find(team, dino.uid) then
			return
		end
		if #team >= TEAM_SIZE then
			Kit.toast("Dein Team ist voll. Tausche im Team-Fenster einen Dino aus.", "warning")
			if ctx.open then
				ctx.open("Team", { tab = "team", pick = dino.uid })
			end
			return
		end
		local list = table.clone(team)
		table.insert(list, dino.uid)
		task.spawn(function()
			local ok, text = actions.setTeam(list)
			if not ok then
				Kit.toast(text or "Das Team konnte nicht gespeichert werden.", "warning")
			end
		end)
	end

	function actions.removeFromTeam(dino)
		if dino == nil then
			return
		end
		local team = State.get("team") or {}
		local index = table.find(team, dino.uid)
		if not index then
			return
		end
		local list = table.clone(team)
		table.remove(list, index)
		task.spawn(function()
			local ok, text = actions.setTeam(list)
			if not ok then
				Kit.toast(text or "Das Team konnte nicht gespeichert werden.", "warning")
			end
		end)
	end

	return actions
end

return Actions
