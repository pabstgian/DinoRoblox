-- 21.12.2026 (Wunsch des Nutzers): neue Kleider für die eckigen Trainer-Figuren, gleiches Format wie Wardrobe.
-- Kurzform: Körperteil, Farbe, Breite, Höhe, Tiefe, x, y, z, Drehung um z (Grad), "round". Teile mit "Both" gibt es links und rechts.
local kits = {
	armor = {
		{"UpperTorso","accent",2.08,.98,1.1, 0,.28,0},
		{"UpperTorso","coat",2.05,.52,1.06, 0,-.5,0},
		{"UpperTorso","trim",2.13,.12,1.15, 0,-.2,0},
		{"UpperTorso","trim",.52,.52,.1, 0,.32,-.58, 45},
		{"UpperTorso","gem",.3,.3,.08, 0,.32,-.65, 45},
		{"LowerTorso","dark",2.1,.36,1.14, 0,0,0},
		{"LowerTorso","trim",.46,.34,.1, 0,0,-.6},
		{"LowerTorso","coat",.6,.95,.08, 0,-.55,-.58},
		{"LowerTorso","accent",.62,.66,.12, .66,-.42,-.57, 6},
		{"LowerTorso","accent",.62,.66,.12, -.66,-.42,-.57, -6},
		{"BothUpperArm","accent",1.32,.44,1.32, 0,.46,0},
		{"BothUpperArm","trim",1.38,.1,1.38, 0,.24,0},
		{"BothUpperArm","accent",1.02,.2,1.02, 0,.76,0},
		{"BothLowerArm","accent",1.12,.6,1.12, 0,-.2,0},
		{"BothLowerArm","trim",1.17,.1,1.17, 0,.1,0},
		{"BothLowerLeg","accent",1.1,.74,1.1, 0,-.12,0},
		{"BothLowerLeg","trim",1.14,.1,1.14, 0,.27,0},
		{"BothLowerLeg","trim",.5,.36,.14, 0,.46,-.52, 45},
		{"BothFoot","accent",1.08,.3,1.12, 0,0,-.04},
	},
	robe = {
		{"UpperTorso","accent",.86,1.62,.08, 0,0,-.51},
		{"UpperTorso","trim",.1,1.62,.1, .46,0,-.52},
		{"UpperTorso","trim",.1,1.62,.1, -.46,0,-.52},
		{"UpperTorso","accent",1.5,.3,1.16, 0,.72,0},
		{"UpperTorso","trim",.42,.42,.1, 0,.5,-.6, 45},
		{"UpperTorso","gem",.25,.25,.08, 0,.5,-.67, 45},
		{"LowerTorso","trim",2.12,.32,1.16, 0,.05,0},
		{"LowerTorso","coat",2.2,.8,1.2, 0,-.5,0},
		{"LowerTorso","coat",2.36,.9,1.32, 0,-1.3,0},
		{"LowerTorso","accent",.8,1.64,.08, 0,-.92,-.67},
		{"LowerTorso","trim",2.42,.14,1.38, 0,-1.7,0},
		{"BothUpperArm","accent",1.16,.3,1.16, 0,.5,0},
		{"BothLowerArm","coat",1.24,.5,1.24, 0,.12,0},
		{"BothLowerArm","coat",1.36,.36,1.36, 0,-.26,0},
		{"BothLowerArm","trim",1.42,.12,1.42, 0,-.45,0},
	},
	warrior = {
		{"UpperTorso","trim",1.9,.2,1.14, 0,.7,0},
		{"UpperTorso","trim",1.3,.2,.12, 0,.52,-.54},
		{"UpperTorso","trim",.7,.2,.12, 0,.34,-.54},
		{"UpperTorso","gem",.28,.28,.1, 0,.42,-.6, 45},
		{"UpperTorso","dark",.24,2,.07, 0,-.05,.54, 45},
		{"UpperTorso","dark",.24,2,.07, 0,-.05,.54, -45},
		{"LowerTorso","trim",2.12,.36,1.16, 0,.06,0},
		{"LowerTorso","gem",.3,.2,.08, 0,.06,-.62},
		{"LowerTorso","coat",2.1,.72,1.12, 0,-.44,0},
		{"LowerTorso","accent",.7,1.25,.1, 0,-.7,-.6},
		{"LowerTorso","trim",.74,.12,.12, 0,-1.28,-.6},
		{"BothUpperArm","trim",1.08,.16,1.08, 0,.1,0},
		{"BothUpperArm","coat",1.12,.36,1.12, 0,.45,0},
		{"BothLowerArm","coat",1.08,.62,1.08, 0,-.16,0},
		{"BothLowerArm","trim",1.13,.1,1.13, 0,.15,0},
		{"BothLowerArm","trim",1.13,.1,1.13, 0,-.44,0},
		{"BothLowerLeg","coat",1.06,.6,1.06, 0,-.2,0},
		{"BothLowerLeg","trim",1.11,.1,1.11, 0,.12,0},
	},
	rock = {
		{"UpperTorso","coat",2.2,.6,1.24, 0,.5,0},
		{"UpperTorso","accent",.9,.5,.16, .5,.34,-.62, 12},
		{"UpperTorso","accent",.8,.44,.16, -.52,.3,-.62, -14},
		{"UpperTorso","gem",.16,.8,.1, .06,-.2,-.52, 28},
		{"UpperTorso","gem",.13,.5,.1, -.28,-.36,-.52, -34},
		{"UpperTorso","gem",.5,.5,.16, 0,.44,-.7, 45},
		{"LowerTorso","coat",2.12,.42,1.16, 0,0,0},
		{"BothUpperArm","accent",1.36,.6,1.36, 0,.42,0, 10},
		{"BothUpperArm","coat",.8,.5,.8, 0,.84,.05, 24},
		{"BothUpperArm","gem",.3,.5,.3, 0,1.1,0, 24},
		{"BothLowerArm","coat",1.24,.7,1.24, 0,-.12,0, 4},
		{"BothLowerArm","gem",1.27,.09,1.27, 0,.02,0, 8},
		{"BothHand","accent",1.28,.4,1.28, 0,0,0},
		{"BothLowerLeg","coat",1.2,.66,1.2, 0,-.16,0, -4},
		{"BothLowerLeg","gem",1.23,.08,1.23, 0,.04,0, 6},
		{"BothFoot","accent",1.18,.32,1.22, 0,.01,0},
	},
}

local out = {}
for name, list in kits do
	out[name] = {}
	for _, d in list do
		local both = d[1]:sub(1, 4) == "Both"
		for _, side in (if both then { "Left", "Right" } else { "" }) do
			-- gespiegelt: rechts dreht andersherum
			local turn = math.rad(d[9] or 0) * (if side == "Left" then -1 else 1)
			local x = d[6] * (if side == "Left" then -1 else 1)
			local c, s = math.cos(turn), math.sin(turn)
			table.insert(out[name], { if both then side .. d[1]:sub(5) else d[1], d[2], d[10] or "box",
				d[3], d[4], d[5], x, d[7], d[8], c, -s, 0, s, c, 0, 0, 0, 1 })
		end
	end
end
return out
