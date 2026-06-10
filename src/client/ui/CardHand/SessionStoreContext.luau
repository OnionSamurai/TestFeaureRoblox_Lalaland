--!strict
--[[
	React context for `HandApp` battle state. Default = production `HandSessionStore`.
	Mocktest UI preview supplies its own `Provider` value from `client_mocktest/`.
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
