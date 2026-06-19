--[[
	Ephemeral UI state for LiveAdmin panel.
]]

export type PlayerRow = { userId: number, name: string }
export type ModifierRow = { id: string, scope: string, stat: string, op: string, value: number }

export type PanelSnapshot = {
	open: boolean,
	players: { PlayerRow },
	modifiers: { ModifierRow },
	durationPresets: { string },
	actions: { [string]: boolean }?,
	statusMessage: string?,
	statusOk: boolean?,
}

local state: PanelSnapshot = {
	open = false,
	players = {},
	modifiers = {},
	durationPresets = { "15m", "30m", "1h", "2h", "24h" },
	statusMessage = nil,
	statusOk = nil,
}

local listeners: { () -> () } = {}

local LiveAdminStore = {}

function LiveAdminStore.get(): PanelSnapshot
	return state
end

function LiveAdminStore.set(partial: { [string]: any })
	for k, v in partial do
		(state :: any)[k] = v
	end
	for _, cb in listeners do
		cb()
	end
end

function LiveAdminStore.subscribe(cb: () -> ()): () -> ()
	table.insert(listeners, cb)
	return function()
		local idx = table.find(listeners, cb)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

return LiveAdminStore
