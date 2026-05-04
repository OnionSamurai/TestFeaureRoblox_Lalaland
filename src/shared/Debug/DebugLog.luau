--!strict

local HttpService = game:GetService("HttpService")

local LogPolicy = require(script.Parent.Parent:WaitForChild("config"):WaitForChild("LogPolicy"))

type Context = { [string]: any }

type LogRecord = {
	seq: number,
	level: string,
	scope: string,
	event: string,
	message: string,
	ts: number,
	context: Context?,
}

type Logger = {
	withContext: (self: Logger, extraContext: Context?) -> Logger,
	error: (self: Logger, event: string, message: string, context: Context?) -> (),
	warn: (self: Logger, event: string, message: string, context: Context?) -> (),
	info: (self: Logger, event: string, message: string, context: Context?) -> (),
	debug: (self: Logger, event: string, message: string, context: Context?) -> (),
	trace: (self: Logger, event: string, message: string, context: Context?) -> (),
	errorSensitive: (self: Logger, event: string, message: string, context: Context?) -> (),
	warnSensitive: (self: Logger, event: string, message: string, context: Context?) -> (),
	infoSensitive: (self: Logger, event: string, message: string, context: Context?) -> (),
	debugSensitive: (self: Logger, event: string, message: string, context: Context?) -> (),
	traceSensitive: (self: Logger, event: string, message: string, context: Context?) -> (),
}

local LEVELS: { [string]: number } = LogPolicy.Levels
local LEVEL_NAMES: { string } = { "ERROR", "WARN", "INFO", "DEBUG", "TRACE" }

local minLevel = LEVELS[LogPolicy.getMinLevelName()] or LEVELS.WARN
local scopeMinLevels: { [string]: number } = {}

local bufferSize = math.max(10, math.floor(LogPolicy.getBufferSize()))
local buffer: { LogRecord } = {}
local nextSeq = 0
local emitSensitiveLogs = LogPolicy.shouldEmitSensitiveLogs()

local DebugLog = {}

local function cloneContext(context: Context?): Context?
	if context == nil then
		return nil
	end
	local out: Context = {}
	for key, value in pairs(context) do
		out[key] = value
	end
	return out
end

local function mergeContexts(baseContext: Context?, extraContext: Context?): Context?
	if baseContext == nil and extraContext == nil then
		return nil
	end
	local merged = cloneContext(baseContext) or {}
	if extraContext ~= nil then
		for key, value in pairs(extraContext) do
			merged[key] = value
		end
	end
	return merged
end

local function normalizeLevel(levelName: string): number?
	local upper = string.upper(levelName)
	return LEVELS[upper]
end

local function levelNameByValue(levelValue: number): string
	for _, name in ipairs(LEVEL_NAMES) do
		if LEVELS[name] == levelValue then
			return name
		end
	end
	return "INFO"
end

local function shouldLog(scopeName: string, levelValue: number): boolean
	local scopeLevel = scopeMinLevels[scopeName]
	local threshold = if scopeLevel ~= nil then scopeLevel else minLevel
	return levelValue <= threshold
end

local function safeJsonEncode(context: Context?): string?
	if context == nil then
		return nil
	end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(context)
	end)
	if not ok then
		return nil
	end
	return encoded
end

local function pushRecord(record: LogRecord)
	table.insert(buffer, record)
	if #buffer > bufferSize then
		table.remove(buffer, 1)
	end
end

local function toLine(record: LogRecord): string
	local encodedContext = safeJsonEncode(record.context)
	local prefix = ("[%s][%s][%s] %s"):format(record.level, record.scope, record.event, record.message)
	if encodedContext ~= nil then
		return ("%s | %s"):format(prefix, encodedContext)
	end
	return prefix
end

local function emit(
	scopeName: string,
	levelName: string,
	event: string,
	message: string,
	context: Context?,
	isSensitive: boolean?
)
	local levelValue = normalizeLevel(levelName)
	if levelValue == nil then
		return
	end
	if isSensitive == true and not emitSensitiveLogs then
		return
	end
	if not shouldLog(scopeName, levelValue) then
		return
	end

	nextSeq += 1
	local record: LogRecord = {
		seq = nextSeq,
		level = levelNameByValue(levelValue),
		scope = scopeName,
		event = event,
		message = message,
		ts = DateTime.now().UnixTimestampMillis,
		context = cloneContext(context),
	}
	pushRecord(record)

	local line = toLine(record)
	if levelValue <= LEVELS.WARN then
		warn(line)
	else
		print(line)
	end
end

local function buildLogger(scopeName: string, baseContext: Context?): Logger
	local logger = {} :: any

	function logger:withContext(extraContext: Context?): Logger
		return buildLogger(scopeName, mergeContexts(baseContext, extraContext))
	end

	function logger:error(event: string, message: string, context: Context?)
		emit(scopeName, "ERROR", event, message, mergeContexts(baseContext, context), false)
	end

	function logger:warn(event: string, message: string, context: Context?)
		emit(scopeName, "WARN", event, message, mergeContexts(baseContext, context), false)
	end

	function logger:info(event: string, message: string, context: Context?)
		emit(scopeName, "INFO", event, message, mergeContexts(baseContext, context), false)
	end

	function logger:debug(event: string, message: string, context: Context?)
		emit(scopeName, "DEBUG", event, message, mergeContexts(baseContext, context), false)
	end

	function logger:trace(event: string, message: string, context: Context?)
		emit(scopeName, "TRACE", event, message, mergeContexts(baseContext, context), false)
	end

	function logger:errorSensitive(event: string, message: string, context: Context?)
		emit(scopeName, "ERROR", event, message, mergeContexts(baseContext, context), true)
	end

	function logger:warnSensitive(event: string, message: string, context: Context?)
		emit(scopeName, "WARN", event, message, mergeContexts(baseContext, context), true)
	end

	function logger:infoSensitive(event: string, message: string, context: Context?)
		emit(scopeName, "INFO", event, message, mergeContexts(baseContext, context), true)
	end

	function logger:debugSensitive(event: string, message: string, context: Context?)
		emit(scopeName, "DEBUG", event, message, mergeContexts(baseContext, context), true)
	end

	function logger:traceSensitive(event: string, message: string, context: Context?)
		emit(scopeName, "TRACE", event, message, mergeContexts(baseContext, context), true)
	end

	return logger :: Logger
end

function DebugLog.scope(scopeName: string): Logger
	return buildLogger(scopeName, nil)
end

function DebugLog.setMinLevel(levelName: string)
	local levelValue = normalizeLevel(levelName)
	if levelValue ~= nil then
		minLevel = levelValue
	end
end

function DebugLog.getMinLevelName(): string
	return levelNameByValue(minLevel)
end

function DebugLog.setScopeMinLevel(scopeName: string, levelName: string?)
	if levelName == nil then
		scopeMinLevels[scopeName] = nil
		return
	end
	local levelValue = normalizeLevel(levelName)
	if levelValue ~= nil then
		scopeMinLevels[scopeName] = levelValue
	end
end

function DebugLog.getRecent(limit: number?): { LogRecord }
	local out: { LogRecord } = {}
	local n = if type(limit) == "number" then math.max(1, math.floor(limit)) else #buffer
	local startAt = math.max(1, #buffer - n + 1)
	for i = startAt, #buffer do
		out[#out + 1] = buffer[i]
	end
	return out
end

function DebugLog.getBySession(sessionId: string, limit: number?): { LogRecord }
	local out: { LogRecord } = {}
	local n = if type(limit) == "number" then math.max(1, math.floor(limit)) else #buffer
	for i = #buffer, 1, -1 do
		local record = buffer[i]
		if record.context ~= nil and record.context.sessionId == sessionId then
			table.insert(out, 1, record)
			if #out >= n then
				break
			end
		end
	end
	return out
end

function DebugLog.clear()
	table.clear(buffer)
end

return DebugLog
