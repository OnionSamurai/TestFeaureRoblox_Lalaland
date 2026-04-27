--!strict
--[[
	React context so `HandApp` reads battle state from either `HandSessionStore` (production)
	or `HandSessionPreviewStore` (isolated UI dev). Default = production store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))

local sessionStoreContext = React.createContext(HandSessionStore :: any)

return {
	--- Full React context object (`useContext`, `Provider`, etc.).
	Context = sessionStoreContext,
	--- Convenience: `React.createElement(SessionStoreContextModule.Provider, …)` (module table has no `.Provider` on the context itself).
	Provider = sessionStoreContext.Provider,
}
