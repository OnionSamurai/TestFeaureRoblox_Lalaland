--!strict
--[[
	Shared math for companion summon follow offset (server + client can match).
	Anchor offsets and motion come from `config/SummonFollowerConfig.luau`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SummonFollowerConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("SummonFollowerConfig")
)

local SummonFollowerLayout = {}

function SummonFollowerLayout.hashSeed(id: string): number
	local n = 0
	for i = 1, math.min(#id, 24) do
		n += string.byte(id, i) * (i * 17)
	end
	return n * 0.001
end

local TAU = math.pi * 2

--- Stable radians in [0, τ) from id so each summon (and each player’s `ambient_<userId>`) wiggles out of phase.
function SummonFollowerLayout.wigglePhaseRad(id: string): number
	local n = 0
	for i = 1, math.min(#id, 48) do
		n += string.byte(id, i) * (i * 131)
	end
	return math.fmod(n * 0.6180339887498949, TAU)
end

function SummonFollowerLayout.computeIdealCFrame(hrp: BasePart, summonEntityId: string, clock: number): CFrame
	local cfg = SummonFollowerConfig.get()
	local motion = cfg.motion
	local look = hrp.CFrame.LookVector
	local right = hrp.CFrame.RightVector
	local up = hrp.CFrame.UpVector
	local back = -look

	local seed = SummonFollowerLayout.hashSeed(summonEntityId)
	local phase = SummonFollowerLayout.wigglePhaseRad(summonEntityId)
	local u = clock * motion.fig8Speed + phase
	local figX = motion.fig8Amplitude * math.sin(u)
	local figB = motion.fig8Amplitude * cfg.fig8SecondaryScale * math.sin(2 * u)
	-- Extra offset so vertical lobe is not a fixed harmonic of the horizontal figure-8 for every id.
	local figY = motion.fig8Amplitude * cfg.fig8VerticalScale * math.sin(u * 1.37 + phase * 0.73)
	local drift = right * figX + back * figB + up * figY

	local nt = clock * cfg.noiseFreq + phase * (1 / TAU)
	local n1 = math.noise(nt, seed, 0.1)
	local n2 = math.noise(nt * 1.07, seed, 2.2)
	local n3 = math.noise(nt * 0.93, seed, 4.4)
	local jitter = (right * n1 + up * n2 + back * n3) * cfg.noiseScale

	local basePos = hrp.Position
		+ up * cfg.anchorUpStuds
		- look * cfg.anchorBackStuds
		+ right * cfg.anchorRightStuds
	local targetPos = basePos + drift + jitter

	-- Face with player yaw only: keep summon "front" aligned to player's front on Y axis.
	-- This intentionally ignores pitch/roll from path/motion so orientation stays readable in combat.
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 1e-6 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end
	return CFrame.lookAt(targetPos, targetPos + flatLook, Vector3.yAxis)
end

return SummonFollowerLayout
