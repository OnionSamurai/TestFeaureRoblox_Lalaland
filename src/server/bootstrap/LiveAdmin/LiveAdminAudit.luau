--!strict

local HttpService = game:GetService("HttpService")

local LiveAdminAudit = {}

function LiveAdminAudit.log(admin: Player, action: string, payload: { [string]: any })
	local entry = {
		id = HttpService:GenerateGUID(false),
		at = os.time(),
		placeId = game.PlaceId,
		jobId = game.JobId,
		adminUserId = admin.UserId,
		action = action,
		payload = payload,
	}
	print(("[LiveAdmin] %s"):format(HttpService:JSONEncode(entry)))
end

return LiveAdminAudit
