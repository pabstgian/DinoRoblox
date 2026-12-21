--!strict
-- Approved images shared with the Dinosaurr experience. One Content per finish.
local tiles: {[string]: Content} = {
	Scales = Content.fromUri("rbxassetid://131754514840925"),
	Hide = Content.fromUri("rbxassetid://93526712955501"),
	Armor = Content.fromUri("rbxassetid://137829185037796"),
	Belly = Content.fromUri("rbxassetid://134852952085619"),
	Horn = Content.fromUri("rbxassetid://117532684201559"),
	Fur = Content.fromUri("rbxassetid://90218609225137"),
}
return table.freeze({
	get = function(name: string): Content
		return assert(tiles[name], "Unknown dinosaur finish " .. name)
	end,
})
