--!strict

type VfxPayload = any
type VfxHandler = (payload: VfxPayload?) -> ()

local handlers: { [string]: VfxHandler } = {}

local VfxManager = {}

function VfxManager.register(vfxId: string, handler: VfxHandler)
	assert(type(vfxId) == "string" and #vfxId > 0, "vfxId must be non-empty string")
	assert(type(handler) == "function", "handler must be function")
	handlers[vfxId] = handler
end

function VfxManager.unregister(vfxId: string)
	handlers[vfxId] = nil
end

function VfxManager.play(vfxId: string, payload: VfxPayload?)
	local handler = handlers[vfxId]
	if not handler then
		warn("[VfxManager] No handler registered for:", vfxId)
		return
	end
	handler(payload)
end

function VfxManager.has(vfxId: string): boolean
	return handlers[vfxId] ~= nil
end

return VfxManager
