--!strict

export type HarnessSnapshot = {
	open: boolean,
	healLoadState: string,
	statusMessage: string?,
	statusOk: boolean?,
}

local state: HarnessSnapshot = {
	open = false,
	healLoadState = "Queued",
}

local listeners: { () -> () } = {}

local VfxCloudHarnessStore = {}

function VfxCloudHarnessStore.get(): HarnessSnapshot
	return state
end

function VfxCloudHarnessStore.set(partial: { [string]: any })
	for k, v in partial do
		(state :: any)[k] = v
	end
	for _, cb in listeners do
		cb()
	end
end

function VfxCloudHarnessStore.subscribe(cb: () -> ()): () -> ()
	table.insert(listeners, cb)
	return function()
		local idx = table.find(listeners, cb)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

return VfxCloudHarnessStore
