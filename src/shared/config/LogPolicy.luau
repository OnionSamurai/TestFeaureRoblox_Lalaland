--!strict

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(script.Parent:WaitForChild("MocktestPolicy"))

local LogPolicy = {}

LogPolicy.Levels = table.freeze({
	ERROR = 1,
	WARN = 2,
	INFO = 3,
	DEBUG = 4,
	TRACE = 5,
})

local DEFAULT_BUFFER_SIZE = 300
local PRODUCTION_BUILD_CHANNEL = "production"

local function readBuildChannel(): string?
	local flags = ReplicatedStorage:FindFirstChild("BuildFlags")
	if not flags then
		return nil
	end
	local channel = flags:FindFirstChild("BuildChannel")
	if channel and channel:IsA("StringValue") then
		local raw = string.lower(string.gsub(channel.Value, "%s+", ""))
		if raw ~= "" then
			return raw
		end
	end
	return nil
end

function LogPolicy.getMinLevelName(): string
	local buildChannel = readBuildChannel()
	if buildChannel == PRODUCTION_BUILD_CHANNEL then
		return "WARN"
	end
	if RunService:IsStudio() then
		return "DEBUG"
	end
	if MocktestPolicy.enabled() then
		return "DEBUG"
	end
	return "WARN"
end

function LogPolicy.getBufferSize(): number
	return DEFAULT_BUFFER_SIZE
end

function LogPolicy.shouldEmitSensitiveLogs(): boolean
	local buildChannel = readBuildChannel()
	if buildChannel == PRODUCTION_BUILD_CHANNEL then
		return false
	end
	return true
end

return LogPolicy
