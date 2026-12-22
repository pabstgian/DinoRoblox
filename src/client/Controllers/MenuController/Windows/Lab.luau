--!nonstrict
--[[
	Windows/Lab.luau – Hybrid-Fuser (Menü am Fuser-Gerät in der Lobby) im Stil «Sonniges Urzeittal»
	(Phase 2 UI, 09.12.2026, Agent REBIRTH). Vorher: DNA-Labor (Agent 28).

	Aufbau (Tafel mit blauer Kopfleiste, Theme.menuFamily.Fuser = "collect", DNA-Icon schräg):
	  links  Bühne: [Dino 1] + [Partner] -> [Hybrid]. Leere Plätze sind Kit.slot ("+"), gefüllte Plätze Kit.card.
	         Der Hybrid ist eine Karte mit Strahlen; noch nicht entdeckt = dunkle Silhouette mit "?" und "???".
	         Darunter Name, "Beide Dinos werden verbraucht" (bzw. Sperrgrund in Rot), unten "Du hast ..." und der
	         grüne Knopf "Kaufen" mit dem Fossilien-Preis in der Pille.
	  rechts Liste (Kit.grid mit Kit.card): Schritt 1 alle eigenen Dinos, die in irgendeinem Rezept vorkommen
	         (mit passendem Partner im Inventar zuerst). Ist Dino 1 gewählt, zeigt die Liste NUR Partner, die mit ihm
	         einen Hybriden ergeben. Gibt es keinen: freundlicher Hinweis, welche Arten fehlen.
	Klick auf einen gefüllten Platz (oder die gewählte Karte) nimmt den Dino wieder heraus.

	Der Server entscheidet alles mit Wert: Lab.Preview (Hybrid, Preis, Warnungen, Sperrgründe, previewKey),
	Lab.Fuse(uidA, uidB, previewKey). Die Rezept-Tabelle (Config.Hybrids) filtert hier nur die Liste.
	Hohe Warnungen (z. B. Dino im Team) fragen vorher mit Kit.confirm nach.
	Fusions-Animation: UIStyle/Screens/Rebirth/FuseFx.luau (einfache Fassung; Haken FuseFx.custom für die grosse
	Animation später).

	Remotes: Lab.GetInfo, Lab.Preview, Lab.Fuse, Lab.Fused (dedupliziert über fusionNumber).
	Öffnen: ctx.open("Lab"). API: open, close, isOpen.
	Bild ohne Studio: tools/uiview/neu/screens_rebirth.py (fuser, fuser_partner, fuser_fusion).
]]

local UIStyle = script.Parent.Parent.Parent.Parent:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local FuseFx = require(UIStyle:WaitForChild("Screens"):WaitForChild("Rebirth"):WaitForChild("FuseFx") :: ModuleScript)

-- Offene Werte (virtuelle Pixel, leicht änderbar). "Compact" = Handy quer (Kit.isCompact).
local SETTINGS = {
	size = Vector2.new(780, 500), -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	--- Breite der linken Spalte (Bühne, Infos, Knopf).
	stageWidth = 470, -- 15.12.2026: vorher 516 (Platz für 2 Spalten in der Liste)
	stageWidthCompact = 352,
	--- Karten der Bühne (Eltern und Hybrid gleich gross, der Hybrid hat Strahlen).
	card = Vector2.new(124, 154), -- 15.12.2026: vorher 140 x 174
	cardCompact = Vector2.new(88, 110),
	glyphWidth = 30,
	glyphWidthCompact = 24,
	stagePad = 10,
	stagePadCompact = 6,
	columnGap = 12,
	columnGapCompact = 8,
	listTitleHeight = 26,
	listTitleHeightCompact = 20,
	--- 16.12.2026 (Wunsch des Nutzers): kleine Leiste "Benötigt:" über der Liste (Bild + Name der Partner-Arten)
	needHeight = 98, -- 16.12.2026 (Wunsch des Nutzers): grösser (vorher 74 / 56)
	needHeightCompact = 72,
	needCard = Vector2.new(58, 70),
	needCardCompact = Vector2.new(40, 48),
	needItemWidth = 92, -- Bild oben, Name darunter
	needItemWidthCompact = 68,
	needMax = 6,
	buttonSize = Vector2.new(220, 52),
	buttonSizeCompact = Vector2.new(170, 44),
	pillSpace = 13,
	--- 19.12.2026 (Wunsch des Nutzers): Sortier-Knopf in der Kopfleiste
	sortSize = Vector2.new(168, 42),
	sortSizeCompact = Vector2.new(134, 36),
	--- Wartezeit nach einer Inventar-Änderung, bevor die Vorschau neu gefragt wird.
	previewDelay = 0.4,
	texts = {
		title = "Hybrid-Fuser",
		buy = "Buy",
		consumes = "Both dinos will be used up",
		pickFirst = "Choose your first dino",
		pickPartner = "Choose a partner",
		listFirst = "Your Dinos",
		listPartner = "Matches %s",
		sortRarity = "Rarest",
		sortStrength = "Strongest",
		checking = "The Fuser is checking ...",
		noHybrid = "These two don't make a hybrid.",
		unreachable = "The Fuser can't be reached right now.",
		emptyFirst = "You don't have a dino that fits a hybrid yet. Open eggs in the shop!",
		--- Nennt nur die Zahl der fehlenden Arten, keine Namen (Rezepte zeigt erst die Vorschau, docs/systeme/Lab.md).
		-- 15.12.2026 (Wunsch des Nutzers): Partner mit Namen nennen (vorher nur die Zahl der Arten)
		-- 15.12.2026 (Wunsch des Nutzers): kurz "<Dino> benötigt" plus Karte des fehlenden Partners in der Liste
		needed = "%s needed",
		needLabel = "Needed:",
		needs = "Needed: %s",
		needsOne = "%s needed",
		noPartnerShort = "No matching partner in your inventory.",
		-- 16.12.2026 (Wunsch des Nutzers): ohne passenden Partner bleibt die Liste leer und nennt, was fehlt
		noPartner = "You don't have a %s.",
		nameOr = " or ",
		hidden = "???",
		have = "You have",
		confirmTitle = "ARE YOU SURE?",
		confirmYes = "Yes, fuse",
		changed = "A dino has changed. Please check the preview again.",
		hybridsCannot = "Hybrids can't be fused again.",
	},
}

return function(ctx)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local OldKit = ctx.Kit -- Toasts (Band 100) und Dino-Namen
	local HybridsConfig = ctx.Config.Hybrids
	local DragonsConfig = (require :: any)(game:GetService("ReplicatedStorage").Shared.Config.Dragons) -- 22.12.2026: Hybrid-Drachen
	local T = SETTINGS.texts

	local handle = {}
	local panel = nil
	local compact = false
	local built = false

	local slotUids: { string? } = { nil, nil }
	local preview = nil
	local previewError: string? = nil
	local previewLoading = false
	local previewToken = 0
	local info = nil -- Lab.GetInfo
	local fusing = false
	local lastShownFusion = nil

	-- Aufbau-Teile
	local places = {} -- [1], [2], [3] = { holder, slot, card }
	local nameLabel, lineLabel, haveLabel, buyButton
	local listTitle, grid, hintLabel
	local needStrip, needRow, listField, listTitleH, needH -- 16.12.2026

	---------------------------------------------------------------------------
	-- Hilfen
	---------------------------------------------------------------------------
	local function toast(text: string, kind: string?)
		if OldKit and type(OldKit.toast) == "function" then
			OldKit.toast(text, kind or "warning")
		end
	end

	local function dinoName(id: string): string
		if OldKit and type(OldKit.dinoName) == "function" then
			return OldKit.dinoName(id)
		end
		return id
	end

	local function nameOf(dino): string
		return tostring(dino.name or dinoName(dino.dinoId or "?"))
	end

	local function red(): Color3
		return Kit.tabColors("deny").top
	end

	local function setPill(candy, text: string)
		local pill = candy.button:FindFirstChild("Pill")
		local price = pill and pill:FindFirstChild("Price")
		if price and price:IsA("TextLabel") then
			price.Text = text
		end
	end

	--- Rezept-Partner je Art: partners[artA][artB] = Hybrid (nur zum Filtern, der Server entscheidet).
	local partners: { [string]: { [string]: any } } = {}
	for _, list in { HybridsConfig.list, DragonsConfig.fusions } do
		for _, def in list do
			local p = def.parents
			if type(p) == "table" and p[1] and p[2] and p[1] ~= p[2] then
				partners[p[1]] = partners[p[1]] or {}
				partners[p[2]] = partners[p[2]] or {}
				partners[p[1]][p[2]] = def
				partners[p[2]][p[1]] = def
			end
		end
	end

	--- 15.12.2026: Namen der Partner-Arten eines Dinos (eigene zuerst), höchstens 6, Rest als "+N".
	local function partnerText(dino): (string?, number)
		local list = partners[dino.dinoId]
		if list == nil then
			return nil, 0
		end
		local owned: { [string]: boolean } = {}
		for _, d in State.getDinos() do
			if not d.isHybrid and d.uid ~= dino.uid then
				owned[d.dinoId] = true
			end
		end
		local entries = {}
		for other in list do
			table.insert(entries, { name = dinoName(other), has = owned[other] == true })
		end
		table.sort(entries, function(x, y)
			if x.has ~= y.has then
				return x.has
			end
			return x.name < y.name
		end)
		local parts = {}
		for index, entry in entries do
			if index > 6 then
				table.insert(parts, `+{#entries - 6}`)
				break
			end
			table.insert(parts, entry.name)
		end
		return table.concat(parts, ", "), #entries
	end

	local gameData = nil
	local function loadGameData()
		if gameData == nil then
			local ok, result = pcall(function()
				return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Data") :: ModuleScript)
			end)
			gameData = if ok and type(result) == "table" then result else false
		end
	end

	--- 19.12.2026 (Wunsch des Nutzers): Liste nach Seltenheit oder nach Stärke sortieren (Knopf in der Kopfleiste).
	--- Stärke = Kampfwert wie die Sortierung "Beste" im Inventar (Windows/Inventory ratingOf).
	local sortByStrength = false
	local ratings: { [string]: number } = {}
	local function strengthOf(d): number
		local key = `{d.uid}|{d.level}|{d.variant}|{d.fossilized}|{d.egg}`
		local cached = ratings[key]
		if cached then
			return cached
		end
		loadGameData()
		local rating = 0
		if gameData then
			local ok, value = pcall(gameData.getCombatRating, d.dinoId, d.level, d.variant, d.fossilized == true)
			rating = if ok and type(value) == "number" then value else 0
			local okFactor, factor = pcall(gameData.getDinoStatFactor or gameData.getStageStatFactor, d.dinoId, d.egg)
			if okFactor and type(factor) == "number" and factor > 0 then
				rating *= factor ^ 3
			end
		end
		ratings[key] = rating
		return rating
	end

	local function rarityOf(id: string): string
		loadGameData()
		local rarity = gameData and type(gameData.getRarity) == "function" and gameData.getRarity(id)
		return if type(rarity) == "string" then rarity else "Common"
	end

	local function canPair(a, b): boolean
		if a == nil or b == nil or a.uid == b.uid or a.isHybrid or b.isHybrid then
			return false
		end
		return (HybridsConfig.getHybridFor(a.dinoId, b.dinoId) or DragonsConfig.getHybridFor(a.dinoId, b.dinoId)) ~= nil
	end

	local function cardItem(dino, selected: boolean?)
		return {
			uid = dino.uid,
			dinoId = dino.dinoId,
			name = nameOf(dino),
			rarity = dino.rarity,
			variant = dino.variant,
			level = dino.level,
			selected = selected == true,
			dino = dino,
		}
	end

	local function balance(): number
		if preview and preview.currencyBalance then
			return preview.currencyBalance
		elseif info and info.currencyBalance then
			return info.currencyBalance
		end
		return (State.getCurrency())
	end

	---------------------------------------------------------------------------
	-- Vorschau (Server)
	---------------------------------------------------------------------------
	local render -- vorwärts

	local function requestPreview()
		previewToken += 1
		local mine = previewToken
		preview = nil
		previewError = nil
		if slotUids[1] == nil or slotUids[2] == nil then
			previewLoading = false
			render()
			return
		end
		previewLoading = true
		render()
		local uidA, uidB = slotUids[1], slotUids[2]
		task.spawn(function()
			local ok, response = Remotes.invoke("Lab", "Preview", uidA, uidB)
			if mine ~= previewToken then
				return
			end
			previewLoading = false
			if ok and type(response) == "table" then
				if response.ok == true then
					preview = response
				else
					previewError = Util.messageOf(response, T.unreachable)
				end
			else
				previewError = T.unreachable
			end
			render()
		end)
	end

	local function setSlot(index: number, uid: string?)
		slotUids[index] = uid
		if index == 1 and uid == nil then
			slotUids[2] = nil
		end
		if grid then
			grid.scrollToTop()
		end
		requestPreview()
	end

	local function onPick(item)
		local dino = item and item.dino
		if dino == nil or fusing then
			return
		end
		if dino.isHybrid then
			toast(T.hybridsCannot)
			return
		end
		if slotUids[1] == dino.uid then
			setSlot(1, nil)
		elseif slotUids[2] == dino.uid then
			setSlot(2, nil)
		elseif slotUids[1] == nil then
			setSlot(1, dino.uid)
		else
			setSlot(2, dino.uid) -- ersetzt einen gewählten Partner
		end
	end

	---------------------------------------------------------------------------
	-- Fusion
	---------------------------------------------------------------------------
	local function onFused(result)
		if type(result) ~= "table" or result.ok ~= true or type(result.hybrid) ~= "table" then
			return
		end
		if result.fusionNumber ~= nil and result.fusionNumber == lastShownFusion then
			return
		end
		lastShownFusion = result.fusionNumber
		fusing = false
		-- Startpunkte und Karten der Eltern für die Animation merken, dann leeren
		local fromA = places[1] and places[1].card.button
		local fromB = places[2] and places[2].card.button
		local itemA = places[1] and places[1].card.get()
		local itemB = places[2] and places[2].card.get()
		slotUids = { nil, nil }
		preview = nil
		previewError = nil
		if info and result.currencyBalance then
			info.currencyBalance = result.currencyBalance
		end
		task.spawn(State.refreshInventory)
		if handle.isOpen() then
			FuseFx.play({
				parent = panel.holder,
				width = panel.size().X,
				fromA = fromA,
				fromB = fromB,
				itemA = itemA,
				itemB = itemB,
				hybrid = result.hybrid,
				firstTime = result.firstTime == true,
				newLexiconEntry = result.newLexiconEntry == true,
				onDone = function()
					if handle.isOpen() then
						render()
					end
				end,
			})
			render()
		else
			toast(`{tostring(result.hybrid.name or "Hybrid")} is ready!`, "success")
		end
	end

	local function sendFuse()
		if fusing or preview == nil then
			return
		end
		local uidA, uidB, key = slotUids[1], slotUids[2], preview.previewKey
		fusing = true
		render()
		task.spawn(function()
			local ok, result = Remotes.invoke("Lab", "Fuse", uidA, uidB, key)
			if ok and type(result) == "table" and result.ok == true then
				onFused(result)
				return
			end
			fusing = false
			if ok and type(result) == "table" then
				if type(result.preview) == "table" then
					preview = result.preview
					toast(T.changed)
				else
					toast(Util.messageOf(result, T.unreachable), "error")
				end
			else
				toast(T.unreachable, "error")
			end
			render()
		end)
	end

	local function onBuy()
		if fusing then
			return
		end
		if preview == nil or preview.canFuse ~= true then
			local reason = previewError
				or (preview and preview.blockers and preview.blockers[1] and preview.blockers[1].text)
				or (preview and preview.message)
				or (if slotUids[1] == nil then T.pickFirst else T.pickPartner)
			toast(tostring(reason))
			return
		end
		local high = {}
		for _, warning in preview.warnings or {} do
			if warning.severity == "high" then
				table.insert(high, tostring(warning.text))
			end
		end
		if #high == 0 then
			sendFuse()
			return
		end
		local a, b = State.getDino(slotUids[1]), State.getDino(slotUids[2])
		local loses = {}
		for _, d in { a, b } do
			if d then
				table.insert(loses, `{nameOf(d)} (Lv {d.level or 1})`)
			end
		end
		table.insert(loses, `{Kit.integer(preview.cost or 0)} {preview.currencyName or "Fossilien"}`)
		local hybrid = preview.hybrid or {}
		local discovered = if hybrid.discovered ~= nil then hybrid.discovered else not hybrid.firstTime
		Kit.confirm({
			title = T.confirmTitle,
			text = table.concat(high, " "),
			loses = loses,
			keeps = { if discovered then tostring(hybrid.name or "Hybrid") else "New hybrid" },
			yesText = T.confirmYes,
			yesColor = "confirm",
			family = Theme.menuFamily.Fuser,
			icon = "dna",
			onYes = sendFuse,
		})
	end

	---------------------------------------------------------------------------
	-- Anzeigen
	---------------------------------------------------------------------------
	local function showPlace(index: number, item, icon: string?)
		local place = places[index]
		if item then
			place.slot.button.Visible = false
			place.card.button.Visible = true
			place.card.set(item)
		else
			place.card.button.Visible = false
			place.slot.button.Visible = true
			place.slot.setIcon(icon)
		end
	end

	local function listItems(): ({ any }, string?)
		local all = State.getWorldDinos() -- 22.12.2026: Drachenwelt nur Drachen, sonst nur Dinos (wie das Inventar)
		local a = if slotUids[1] then State.getDino(slotUids[1]) else nil
		local items = {}
		if a == nil then
			-- Schritt 1: Arten, die in einem Rezept vorkommen; mit Partner im Inventar zuerst
			local owned: { [string]: number } = {}
			for _, d in all do
				if not d.isHybrid then
					owned[d.dinoId] = (owned[d.dinoId] or 0) + 1
				end
			end
			local list = {}
			for _, d in all do
				if not d.isHybrid and partners[d.dinoId] then
					local has = false
					for other in partners[d.dinoId] do
						if (owned[other] or 0) > 0 then
							has = true
							break
						end
					end
					table.insert(list, { dino = d, has = has })
				end
			end
			-- 15.12.2026 (Wunsch des Nutzers): höchste Seltenheit immer oben, dann mit Partner im Inventar, dann Level
			Util.sortStable(list, function(x, y)
				if sortByStrength and strengthOf(x.dino) ~= strengthOf(y.dino) then
					return strengthOf(x.dino) > strengthOf(y.dino)
				end
				if (x.dino.rarityOrder or 0) ~= (y.dino.rarityOrder or 0) then
					return (x.dino.rarityOrder or 0) > (y.dino.rarityOrder or 0)
				end
				if x.has ~= y.has then
					return x.has
				end
				return (x.dino.level or 1) > (y.dino.level or 1)
			end)
			for _, row in list do
				table.insert(items, cardItem(row.dino))
			end
			return items, if #items == 0 then T.emptyFirst else nil
		end
		-- Schritt 2: nur passende Partner
		local list = {}
		for _, d in all do
			if canPair(a, d) then
				table.insert(list, d)
			end
		end
		Util.sortStable(list, function(x, y)
			if sortByStrength and strengthOf(x) ~= strengthOf(y) then
				return strengthOf(x) > strengthOf(y)
			end
			if (x.rarityOrder or 0) ~= (y.rarityOrder or 0) then
				return (x.rarityOrder or 0) > (y.rarityOrder or 0)
			end
			return (x.level or 1) > (y.level or 1)
		end)
		table.insert(items, cardItem(a, true)) -- Dino 1 bleibt vorne (Klick = herausnehmen)
		for _, d in list do
			table.insert(items, cardItem(d, d.uid == slotUids[2]))
		end
		if #list == 0 then
			-- 16.12.2026 (Wunsch des Nutzers): nur Dinos zeigen, die wirklich passen. Gibt es keinen, steht in der
			-- Liste, welche Art(en) fehlen ("Du hast keinen Velociraptor."); Bilder dazu in der Leiste "Benötigt:".
			local names = {}
			for other in partners[a.dinoId] or {} do
				table.insert(names, dinoName(other))
			end
			table.sort(names)
			if #names > 4 then
				local rest = #names - 4
				names = { names[1], names[2], names[3], names[4] }
				table.insert(names, `{rest} weitere`)
			end
			local text = if #names > 0 then string.format(T.noPartner, table.concat(names, T.nameOr)) else T.noPartnerShort
			return items, text
		end
		return items, nil
	end

	--- 16.12.2026: Leiste "Benötigt:" mit kleinem Bild und Namen jeder Partner-Art von Dino 1 (eigene grün).
	local needKey: string? = nil
	local function renderNeed(a)
		if needStrip == nil then
			return
		end
		local ids = {}
		local list = if a then partners[a.dinoId] else nil
		if list then
			for other in list do
				table.insert(ids, other)
			end
		end
		local owned: { [string]: boolean } = {}
		if a then
			for _, d in State.getDinos() do
				if not d.isHybrid and d.uid ~= a.uid then
					owned[d.dinoId] = true
				end
			end
		end
		table.sort(ids, function(x, y)
			if (owned[x] == true) ~= (owned[y] == true) then
				return owned[x] ~= true -- fehlende zuerst
			end
			return dinoName(x) < dinoName(y)
		end)
		local show = #ids > 0
		needStrip.Visible = show
		local top = listTitleH + 4 + (if show then needH + 4 else 0)
		listField.Position = UDim2.fromOffset(0, top)
		listField.Size = UDim2.new(1, 0, 1, -top)
		local parts = {}
		for _, id in ids do
			table.insert(parts, id .. (if owned[id] then "+" else "-"))
		end
		local key = table.concat(parts, ",")
		if key == needKey then
			return
		end
		needKey = key
		for _, child in needRow:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local size = if compact then SETTINGS.needCardCompact else SETTINGS.needCard
		for index, id in ids do
			if index > SETTINGS.needMax then
				Kit.text({
					Name = "More",
					text = `+{#ids - SETTINGS.needMax}`,
					font = "title",
					size = if compact then Theme.textSize.small else Theme.textSize.body,
					Size = UDim2.fromOffset(34, size.Y),
					LayoutOrder = index,
				}, needRow)
				break
			end
			local itemW = if compact then SETTINGS.needItemWidthCompact else SETTINGS.needItemWidth
			local nameH = if compact then 14 else 18
			local item = Kit.new("Frame", {
				Name = "Need_" .. id,
				Size = UDim2.fromOffset(itemW, size.Y + 2 + nameH),
				LayoutOrder = index,
			}, needRow)
			local cardHolder = Kit.new("Frame", {
				Name = "CardHolder",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(size.X, size.Y),
			}, item)
			local card = Kit.card({ parent = cardHolder, size = size })
			card.set({ uid = "need:" .. id, dinoId = id, name = "", rarity = rarityOf(id), variant = "None" })
			card.button.Active = false
			card.button.AutoButtonColor = false
			-- so klein nur das Bild: Texte in der Mini-Karte (Seltenheit, Level) ausblenden
			for _, d in card.button:GetDescendants() do
				if d:IsA("TextLabel") then
					d.Visible = false
				end
			end
			local nameLabel = Kit.text({
				Name = "Name",
				text = dinoName(id),
				font = "title",
				size = if compact then Theme.textSize.tiny or Theme.textSize.small else Theme.textSize.small,
				color = if owned[id] then Color3.fromRGB(150, 235, 90) else Theme.colors.text, -- grün = hast du schon
				Position = UDim2.fromOffset(0, size.Y + 2),
				Size = UDim2.new(1, 0, 0, nameH),
				TextScaled = true,
			}, item)
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = if compact then 14 else 18
			limit.MinTextSize = 7
			limit.Parent = nameLabel
		end
	end

	render = function()
		if not built then
			return
		end
		local a = if slotUids[1] then State.getDino(slotUids[1]) else nil
		local b = if slotUids[2] then State.getDino(slotUids[2]) else nil
		showPlace(1, if a then cardItem(a) else nil, nil)
		showPlace(2, if b then cardItem(b) else nil, nil)

		-- Hybrid-Platz und Texte
		local hybrid = preview and preview.hasHybrid and preview.hybrid or nil
		local title, line, lineColor = "", "", Theme.colors.textDim
		if hybrid then
			local discovered = if hybrid.discovered ~= nil then hybrid.discovered == true else hybrid.firstTime ~= true
			showPlace(3, {
				uid = "preview",
				dinoId = hybrid.dinoId,
				name = hybrid.name,
				rarity = hybrid.rarity,
				variant = hybrid.variant,
				level = if discovered then hybrid.level else nil,
				rays = true,
				silhouette = not discovered,
			})
			title = if discovered then tostring(hybrid.name or "Hybrid") else T.hidden
			line = T.consumes
		else
			showPlace(3, nil, if previewLoading then "…" elseif preview or previewError then "✖" else "?")
			if previewLoading then
				title = T.checking
			elseif previewError then
				title, line, lineColor = T.noHybrid, previewError, red()
			elseif preview then
				title = T.noHybrid
				line = tostring(preview.message or "")
			elseif a == nil then
				title = T.pickFirst
			else
				title = T.pickPartner
				-- 15.12.2026: welche Dinos man für eine Fusion mit diesem braucht
				local names, count = partnerText(a)
				if names then
					line = string.format(if count == 1 then T.needsOne else T.needs, names)
					lineColor = Theme.colors.text
				end
			end
		end
		if preview then
			local blocker = preview.blockers and preview.blockers[1]
			local high = nil
			for _, warning in preview.warnings or {} do
				if warning.severity == "high" then
					high = warning
					break
				end
			end
			if blocker then
				line, lineColor = tostring(blocker.text), red()
			elseif high then
				line, lineColor = `{T.consumes}. {tostring(high.text)}`, Theme.colors.accent
			end
		end
		nameLabel.Text = title
		lineLabel.Text = line
		lineLabel.TextColor3 = lineColor

		-- Preis, Guthaben, Knopf
		local have = balance()
		-- Ohne Vorschau nur ein fester Preis (gibt es Preise je Seltenheit, steht "–" bis zur Vorschau)
		local fixed = info and info.cost and not (type(info.costRows) == "table" and #info.costRows > 0)
		local cost = if hybrid then preview.cost elseif fixed then info.cost else nil
		setPill(buyButton, if cost then Kit.integer(cost) else "–")
		local short = hybrid ~= nil and preview.canAfford == false
		haveLabel.Text = `{T.have} {Kit.integer(have or 0)}`
		haveLabel.TextColor3 = if short then red() else Theme.colors.text
		local ready = preview ~= nil and preview.canFuse == true and not fusing and not previewLoading
		buyButton.setText(if fusing then "…" else T.buy)
		buyButton.setColor(if ready then "confirm" else "inactive")

		-- Liste
		local items, hint = listItems()
		pcall(renderNeed, a)
		grid.setItems(items)
		hintLabel.Text = hint or ""
		hintLabel.Visible = hint ~= nil and #items <= 1
		local fits = false
		if a then
			for _, d in State.getDinos() do
				if canPair(a, d) then
					fits = true
					break
				end
			end
		end
		if a then -- 16.12.2026: Liste zeigt nach Dino 1 nur passende Partner (oder den Hinweis, was fehlt)
			listTitle.Text = string.format(T.listPartner, nameOf(a))
		else
			listTitle.Text = T.listFirst
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau (beim ersten Öffnen)
	---------------------------------------------------------------------------
	local function build()
		Kit.screen("menus")
		compact = Kit.isCompact()
		panel = Kit.panel({
			name = "Lab",
			title = T.title,
			icon = "dna",
			family = Theme.menuFamily.Fuser,
			size = SETTINGS.size,
			info = "",
			onClose = function()
				slotUids = { nil, nil }
				preview = nil
				previewError = nil
			end,
		})
		-- Sortier-Knopf rechts in der Kopfleiste, links vom X
		local sortButton
		sortButton = Kit.button({
			parent = panel.header,
			name = "Sort",
			text = T.sortRarity,
			icon = "sort",
			color = "info",
			size = if compact then SETTINGS.sortSizeCompact else SETTINGS.sortSize,
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -(Theme.sizes.closeButton - Theme.sizes.closeOverhang + Theme.spacing.m), 0.5, 0),
			textSize = if compact then 15 else 18,
			zIndex = 7,
			onClick = function()
				sortByStrength = not sortByStrength
				sortButton.setText(if sortByStrength then T.sortStrength else T.sortRarity)
				grid.scrollToTop()
				render()
			end,
		})
		local body = panel.body
		local stageW = if compact then SETTINGS.stageWidthCompact else SETTINGS.stageWidth
		local card = if compact then SETTINGS.cardCompact else SETTINGS.card
		local glyphW = if compact then SETTINGS.glyphWidthCompact else SETTINGS.glyphWidth
		local pad = if compact then SETTINGS.stagePadCompact else SETTINGS.stagePad
		local gap = if compact then SETTINGS.columnGapCompact else SETTINGS.columnGap
		local buttonSize = if compact then SETTINGS.buttonSizeCompact else SETTINGS.buttonSize

		-- links: Bühne
		local left = Kit.new("Frame", { Name = "Left", Size = UDim2.new(0, stageW, 1, 0) }, body)
		local stage = Kit.new("Frame", {
			Name = "Stage",
			Size = UDim2.new(1, 0, 0, card.Y + 2 * pad),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
			list = { dir = "H", gap = 4, ha = "Center", va = "Center" },
		}, left)
		local function glyph(order: number, text: string)
			Kit.text({
				Name = "Glyph" .. order,
				text = text,
				font = "title",
				size = if compact then Theme.textSize.large else Theme.textSize.title,
				color = Theme.colors.accent,
				Size = UDim2.fromOffset(glyphW, card.Y),
				LayoutOrder = order,
			}, stage)
		end
		for index = 1, 3 do
			local holder = Kit.new("Frame", {
				Name = "Place" .. index,
				Size = UDim2.fromOffset(card.X, card.Y),
				LayoutOrder = index * 2 - 1,
			}, stage)
			local slot = Kit.slot({
				name = "Empty",
				parent = holder,
				size = card.X,
				onClick = function()
					if index == 1 and slotUids[1] then
						setSlot(1, nil)
					elseif index == 2 and slotUids[2] then
						setSlot(2, nil)
					end
				end,
			})
			slot.button.Size = UDim2.fromOffset(card.X, card.Y)
			local cardHandle = Kit.card({
				parent = holder,
				size = card,
				onClick = function()
					if index < 3 and not fusing then
						setSlot(index, nil)
					end
				end,
			})
			cardHandle.button.Visible = false
			places[index] = { holder = holder, slot = slot, card = cardHandle }
		end
		glyph(2, "+")
		glyph(4, "=")
		-- STUDIO-TEST: "=" statt Pfeil (Pfeil-Zeichen fehlen in LuckiestGuy evtl.); bei Bedarf Icon nehmen.

		-- Texte unter der Bühne
		local textTop = card.Y + 2 * pad + (if compact then 4 else 10)
		nameLabel = Kit.text({
			Name = "HybridName",
			text = "",
			font = "title",
			size = if compact then Theme.textSize.body + 3 else Theme.textSize.large + 2,
			Position = UDim2.fromOffset(0, textTop),
			Size = UDim2.new(1, 0, 0, if compact then 22 else 32),
			TextScaled = true,
		}, left)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = if compact then Theme.textSize.body + 3 else Theme.textSize.large + 2
		limit.MinTextSize = 10
		limit.Parent = nameLabel
		lineLabel = Kit.text({
			Name = "Line",
			text = "",
			size = if compact then Theme.textSize.small else Theme.textSize.body,
			color = Theme.colors.textDim,
			Position = UDim2.fromOffset(0, textTop + (if compact then 22 else 34)),
			Size = UDim2.new(1, 0, 0, if compact then 32 else 44),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, left)

		-- unten: Guthaben links, Kaufen rechts (Preis in der Pille)
		haveLabel = Kit.text({
			Name = "Have",
			text = "",
			font = "number",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 2,
			align = "Left",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 34, 1, -SETTINGS.pillSpace - (buttonSize.Y - 30) / 2),
			Size = UDim2.new(1, -(buttonSize.X + 44), 0, 30),
		}, left)
		Kit.icon("currency", if compact then 24 else 28, left, {
			Name = "HaveIcon",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 2, 1, -SETTINGS.pillSpace - (buttonSize.Y - 30) / 2),
		})
		buyButton = Kit.button({
			name = "BuyButton",
			text = T.buy,
			icon = "dna",
			color = "inactive",
			size = buttonSize,
			anchor = Vector2.new(1, 1),
			position = UDim2.new(1, -4, 1, -SETTINGS.pillSpace),
			pill = { icon = "currency", text = "–" },
			parent = left,
			onClick = onBuy,
		})

		-- rechts: Liste
		local right = Kit.new("Frame", {
			Name = "Right",
			Position = UDim2.fromOffset(stageW + gap, 0),
			Size = UDim2.new(1, -(stageW + gap), 1, 0),
		}, body)
		local titleH = if compact then SETTINGS.listTitleHeightCompact else SETTINGS.listTitleHeight
		listTitle = Kit.text({
			Name = "ListTitle",
			text = T.listFirst,
			font = "title",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 4,
			align = "Left",
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 0, titleH),
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, right)
		listTitleH = titleH
		needH = if compact then SETTINGS.needHeightCompact else SETTINGS.needHeight
		needStrip = Kit.new("Frame", {
			Name = "Needed",
			Position = UDim2.fromOffset(0, titleH + 4),
			Size = UDim2.new(1, 0, 0, needH),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
			Visible = false,
		}, right)
		local needLabelW = if compact then 62 else 84
		Kit.text({
			Name = "Label",
			text = T.needLabel,
			font = "title",
			size = if compact then Theme.textSize.small else Theme.textSize.body,
			align = "Left",
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.new(0, needLabelW, 1, 0),
		}, needStrip)
		needRow = Instance.new("ScrollingFrame")
		needRow.Name = "Row"
		needRow.BackgroundTransparency = 1
		needRow.BorderSizePixel = 0
		needRow.Position = UDim2.fromOffset(needLabelW + 10, 0)
		needRow.Size = UDim2.new(1, -(needLabelW + 14), 1, 0)
		needRow.CanvasSize = UDim2.new()
		needRow.AutomaticCanvasSize = Enum.AutomaticSize.X
		needRow.ScrollingDirection = Enum.ScrollingDirection.X
		needRow.ScrollBarThickness = 4
		needRow.Parent = needStrip
		local rowLayout = Instance.new("UIListLayout")
		rowLayout.FillDirection = Enum.FillDirection.Horizontal
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rowLayout.Padding = UDim.new(0, 4)
		rowLayout.Parent = needRow
		local field = Kit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, titleH + 4),
			Size = UDim2.new(1, 0, 1, -(titleH + 4)),
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0.15,
			corner = Theme.corner.field,
			stroke = { color = Theme.colors.fieldStroke, thickness = Theme.stroke.field },
		}, right)
		listField = field
		local baseCell = if compact
			then Vector2.new(Theme.sizes.cardWidthCompact, Theme.sizes.cardHeightCompact)
			else Vector2.new(Theme.sizes.cardWidth, Theme.sizes.cardHeight)
		-- 15.12.2026 (Wunsch des Nutzers): immer 2 Spalten nebeneinander. Breite der Liste = Tafel - Ränder - Bühne;
		-- im Raster: 4 Rand, 8 Scrollbalken, 2 x Innenabstand (spacing.s) und 1 Lücke (cardGap).
		local bodyPad = if compact then Theme.spacing.s else Theme.spacing.m
		local fieldW = panel.size().X - 2 * bodyPad - 4 - stageW - gap
		local cellW = math.floor((fieldW - 4 - 8 - 2 * Theme.spacing.s - Theme.sizes.cardGap) / 2)
		cellW = math.clamp(cellW, 64, baseCell.X)
		local cell = Vector2.new(cellW, math.floor(cellW * baseCell.Y / baseCell.X))
		grid = Kit.grid({
			parent = field,
			size = UDim2.new(1, -4, 1, -4),
			position = UDim2.fromOffset(2, 2),
			cell = cell,
			pad = Theme.spacing.s,
			emptyText = "",
			makeCell = function(parent: Instance)
				return Kit.card({ parent = parent, size = cell, onClick = onPick })
			end,
		})
		hintLabel = Kit.text({
			Name = "Hint",
			text = "",
			size = if compact then Theme.textSize.body else Theme.textSize.large - 2,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0.5, -10),
			TextWrapped = true,
			ZIndex = 5,
			Visible = false,
		}, field)
		built = true
	end

	local pendingPreview = false
	State.on("inventory", function()
		if not handle.isOpen() then
			return
		end
		-- Dinos, die nicht mehr existieren, herausnehmen; sonst Vorschau auffrischen (Level, Schutz ...)
		local changed = false
		for index = 1, 2 do
			local uid = slotUids[index]
			if uid and State.getDino(uid) == nil then
				slotUids[index] = nil
				changed = true
			end
		end
		if slotUids[1] == nil then
			slotUids[2] = nil
		end
		render()
		if (changed or (slotUids[1] and slotUids[2])) and not fusing and not pendingPreview then
			pendingPreview = true
			task.delay(SETTINGS.previewDelay, function()
				pendingPreview = false
				if handle.isOpen() and not fusing then
					requestPreview()
				end
			end)
		end
	end)

	Remotes.listen("Lab", "Fused", onFused)

	handle.open = function()
		if not built then
			build()
		end
		panel.open()
		render()
		task.spawn(function()
			State.refreshInventory()
			local ok, response = Remotes.invoke("Lab", "GetInfo")
			if ok and type(response) == "table" and response.ok ~= false then
				info = response
				if handle.isOpen() then
					render()
				end
			end
		end)
	end
	handle.close = function()
		if panel then
			panel.close()
		end
	end
	handle.isOpen = function()
		return panel ~= nil and panel.isOpen()
	end
	return handle
end
