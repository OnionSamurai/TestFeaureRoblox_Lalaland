--!strict
--[[
	Optional audit log hook for Live Admin actions.
]]

local LiveAdminAudit = {}

function LiveAdminAudit.log(_player: Player, _action: string, _detail: { [string]: any }?)
	-- Extend: DataStore, external webhook, or Studio print.
end

return LiveAdminAudit
