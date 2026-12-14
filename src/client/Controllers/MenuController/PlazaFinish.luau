--!strict
-- Only the lobby's architectural surfaces receive studs. Leave stations, glass, portals and VFX alone.
local Finish = {}
-- 14.12.2026 (Wunsch des Nutzers): keine Lego-Noppen-Textur mehr, nirgends. true = wieder an.
local STUDS_ON = false
local tile = "rbxassetid://125433956941261"
local function add(p: Part, face: Enum.NormalId, pitch: number, alpha: number)
	local t=Instance.new("Texture")
	t.Name="PlazaStuds"
	t.Texture=tile
	t.Face=face
	t.StudsPerTileU=pitch
	t.StudsPerTileV=pitch
	t.Transparency=alpha
	t.Parent=p
end
local function finish(p: Instance)
	if not p:IsA("Part") or p.Shape~=Enum.PartType.Block or p.Transparency>.2 or p:FindFirstChild("PlazaStuds") then return end
	local parent=p.Parent
	if not parent then return end
	local size=p.Size
	if parent.Name=="Ground" and math.min(size.X,size.Z)>4 and size.Y<10 then
		p.Material=Enum.Material.SmoothPlastic
		p.Color=p.Color:Lerp(Color3.fromRGB(126,151,187),.57)
		add(p,Enum.NormalId.Top,5.5,.22)
	elseif parent.Name=="Tribune" and (p.Name:match("^TierDeck") or p.Name:match("^Stair%d")) then
		add(p,Enum.NormalId.Top,6,.39)
	elseif parent.Name=="Walls" and p.Name=="Wall" and math.max(size.X,size.Z)>10 then
		local wide=size.X>size.Z
		add(p,if wide then Enum.NormalId.Front else Enum.NormalId.Left,8,.43)
		add(p,if wide then Enum.NormalId.Back else Enum.NormalId.Right,8,.43)
	end
end
local function lobby(folder: Instance)
	if folder.Name~="Lobby" then return end
	folder.DescendantAdded:Connect(finish)
	for _,part in folder:GetDescendants() do finish(part) end
end
local function region(age: Instance)
	age.ChildAdded:Connect(lobby)
	for _,v in age:GetChildren() do lobby(v) end
end
function Finish.start()
	if not STUDS_ON then return end
	local map=workspace:WaitForChild("MapNeu",40)
	if not map then return end
	map.ChildAdded:Connect(region)
	for _,age in map:GetChildren() do region(age) end
end
return Finish
