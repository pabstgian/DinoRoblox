--!strict
-- One active raid view per client. The crowd director consumes this alongside regular battles.
local RaidCrowd = {}
local current: any = nil

function RaidCrowd.set(data: any)
	current = data
end

function RaidCrowd.get(): any
	return current
end

return RaidCrowd
