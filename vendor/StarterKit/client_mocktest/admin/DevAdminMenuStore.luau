--!strict
--[[
	Minimal client-side store for Dev Admin Menu visibility + status text.
]]

local DevAdminMenuStore = {
	_visible = false,
	_status = "",
	_listeners = {} :: { () -> () },
}

function DevAdminMenuStore.subscribe(fn: () -> ())
	table.insert(DevAdminMenuStore._listeners, fn)
	return function()
		local idx = table.find(DevAdminMenuStore._listeners, fn)
		if idx then
			table.remove(DevAdminMenuStore._listeners, idx)
		end
	end
end

local function notify()
	for _, fn in DevAdminMenuStore._listeners do
		task.defer(fn)
	end
end

function DevAdminMenuStore.getVisible(): boolean
	return DevAdminMenuStore._visible
end

function DevAdminMenuStore.setVisible(v: boolean)
	DevAdminMenuStore._visible = v
	notify()
end

function DevAdminMenuStore.toggleVisible()
	DevAdminMenuStore.setVisible(not DevAdminMenuStore._visible)
end

function DevAdminMenuStore.getStatus(): string
	return DevAdminMenuStore._status
end

function DevAdminMenuStore.setStatus(text: string)
	DevAdminMenuStore._status = text
	notify()
end

return DevAdminMenuStore
