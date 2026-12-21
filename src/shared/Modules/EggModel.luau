--!nonstrict
-- Geometry generated from tools/game-eggs/build.py. Keep the top and base pivots
-- on the fracture plane so a reveal can split them without any position jump.
local Eggs = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Eggs"))
local EggModel = {}
local white = Color3.new(1,1,1)
local gems = {Trias="FF7926",Jura="34DF83",Kreide="FF442A",Eiszeit="57DDFF"}
-- BEGIN BLENDER EXPORT
local pieces = {
	Shell = {
		{"Shade",0,-1.87,0,1.1232,0.26,1.56,0,"fbt"},
		{"Shade",-0.6708,-1.87,0,0.2184,0.26,1.1232,0,"ltr"},
		{"Shade",0.6708,-1.87,0,0.2184,0.26,1.1232,0,"rlt"},
		{"Shade",0,-1.555,0,1.6848,0.37,2.34,0,"fbt"},
		{"Shade",-1.0062,-1.555,0,0.3276,0.37,1.6848,0,"ltr"},
		{"Shade",1.0062,-1.555,0,0.3276,0.37,1.6848,0,"rlt"},
		{"Mid",0,-1.17,0,2.1312,0.4,2.96,0,"fbt"},
		{"Mid",-1.2728,-1.17,0,0.4144,0.4,2.1312,0,"ltr"},
		{"Mid",1.2728,-1.17,0,0.4144,0.4,2.1312,0,"rlt"},
		{"Shell",0,-0.485,0,2.4192,0.97,3.36,0,"fbt"},
		{"Shell",-1.4448,-0.485,0,0.4704,0.97,2.4192,0,"ltr"},
		{"Shell",1.4448,-0.485,0,0.4704,0.97,2.4192,0,"rlt"},
		{"Shell",0,0.39,0,2.3112,0.78,3.21,0,"fbt"},
		{"Shell",-1.3803,0.39,0,0.4494,0.78,2.3112,0,"ltr"},
		{"Shell",1.3803,0.39,0,0.4494,0.78,2.3112,0,"rlt"},
		{"Light",0,1.005,0,2.0016,0.45,2.78,0,"fbt"},
		{"Light",-1.1954,1.005,0,0.3892,0.45,2.0016,0,"ltr"},
		{"Light",1.1954,1.005,0,0.3892,0.45,2.0016,0,"rlt"},
		{"Light",0,1.395,0,1.5624,0.33,2.17,0,"fbt"},
		{"Light",-0.9331,1.395,0,0.3038,0.33,1.5624,0,"ltr"},
		{"Light",0.9331,1.395,0,0.3038,0.33,1.5624,0,"rlt"},
		{"Tip",0,1.67,0,1.0368,0.22,1.44,0,"fbt"},
		{"Tip",-0.6192,1.67,0,0.2016,0.22,1.0368,0,"ltr"},
		{"Tip",0.6192,1.67,0,0.2016,0.22,1.0368,0,"rlt"},
		{"Accent",-0.74,0.32,-1.638,0.48,0.42,0.08,0,""},
		{"Accent",0.88,0.61,-1.638,0.285,0.28,0.08,0,""},
		{"Glint",-0.63,1.055,-1.42,0.32,0.18,0.08,0,""},
		{"Glint",-0.36,1.12,-1.42,0.12,0.12,0.08,0,""},
		{"Accent",0.43,0.41,1.64,0.63,0.51,0.09,0,""},
		{"Accent",-0.64,-0.54,1.72,0.56,0.62,0.09,0,""},
		{"Accent",0.09,-0.25,1.72,0.29,0.29,0.09,0,""},
		{"Accent",-1.706,-0.52,-0.55,0.08,0.38,0.37,0,""},
		{"Accent",-1.631,0.48,0.63,0.08,0.39,0.46,0,""},
		{"Accent",1.706,-0.52,-0.55,0.08,0.38,0.37,0,""},
		{"Accent",1.631,0.48,0.63,0.08,0.39,0.46,0,""},
	},
	Trias = {
		{"Rim",-0.63,1.71,0,0.46,0.38,0.52,17,""},
		{"Ivory",-0.74,1.96,0,0.31,0.44,0.37,25,""},
		{"Ivory",-0.86,2.18,0,0.19,0.21,0.25,32,""},
		{"Rim",0.63,1.71,0,0.46,0.38,0.52,-17,""},
		{"Ivory",0.74,1.96,0,0.31,0.44,0.37,-25,""},
		{"Ivory",0.86,2.18,0,0.19,0.21,0.25,-32,""},
	},
	Slot1 = {
		{"Accent",-0.71,-0.53,-1.72,0.46,0.42,0.105,0,""},
		{"Accent",0.71,-0.53,-1.72,0.46,0.42,0.105,0,""},
		{"Accent",0,-0.29,-1.72,0.28,0.26,0.105,0,""},
	},
	Slot2 = {
		{"Accent",-0.43,-0.45,-1.72,0.99,0.29,0.1,-23,""},
		{"Accent",0.43,-0.45,-1.72,0.99,0.29,0.1,23,""},
		{"Rim",0,-0.73,-1.72,0.23,0.23,0.11,45,""},
	},
	Slot3 = {
		{"Accent",-0.48,-0.51,-1.73,0.24,0.57,0.12,-20,""},
		{"Accent",0,-0.51,-1.73,0.24,0.73,0.12,-20,""},
		{"Accent",0.48,-0.51,-1.73,0.24,0.57,0.12,-20,""},
	},
	Slot4 = {
		{"Accent",-0.26,-0.43,-1.73,0.45,0.4,0.12,45,""},
		{"Accent",0.26,-0.43,-1.73,0.45,0.4,0.12,45,""},
		{"Accent",0,-0.56,-1.73,0.55,0.55,0.12,45,""},
		{"Gem",-0.05,-0.48,-1.81,0.24,0.24,0.08,45,""},
	},
	Slot5 = {
		{"Rim",0,-0.495,-1.71,0.68,0.68,0.105,45,""},
		{"Gem",0,-0.495,-1.79,0.49,0.49,0.13,45,""},
		{"Glint",-0.09,-0.4,-1.86,0.14,0.14,0.04,45,""},
		{"Accent",-0.82,-0.48,-1.71,0.33,0.33,0.12,45,""},
		{"Accent",0.82,-0.48,-1.71,0.33,0.33,0.12,45,""},
	},
	Band = {
		{"Rim",0,0.097,0,2.38,0.194,3.32,0,""},
		{"Rim",-1.423,0.097,0,0.47,0.194,2.39,0,""},
		{"Rim",1.423,0.097,0,0.47,0.194,2.39,0,""},
	},
	Slot6 = {
		{"Accent",-0.45,-0.52,-1.71,0.94,0.25,0.12,-24,""},
		{"Rim",-0.73,-0.69,-1.72,0.59,0.17,0.1,-24,""},
		{"Accent",0.45,-0.52,-1.71,0.94,0.25,0.12,24,""},
		{"Rim",0.73,-0.69,-1.72,0.59,0.17,0.1,24,""},
		{"Gem",0,-0.36,-1.78,0.39,0.39,0.18,45,""},
	},
	Crown = {
		{"Rim",0,1.77,0,1.95,0.24,1.51,0,""},
		{"Gold",0,1.93,0,1.98,0.22,1.56,0,""},
		{"Gold",-0.81,2.08,0,0.34,0.41,0.49,13,""},
		{"Ivory",-0.85,2.26,0,0.22,0.22,0.25,45,""},
		{"Gold",0,2.08,0,0.34,0.54,0.49,0,""},
		{"Ivory",0,2.32,0,0.22,0.22,0.25,45,""},
		{"Gold",0.81,2.08,0,0.34,0.41,0.49,-13,""},
		{"Ivory",0.85,2.26,0,0.22,0.22,0.25,45,""},
		{"Gem",0,1.94,-0.81,0.35,0.35,0.15,45,""},
	},
	Slot7 = {
		{"Rim",0,-0.46,-1.71,0.76,0.76,0.11,45,""},
		{"Gem",0,-0.46,-1.83,0.56,0.56,0.15,45,""},
		{"Glint",-0.105,-0.35,-1.92,0.19,0.19,0.04,45,""},
		{"Ivory",-0.84,-0.42,-1.71,0.33,0.33,0.13,45,""},
		{"Gem",-1.69,0.32,-0.2,0.17,0.49,0.43,0,""},
		{"Ivory",0.84,-0.42,-1.71,0.33,0.33,0.13,45,""},
		{"Gem",1.69,0.32,-0.2,0.17,0.49,0.43,0,""},
	},
	Jura = {
		{"Rim",0,1.83,0,0.32,0.46,0.34,0,""},
		{"Accent",-0.45,1.97,0,0.83,0.33,0.52,-24,""},
		{"Gem",-0.85,2.16,0,0.27,0.23,0.35,-24,""},
		{"Glint",-0.48,2.03,-0.27,0.48,0.055,0.04,-24,""},
		{"Accent",0.45,1.97,0,0.83,0.33,0.52,24,""},
		{"Gem",0.85,2.16,0,0.27,0.23,0.35,24,""},
		{"Glint",0.48,2.03,-0.27,0.48,0.055,0.04,24,""},
	},
	Kreide = {
		{"Rim",-0.5,1.8,0,0.44,0.47,0.53,19,""},
		{"Gem",-0.58,1.95,0,0.31,0.39,0.37,19,""},
		{"Glint",-0.645,2.03,-0.19,0.08,0.12,0.04,19,""},
		{"Rim",0,1.8,0,0.44,0.47,0.53,0,""},
		{"Gem",0,2.03,0,0.31,0.63,0.37,0,""},
		{"Glint",-0.065,2.11,-0.19,0.08,0.23,0.04,0,""},
		{"Rim",0.5,1.8,0,0.44,0.47,0.53,-19,""},
		{"Gem",0.58,1.95,0,0.31,0.39,0.37,-19,""},
		{"Glint",0.515,2.03,-0.19,0.08,0.12,0.04,-19,""},
	},
	Eiszeit = {
		{"Accent",-0.62,1.81,0,0.36,0.57,0.38,33,""},
		{"Ivory",-0.76,2.03,0,0.29,0.26,0.29,33,""},
		{"Accent",0.62,1.81,0,0.36,0.57,0.38,-33,""},
		{"Ivory",0.76,2.03,0,0.29,0.26,0.29,-33,""},
		{"Gem",0,1.93,0,0.46,0.64,0.45,0,""},
		{"Ivory",0,2.22,0,0.34,0.34,0.32,45,""},
		{"Glint",-0.12,2.015,-0.237,0.095,0.37,0.046,0,""},
	},
}
-- END BLENDER EXPORT

-- Each key addresses a material group in assets/eggs/pc. The first two
-- entries name the shell and accent used by the block-built fallback.
-- Keep individual dark/mid/light planes, especially in the lava and ice eggs.
local finishes = {
	Trias_1 = {"cream","speck",cream="FFEDBF",cream2="EBA968",speck="914128",speck2="C66531",crack="542238"},
	Trias_2 = {"ochre","ochre3",ochre="FC9229",ochre2="B74822",ochre3="FFCD47"},
	Trias_3 = {"egg","scratch",egg="E54A2B",egg2="9B1F2C",egg3="FF7541",rimCrack="441739",scratch="FFB729",scratch2="FFF477"},
	Trias_4 = {"egg","mouth2",egg="B62439",egg2="671533",egg3="E94236",mouth="FF651E",mouth2="FFE046"},
	Trias_5 = {"amber","dino",amber="FFAA25",dino="682035",dino2="AF4628"},
	Trias_6 = {"stone","spiral2",stone="94604E",stone2="513649",stone3="C48859",spiral="00BEB0",spiral2="6AFFF7"},
	Trias_7 = {"gold","ruby",gold="FFA514",gold3="FFF257",ruby="FF1754",Crown_ruby="FF1754"},

	Jura_1 = {"egg","leafP2",egg="27C756",hole="12263B",leafP="11734B",leafP2="9BF755",Eye_iris="FFAC18",Eye_shine="FFFFFF"},
	Jura_2 = {"egg","purple2",egg="63CA33",egg2="269543",purple="862AC7",purple2="CA68FF",Vines_vine="1F7449"},
	Jura_3 = {"egg","wave",egg="00B0C9",wave="7BFFF6",wave2="205AB1"},
	Jura_4 = {"egg","spot",egg="BBEA42",spot="19714A",spot2="43A446",crack="17413F",Neck_neck="80D642",Neck_neck2="30A03E"},
	Jura_5 = {"stone","print",stone="61637A",stone2="383954",stone3="928FA5",print="77FF38"},
	Jura_6 = {"egg","egg3",egg="249F49",egg2="096342",egg3="74CF36",Plates_plate="FF953C",Plates_plateE="FFEE61",Plates_plateO="DB4B29"},
	Jura_7 = {"em","vein",em="00B97F",em2="03615F",em3="56FFD0",vein="FFDC44",Crown_gem="56FFD0"},

	Kreide_1 = {"egg","fl",egg="FF3982",egg2="FF87B3",fl="FFF7EA",flc="FFCC14",Blossom_flc="FFCE32"},
	Kreide_2 = {"egg","crack2",egg="645473",egg2="39334D",egg3="957585",crack="FF421C",crack2="FFCF33"},
	Kreide_3 = {"egg","crack",egg="FFCE78",egg2="C1683F",egg3="FFF2B2",crack="5A2A33",Head_frill="F45632",Head_frillE="FFA420"},
	Kreide_4 = {"egg","crack",egg="382240",egg2="1A1430",egg3="573358",crack="FF5015",crack2="FFDD37"},
	Kreide_5 = {"egg","xray",egg="341F63",egg2="180E38",egg3="522B8C",xray="FFE3FF",xray2="BE5BFF"},
	Kreide_6 = {"egg","Crest_crest",egg="4930C2",egg2="291776",egg3="755BFE",Crest_crest="FF6A39",Crest_crest2="FFB536",Wings_wing="754BE9"},
	Kreide_7 = {"gold","lava",gold="FFA320",gold3="FFEC72",lava="F53021",lava2="FF781E",Crown_ruby="FF224D"},

	Eiszeit_1 = {"egg","flake",egg="E0F8FF",flake="28B2FF",flake2="2356C9",Snow_cap="FFFFFF"},
	Eiszeit_2 = {"egg","frost",egg="3AACEE",frost="83FEFF",frost2="FFFFFF",Icicles_icicle="8DEBFF"},
	Eiszeit_3 = {"fur","snow",fur="995335",fur2="552936",fur3="E38141",snow="F5FFFF",Fur_fur2="552936",Fur_fur3="E38141"},
	Eiszeit_4 = {"egg","eye",egg="B4D5F3",eye="48FCFF",mouth="10132A",stripe="444E84",stripe2="222646"},
	Eiszeit_5 = {"egg","IceBlock_blockE",egg="FFCB52",egg2="EB8533",IceBlock_block="70C5FF",IceBlock_blockE="BDFFFF"},
	Eiszeit_6 = {"egg","dot",egg="1F195B",egg2="343897",dot="FFF7CC"},
	Eiszeit_7 = {"gold","ice2",gold="FFB51B",gold3="FFF597",ice2="20B9F6",Crown_ice="48BCFF",Crown_ice2="7DF7FF",Crown_ice3="D1FFFF"},
}

-- Two tiny gloss facets fitted to exposed voxel faces. Coordinates in the
-- original GLB grid (17 voxels/stud): left, bottom, depth, dx, second depth.
-- The fifth ice egg is already encased in a separate translucent ice block.
local standard = {-5,37,13,3,13}
local crown = {-4,38,13,3,12}
local high = {-3,38,13,3,12}
local facets = {
	Trias_1={6,34,13,3,11}, Trias_3={5,32,14,4,12},
	Jura_2={-3,36,14,3,13}, Jura_4={-6,34,14,3,14},
	Kreide_1=high, Kreide_3={-6,34,14,3,14}, Kreide_4=high,
	Eiszeit_1={5,32,14,3,12}, Eiszeit_3=high, Eiszeit_4=high,
}

local shellTops = {Eiszeit_1=42, Jura_4=44, Kreide_3=44, Trias_1=44, Trias_7=48}
local crownGold = {Crown_gold="FFB022",Crown_gold2="DF7324",Crown_gold3="FFE86A",CrownHorns_gold3="FFF067"}

local function gloss(model, origin, x, y, z, width, tint)
	local part = Instance.new("Part")
	part.Name = "Egg_gloss"
	part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch = true,false,false,false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = tint
	part.Size = Vector3.new(width*.97,width*.97,.5)/17
	-- Roblox's import faces -Z. Embed each facet into the original front face.
	part.CFrame = origin * CFrame.new(Vector3.new(-x-width/2,y+width/2,-z-.055)/17)
	part.Parent = model
end

-- Called on copies before scaling. The shop and hatch share exactly the
-- same finish. Lock colours are calculated afterwards by the shop.
function EggModel.finish(model: Model, eggId: string)
	local style = finishes[eggId]
	if not style or model:FindFirstChild("Egg_gloss") then return end
	local origin = model:GetPivot()
	local shell
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _,part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local group = part.Name:match("^Egg_(.+)$")
		local hex = style[group or part.Name] or crownGold[part.Name]
		if hex then
			part.Color = Color3.fromHex(hex)
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0
			if group then
				local cf = origin:ToObjectSpace(part.CFrame)
				if cf.UpVector.Y > .999 and cf.RightVector.X > .999 then
					lo = lo:Min(cf.Position-part.Size*.5)
					hi = hi:Max(cf.Position+part.Size*.5)
				end
				if group == style[1] then shell = part end
			end
		end
	end
	-- Replacement meshes can have another pivot or scale. Keep their own finish
	-- free of detached pieces if they do not match the authored grid.
	if not shell or eggId == "Eiszeit_5" then return end
	local expected = Vector3.new(16, shellTops[eggId] or 49, 16) / 17
	if (hi - expected).Magnitude > .01 or math.abs(lo.X + 16/17) > .01
		or math.abs(lo.Z + 16/17) > .01 then return end
	local a = facets[eggId] or (if eggId:sub(-1) == "7" then crown else standard)
	gloss(model, origin, a[1],a[2],a[3],2, shell.Color:Lerp(white,.68))
	gloss(model, origin, a[1]+a[4],a[2]+2,a[5],1, white)
end

-- Warm only the shell in front of this player. A slow or failed download
-- must never leave just a shadow and two floating gloss pixels on screen.
local pending = {}
function EggModel.isDisplayPart(name: string): boolean
	local prefix = name:match("^([^_]+)_") or name
	return prefix == "Platform" or prefix == "Rim" or prefix == "Nest"
		or prefix == "Deco" or prefix:sub(1, 2) == "Fx"
end

function EggModel.preload(eggId: string)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("EggModels")
	local template = folder and folder:FindFirstChild(eggId)
	if not template then return nil end
	local state = pending[eggId]
	if state and state.template == template and os.clock() < state.expires then return state end
	state = {template=template, ready=false, done=false, expires=os.clock()+30}
	pending[eggId] = state
	task.spawn(function()
		local assets = {}
		for _,v in template:GetDescendants() do
			if v:IsA("MeshPart") and not EggModel.isDisplayPart(v.Name) then table.insert(assets,v) end
		end
		local failed = false
		local ok = pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(assets, function(_,status)
				if status ~= Enum.AssetFetchStatus.Success then failed = true end
			end)
		end)
		state.ready = ok and not failed
		state.done = true
		if not state.ready then state.expires = os.clock()+3 end
	end)
	return state
end

local function paint(egg)
	local style = finishes[egg.id]
	local base = if style then Color3.fromHex(style[style[1]]) else egg.color
	local accent = if style then Color3.fromHex(style[style[2]]) else egg.accent
	return {
		Shell=base, Mid=base:Lerp(Color3.new(),.09), Shade=base:Lerp(Color3.new(),.24),
		Light=base:Lerp(white,.16), Tip=base:Lerp(white,.32), Accent=accent,
		Rim=if egg.slot==7 then Color3.fromHex("DD8100") else accent:Lerp(Color3.fromHex("271635"),.43),
		Gem=Color3.fromHex(gems[egg.age] or gems.Trias), Glint=white,
		Ivory=if egg.age=="Eiszeit" then white else Color3.fromHex("FFF1BC"),
		Gold=Color3.fromHex("FFCE2E"),
	}
end

function EggModel.build(eggId: string?, context: string?): Model
	local egg = Eggs.get(eggId or "Trias_1") or Eggs.get("Trias_1")
	local palette = paint(egg)
	local model = Instance.new("Model")
	model.Name = "Egg_"..egg.id
	local top,bottom = Instance.new("Model"),Instance.new("Model")
	top.Name,bottom.Name = "Top","Bottom"
	top.Parent,bottom.Parent = model,model
	local function add(key)
		for _,row in pieces[key] do
			local part = Instance.new("Part")
			local role,x,y,z,w,h,d,angle = table.unpack(row)
			part.Name = role
			part.Anchored,part.CanCollide,part.CanQuery,part.CanTouch = true,false,false,false
			part.CastShadow = context=="World" and w>1
			part.Size = Vector3.new(w,h,d)
			part.CFrame = CFrame.new(x,y,z)*CFrame.Angles(0,0,math.rad(angle))
			part.Material = Enum.Material.SmoothPlastic
			part.Color = palette[role]
			if context=="World" then
				local c = part.Color
				local grey = .085+.53*(c.R*.299+c.G*.587+c.B*.114)
				part:SetAttribute("OpenColor",c)
				part:SetAttribute("LockedColor",Color3.new(grey,grey,grey):Lerp(c,.48))
			end
			part.Parent = if y>0 then top else bottom
		end
	end
	add("Shell")
	add(if egg.slot==7 then "Crown" else egg.age)
	add("Slot"..egg.slot)
	if egg.slot>=5 then add("Band") end
	top.WorldPivot,bottom.WorldPivot,model.WorldPivot = CFrame.identity,CFrame.identity,CFrame.identity
	return model
end

--- 15.12.2026 (MeteorEgg): Schalen-Gruppen eines Eis aus finishes. Rückgabe: { [Gruppenname] = Farbe } und die Hauptfarbe
--- der Schale; nil ohne Eintrag. Schale = Hauptgruppe (z. B. "egg") und ihre Schatten (egg2, egg3, Fur_fur2 ...), ohne
--- die zweite Gruppe (Schmuck). Damit kann MeteorEgg die Schale einfärben und Risse, Flecken und Schmuck lassen.
function EggModel.shellStyle(eggId: string)
	local style = finishes[eggId]
	if not style then return nil, nil end
	local main = style[1]
	local groups = {}
	for key, hex in style do
		if type(key) == "string" and key ~= style[2]
			and (key:match("^" .. main .. "%d*$") or key:lower():match("^%a+_" .. main .. "%d*$")) then
			groups[key] = Color3.fromHex(hex)
		end
	end
	return groups, Color3.fromHex(style[main])
end

--- 16.12.2026 (Wunsch des Nutzers): Vorschau-Eier des Saison-Passes. kind = "Coin" | "Fossil" | "Special" |
--- "Premium" | "Hybrid"; eggId (optional, nur Special) = welches Spezial-Ei (z. B. getPassEggPreview(...).eggId).
--- Baut Shared.Modules.PassEgg (dort verzögert geladen: PassEgg -> MeteorEgg -> EggModel). Pivot = Mitte des Eis.
--- static = true: Hybrid-Helix dreht nicht (Enthüllung bewegt die Teile selbst).
function EggModel.buildPassEgg(kind: string, eggId: string?, static: boolean?): Model
	local PassEgg = require(script.Parent:WaitForChild("PassEgg"))
	return PassEgg.build(kind, eggId, static)
end

--- 21.12.2026: Drachen-Ei ("Drache_<Modell>", ReplicatedStorage/EggModels) für ein Bild, mittig und so gross wie die
--- gebauten Eier. nil, wenn die Kopie noch fehlt.
local function dragonPortrait(name: string): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("EggModels")
	local template = folder and folder:FindFirstChild(name)
	if not (template and template:IsA("Model")) then return nil end
	local model = template:Clone()
	for _, v in model:GetDescendants() do
		if v:IsA("BasePart") and EggModel.isDisplayPart(v.Name) then v:Destroy() end
	end
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * 4.4 / math.max(size.X, size.Y, .01))
	local center = model:GetBoundingBox()
	model:PivotTo(CFrame.new(-center.Position) * model:GetPivot())
	return model
end

--- Ei-Id fürs Bild am Ort des Spielers: in der Drachenwelt das Drachen-Ei des Slots, sonst eggId (nur Client).
function EggModel.idHere(eggId: string): string
	local DragonEggs = require(game:GetService("ReplicatedStorage").Shared.Config.DragonEggs) :: any
	local player = game:GetService("Players").LocalPlayer
	local name = player and DragonEggs.modelName(player:GetAttribute("InDrachenwelt"), eggId)
	return if name then DragonEggs.shellPrefix .. name else eggId
end

function EggModel.mount(parent: GuiObject, eggId: string?, zIndex: number?): ViewportFrame
	local old = parent:FindFirstChild("EggPortrait")
	if old then old:Destroy() end
	local frame = Instance.new("ViewportFrame")
	frame.Name = "EggPortrait"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(.5,.5)
	frame.Position,frame.Size = UDim2.fromScale(.5,.48),UDim2.fromScale(.96,.96)
	frame.ZIndex = zIndex or parent.ZIndex+1
	frame.LightDirection = Vector3.new(-.47,-.72,.6)
	frame.Ambient = Color3.fromRGB(185,183,199)
	frame.LightColor = Color3.fromRGB(255,247,225)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 27
	camera.CFrame = CFrame.lookAt(Vector3.new(-3.8,2.36,-9.7),Vector3.new(0,.12,0))
	camera.Parent = frame
	frame.CurrentCamera = camera
	local dragon = if type(eggId) == "string" and eggId:sub(1, 7) == "Drache_" then dragonPortrait(eggId) else nil
	;(dragon or EggModel.build(eggId,"Icon")).Parent = frame
	frame.Parent = parent
	return frame
end

return EggModel
