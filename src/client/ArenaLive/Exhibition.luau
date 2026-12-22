--!nonstrict
-- A single seekable show for the floor and every camera. None of its models
-- participates in collisions, matchmaking, damage, or reward accounting.
local Shared = game:GetService("ReplicatedStorage").Shared
local Builder = require(Shared.Modules.DinoBuilder)
local Look = require(Shared.Modules.VariantLook)
local ChristmasDecor = require(Shared.Modules.ChristmasDecor)
local Models = require(Shared.ModelData)
local Dinos = require(Shared.Config.Dinos)
local Hybrids = require(Shared.Config.Hybrids)
local Variants = require(Shared.Config.Variants)
local Dragons = require(Shared.Config.Dragons)
local Timeline = require(script.Parent.Timeline)
local Audio = require(script.Parent.Audio)
local Action = require(script.Parent.Action)
local Display = require(script.Parent.Display)
local Effects = require(script.Parent.Effects)

local Exhibition = {}
local back, right = -Vector3.zAxis, -Vector3.xAxis
local home, away = Color3.fromRGB(65,232,199), Color3.fromRGB(255,149,64)
-- Land fighters with prominent jaws, crests and horns, matched for reach.
local pool = {
	"TyrannosaurusRex", "Triceratops", "Rexatops", "Spinosaurus", "Stegorex",
	"Giganotosaurus", "Allosaurus", "Yutyrannus", "Carnoraptor", "Raptorex",
	"Acrocanthosaurus", "Pachyrex", "Spinorex", "Therizinosaurus", "Ankyrex",
	"NachtSpinosaurus", "StachelTriceratops", "Utahraptor", "Therizorex", "Tarbosaurus",
}
-- 22.12.2026 (Wunsch des Nutzers): Drachenkämpfe in den Arenen der Drachenwelt. Je Insel (Attribut Age des Sets) die
-- grossen Drachen aus ihren Eiern, geschrieben als Dino-Art ihres Platzes (Config/Dragons). Secrets fehlen mit Absicht.
local dragonPools = {
	Trias = {
		"Herrerasaurus", "Coelophysis", "Liliensternus", "Desmatosuchus", "Dilophosaurus", "Plateosaurus",
		"Ichthyosaurus", "Dimetrodon", "Scelidosaurus", "Nothosaurus", "Tanystropheus",
	},
	Jura = {
		"Sinraptor", "Ceratosaurus", "Yangchuanosaurus", "Brontosaurus", "Plesiosaurus", "Liopleurodon", "Mamenchisaurus",
		"Supersaurus", "Diplodocus", "Archaeopteryx", "Torvosaurus", "Allosaurus", "Apatosaurus", "Stegosaurus",
	},
	Kreide = {
		"Pachycephalosaurus", "Velociraptor", "Baryonyx", "Deinocheirus", "Utahraptor", "Torosaurus", "Styracosaurus",
		"Stygimoloch", "Carnotaurus", "Triceratops", "Giganotosaurus", "Acrocanthosaurus", "Daspletosaurus", "Tarbosaurus",
		"Deinosuchus", "Argentinosaurus", "Carcharodontosaurus",
	},
	Eiszeit = {
		"Megaloceros", "Direwolf", "Megalania", "Gigantopithecus", "Thylacoleo", "Megatherium", "Mammoth", "WoollyRhino",
		"DireBear", "Sabertooth", "Argentavis", "Titanoboa", "Yutyrannus", "Paraceratherium", "Basilosaurus",
	},
}

-- Nur Drachen mit eigenem Modell; zu wenige (oder Dragons.live = false): die Dinos der Haupt-Arena.
local function poolFor(dragonAge)
	local names = if dragonAge and Dragons.live then dragonPools[dragonAge] else nil
	if not names then return pool end
	local list = {}
	for _, dino in names do
		local id = Dragons.idFor(dino)
		local model = id and Dragons.modelOf(id)
		if model and Models.get(model) then table.insert(list,id) end
	end
	return if #list >= 2 then list else pool
end

local function title(id, variant)
	local entry = Dinos.get(id) or Hybrids.get(id)
	local name = if entry then entry.displayName else id:gsub("(%l)(%u)", "%1 %2")
	local skin = Variants.get(variant)
	return string.upper(if variant ~= "None" and skin then skin.displayName .. " " .. name else name)
end

local function fighter(id, variant, full)
	local dragon = Dragons.modelOf(id)
	local def = assert(Models.get(dragon or id), id)
	-- Offene Flügel zählen nur zum Teil, sonst wäre der Körper der Drachen zu klein.
	local native = math.max(def.size[1] * (if dragon then 0.75 else 1), def.size[3])
	local length = math.clamp(103 * (native / 10)^0.22, 90, 116)
	local model = Builder.build(id, {
		scale = length/native, detail = if full then "full" else "low",
		animated = true, anchored = true, castShadow = full, variant = variant,
	})
	model:RemoveTag(Builder.Settings.tag)
	model:RemoveTag(Look.TAG)
	Look.setAura(model, false)
	local hl = model:FindFirstChild(Look.HIGHLIGHT)
	if hl then hl:Destroy() end
	ChristmasDecor.apply(model, { lite = not full, noSleigh = true }) -- 21.12.2026: Weihnachts-Schmuck
	return model
end

-- Copy only the backdrop under the broadcast camera. Never clone the actors,
-- screens, crowd rigs, weather emitters, prompts or other client scripts.
local function backdrop(arena, center, parent)
	local count = 0
	for _, name in {"Floor", "Boden", "Walls", "Stands", "Decor", "Mitte"} do
		local ground = name == "Floor" or name == "Boden" -- "Boden" = Arena der Drachenwelt
		local folder = arena:FindFirstChild(name)
		if not folder then continue end
		for _, p in folder:GetDescendants() do
			if not p:IsA("BasePart") or p.Transparency >= 0.95 then continue end
			local d = p.Position - center
			if not ground and (d.Z < -90 or math.abs(d.X) > 210) then continue end
			if p.Size.Magnitude < 4 or ((name == "Mitte" or name == "Boden") and p.Size.Magnitude < 9) then continue end
			local copy = p:Clone()
			if not copy then continue end
			for _, child in copy:GetChildren() do
				if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			for _, tag in copy:GetTags() do copy:RemoveTag(tag) end
			copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = true,false,false,false
			copy.CastShadow = false
			copy.Parent = parent
			count += 1
			if count % 75 == 0 then
				task.wait()
				if not parent.Parent then return end
			end
		end
	end
end

local function clear(view)
	for _, actor in view.actors do
		actor.motion:destroy()
		actor.model:Destroy()
	end
	table.clear(view.actors)
end

local function addView(show, part)
	local screen = if part then Display.new(part,show.center,back) else nil
	local world = if screen then screen.world else show.folder
	local fx = Instance.new("Folder")
	fx.Name,fx.Parent = "Fx",world
	local view = {screen=screen, actors={}, world=world, fx=Effects.new(fx,not screen,show.lite)}
	table.insert(show.views,view)
	if screen then task.defer(backdrop,show.arena,show.center,screen.scenery) end
end

local function replace(show, view, frame)
	clear(view)
	for i, id in frame.ids do
		local model = fighter(id,frame.variants[i],not show.lite and not view.screen)
		model.Name = if i == 1 then "Left" else "Right"
		local motion = Action.new(model,if i == 1 then -1 else 1,show.center,right)
		table.insert(view.actors,{model=model, motion=motion})
		model.Parent = view.world
	end
	view.round = frame.round
end

local function cues(show, frame, contact)
	local old = if show.beat == frame.index and show.round == frame.round then show.elapsed else -1
	local function crossed(t)
		return old < t and frame.elapsed >= t and frame.elapsed - t < 0.2
	end
	local i = if frame.attacker < 0 then 1 else 2
	if frame.phase == "Intro" then
		for j,t in {0.4,0.85} do
			if crossed(t) then show.audio:cue("Roar",frame.ids[j],show.center + right * (if j==1 then -80 else 80)) end
		end
	elseif frame.phase == "Strike" then
		if frame.heavy and crossed(frame.impact-0.30) then show.audio:cue("Windup",frame.ids[i],contact,frame.index) end
		if crossed(frame.impact) then
			show.audio:cue(if frame.ko then "KO" elseif frame.heavy then "Heavy" else "Hit",frame.ids[i],contact,frame.index)
		end
	elseif frame.phase == "Victory" and crossed(0.65) then
		show.audio:cue("Victory",frame.ids[i],contact,frame.index)
	end
	show.beat,show.round,show.elapsed = frame.index,frame.round,frame.elapsed
end

-- dragonAge: Zeitalter des Sets, wenn die Arena in der Drachenwelt steht (Drachen statt Dinos), sonst nil.
function Exhibition.new(arena, center, seed, lite, epoch, dragonAge)
	local folder = Instance.new("Folder")
	folder.Name,folder.Parent = "ArenaExhibition",workspace
	local clock = Timeline.new(poolFor(dragonAge),seed)
	local show = {arena=arena,center=center,folder=folder,views={},lite=lite,audio=Audio.new(folder,center)}
	local data = {arena=arena,center=center,seed=seed,homeColor=home,awayColor=away,
		homeId=game.Players.LocalPlayer.UserId,awayId=0,boss=false}
	addView(show)
	function show:refresh()
		local board = arena:FindFirstChild("Board")
		local screen = board and board:FindFirstChild("ArenaScreen",true)
		if self.board == screen then return end
		-- Streaming may replace the board independently of the physical ring.
		if self.board then
			local old = table.remove(self.views)
			clear(old)
			old.fx:destroy()
			old.screen:destroy()
		end
		self.board = screen
		if screen then addView(self,screen) end
	end
	function show:step(now)
		local frame = clock:sample(math.max(0,now - epoch))
		frame.time = now % 86400
		if self.round ~= frame.round then
			self.titles = {title(frame.ids[1],frame.variants[1]),title(frame.ids[2],frame.variants[2])}
			folder:SetAttribute("Round",frame.round)
		end
		if self.beat ~= frame.index then
			folder:SetAttribute("Phase",frame.phase)
			folder:SetAttribute("Index",frame.index)
		end
		if self.hp ~= frame.hp then
			self.hp = frame.hp
			folder:SetAttribute("LeftHP",frame.hp[1])
			folder:SetAttribute("RightHP",frame.hp[2])
		end
		local t = if frame.phase == "Strike" then frame.elapsed-frame.impact else 2
		local hue = math.floor(now*12)
		local camera = workspace.CurrentCamera
		local contact
		for _, view in self.views do
			local screen = view.screen
			if screen then
				local part = screen.gui.Adornee
				local delta = camera.CFrame.Position - part.Position
				local visible = delta.Magnitude <= screen.gui.MaxDistance and delta:Dot(part.CFrame.LookVector)>0
					and camera.CFrame.LookVector:Dot(-delta.Unit)>0.18
				if screen.gui.Enabled ~= visible then screen.gui.Enabled=visible end
				if not visible then continue end
			end
			if view.round ~= frame.round then replace(self,view,frame) end
			local a,b = view.actors[1].motion,view.actors[2].motion
			local h = math.max(a.height,b.height)
			contact = contact or (if frame.attacker < 0 then b else a):contact()
			frame.contactY = contact.Y
			for i, actor in view.actors do
				actor.motion:step(frame)
				if hue ~= view.hue and frame.variants[i] == "Rainbow" then Builder.setHueShift(actor.model,(hue%60)/60) end
			end
			view.hue = hue
			view.fx:step(t,contact,center.Y,-right*frame.attacker,math.clamp(h/48,.75,1.28),frame.heavy,frame.ko,
				if frame.attacker < 0 then home else away,frame.index)
			if screen then screen:step(frame,self.titles,frame.time,h,a.length+b.length) end
		end
		cues(self,frame,contact)
		-- Stand für die HP-Anzeige am Kampf-Pult (TerminalTv)
		data.hp,data.titles,data.ids,data.variants = frame.hp,self.titles,frame.ids,frame.variants
		data.phase,data.round = frame.phase,frame.round
		data.reaction = if t>=0 then math.max(0,1-t/1.12)*(if frame.ko then 1 elseif frame.heavy then .85 else .55) else 0
		data.intensity = math.clamp(.24 + .012*frame.index + .39*data.reaction,0,1)
		data.focus = center:Lerp(contact,0.85)
		data.side = if frame.phase=="Strike" or frame.phase=="Victory" then frame.attacker else 0
		return data
	end
	function show:destroy()
		for _, view in self.views do
			clear(view)
			view.fx:destroy()
			if view.screen then view.screen:destroy() end
		end
		self.audio:destroy()
		folder:Destroy()
	end
	return show
end
Exhibition.backdrop = backdrop
Exhibition.fighter, Exhibition.title = fighter, title -- für TerminalTv
return Exhibition
