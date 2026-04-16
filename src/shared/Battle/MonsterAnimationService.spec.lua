return function()
	local MonsterAnimationService = require(script.Parent:WaitForChild("MonsterAnimationService"))

	local function sampleConfig(overrides)
		local base = {
			imageAssetId = 123456,
			textureWidthPx = 256,
			textureHeightPx = 256,
			gridColumns = 4,
			gridRows = 4,
			ranges = {
				{ name = "idle", from = 1, to = 4 },
				{ name = "hurt", from = 5, to = 6 },
			},
		}
		if overrides then
			for k, v in overrides do
				base[k] = v
			end
		end
		return base
	end

	describe("MonsterAnimationService", function()
		describe("normalizeAssetUri", function()
			it("wraps numeric id as rbxassetid", function()
				expect(MonsterAnimationService.normalizeAssetUri(42)).to.equal("rbxassetid://42")
			end)

			it("wraps bare numeric string as rbxassetid", function()
				expect(MonsterAnimationService.normalizeAssetUri("9876543210")).to.equal("rbxassetid://9876543210")
			end)

			it("preserves full rbxassetid uri", function()
				expect(MonsterAnimationService.normalizeAssetUri("rbxassetid://1")).to.equal("rbxassetid://1")
			end)
		end)

		describe("validate", function()
			it("accepts a valid 4x4 config with ranges", function()
				local ok, err = MonsterAnimationService.validate(sampleConfig())
				expect(ok).to.equal(true)
				expect(err).to.equal(nil)
			end)

			it("rejects zero grid columns", function()
				local ok, err = MonsterAnimationService.validate(sampleConfig({ gridColumns = 0 }))
				expect(ok).to.equal(false)
				expect(type(err)).to.equal("string")
			end)

			it("rejects range extending past grid", function()
				local ok, err = MonsterAnimationService.validate(sampleConfig({
					ranges = { { name = "bad", from = 1, to = 17 } },
				}))
				expect(ok).to.equal(false)
				expect(string.find(err :: string, "exceeds grid")).to.be.ok()
			end)

			it("rejects invalid from/to order", function()
				local ok = MonsterAnimationService.validate(sampleConfig({
					ranges = { { name = "bad", from = 3, to = 2 } },
				}))
				expect(ok).to.equal(false)
			end)
		end)

		describe("frameIndexToRect", function()
			it("maps first cell to top-left quadrant for 4x4 on 256px", function()
				local r = MonsterAnimationService.frameIndexToRect(sampleConfig(), 1)
				expect(r.offsetX).to.equal(0)
				expect(r.offsetY).to.equal(0)
				expect(r.width).to.equal(64)
				expect(r.height).to.equal(64)
			end)

			it("maps frame 5 to second row first column", function()
				local r = MonsterAnimationService.frameIndexToRect(sampleConfig(), 5)
				expect(r.offsetX).to.equal(0)
				expect(r.offsetY).to.equal(64)
			end)

			it("maps last cell in 4x4", function()
				local r = MonsterAnimationService.frameIndexToRect(sampleConfig(), 16)
				expect(r.offsetX).to.equal(192)
				expect(r.offsetY).to.equal(192)
			end)
		end)

		describe("getFrameIndicesForRange", function()
			it("returns idle frames 1-4", function()
				local idx = MonsterAnimationService.getFrameIndicesForRange(sampleConfig(), "idle")
				expect(#idx).to.equal(4)
				expect(idx[1]).to.equal(1)
				expect(idx[4]).to.equal(4)
			end)

			it("returns hurt frames 5-6", function()
				local idx = MonsterAnimationService.getFrameIndicesForRange(sampleConfig(), "hurt")
				expect(#idx).to.equal(2)
				expect(idx[1]).to.equal(5)
				expect(idx[2]).to.equal(6)
			end)

			it("returns empty for unknown range name", function()
				local idx = MonsterAnimationService.getFrameIndicesForRange(sampleConfig(), "missing")
				expect(#idx).to.equal(0)
			end)
		end)

		describe("getFrameRectsForRange", function()
			it("returns rects matching indices", function()
				local rects = MonsterAnimationService.getFrameRectsForRange(sampleConfig(), "hurt")
				expect(#rects).to.equal(2)
				expect(rects[1].offsetY).to.equal(64)
				expect(rects[2].offsetX).to.equal(64)
				expect(rects[2].offsetY).to.equal(64)
			end)
		end)

		describe("findRange", function()
			it("returns range by name", function()
				local r = MonsterAnimationService.findRange(sampleConfig(), "idle")
				expect(r).to.be.ok()
				expect(r.from).to.equal(1)
				expect(r.to).to.equal(4)
			end)
		end)

		describe("getSpriteSheet (embedded on monster def)", function()
			it("returns nil when monster has no spriteSheet", function()
				expect(MonsterAnimationService.getSpriteSheet({})).to.equal(nil)
			end)

			it("returns the same table for rect helpers", function()
				local monster = {
					id = "monster_test",
					spriteSheet = sampleConfig(),
				}
				local sheet = MonsterAnimationService.getSpriteSheet(monster)
				expect(sheet).to.be.ok()
				local r = MonsterAnimationService.frameIndexToRect(sheet :: any, 1)
				expect(r.width).to.equal(64)
			end)
		end)

		describe("preferredFlipbookRangeName / flipbookFrameIndices", function()
			it("prefers idle when present", function()
				expect(MonsterAnimationService.preferredFlipbookRangeName(sampleConfig())).to.equal("idle")
			end)

			it("flipbookFrameIndices uses idle by default", function()
				local idx = MonsterAnimationService.flipbookFrameIndices(sampleConfig(), nil)
				expect(#idx).to.equal(4)
				expect(idx[1]).to.equal(1)
			end)

			it("flipbookFrameIndices honors explicit range name", function()
				local idx = MonsterAnimationService.flipbookFrameIndices(sampleConfig(), "hurt")
				expect(#idx).to.equal(2)
			end)
		end)
	end)
end
