--!strict
--[[
	Live Admin panel visibility + status.
]]

local LiveAdminStore = {
	_visible = false,
	_status = "",
	_listeners = {} :: { () -> () },
}

function LiveAdminStore.subscribe(fn: () -> ())
	table.insert(LiveAdminStore._listeners, fn)
	return function()
		local idx = table.find(LiveAdminStore._listeners, fn)
		if idx then
			table.remove(LiveAdminStore._listeners, idx)
		end
	end
end

local function notify()
	for _, fn in LiveAdminStore._listeners do
		task.defer(fn)
	end
end

function LiveAdminStore.getVisible(): boolean
	return LiveAdminStore._visible
end

function LiveAdminStore.setVisible(v: boolean)
	LiveAdminStore._visible = v
	notify()
end

function LiveAdminStore.toggleVisible()
	LiveAdminStore.setVisible(not LiveAdminStore._visible)
end

function LiveAdminStore.getStatus(): string
	return LiveAdminStore._status
end

function LiveAdminStore.setStatus(text: string)
	LiveAdminStore._status = text
	notify()
end

return LiveAdminStore
