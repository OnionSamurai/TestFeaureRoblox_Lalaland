export type ServerEntry = {
	key: string,
	label: string,
	description: string,
	policyKey: string,
}

export type ClientEntry = {
	key: string,
	label: string,
	description: string,
	policyKey: string,
	side: string,
	category: string?,
}

export type PanelSnapshot = {
	open: boolean,
	serverEntries: { ServerEntry },
	clientEntries: { ClientEntry },
	statusMessage: string?,
	statusOk: boolean?,
}

local state: PanelSnapshot = {
	open = false,
	serverEntries = {},
	clientEntries = {},
}

local listeners: { () -> () } = {}

local DevAdminMenuStore = {}

function DevAdminMenuStore.get(): PanelSnapshot
	return state
end

function DevAdminMenuStore.set(partial: { [string]: any })
	for k, v in partial do
		(state :: any)[k] = v
	end
	for _, cb in listeners do
		cb()
	end
end

function DevAdminMenuStore.subscribe(cb: () -> ()): () -> ()
	table.insert(listeners, cb)
	return function()
		local idx = table.find(listeners, cb)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

return DevAdminMenuStore
