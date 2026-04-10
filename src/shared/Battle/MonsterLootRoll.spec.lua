return function()
	local MonsterLootRoll = require(script.Parent:WaitForChild("MonsterLootRoll"))

	describe("MonsterLootRoll", function()
		it("rollItemIds returns empty when no entries", function()
			local rng = Random.new(42)
			local out = MonsterLootRoll.rollItemIds({}, 3, rng)
			expect(#out).to.equal(0)
		end)

		it("rollItemIds skips none and empty ids", function()
			local rng = Random.new(999)
			local entries = {
				{ itemId = "none", weight = 1 },
				{ itemId = "a", weight = 1000000 },
			}
			local out = MonsterLootRoll.rollItemIds(entries, 1, rng)
			expect(#out).to.equal(1)
			expect(out[1]).to.equal("a")
		end)

		it("rollItemIds respects fixed Random seed for determinism", function()
			local entries = {
				{ itemId = "x", weight = 1 },
				{ itemId = "y", weight = 1 },
			}
			local a = MonsterLootRoll.rollItemIds(entries, 1, Random.new(12345))
			local b = MonsterLootRoll.rollItemIds(entries, 1, Random.new(12345))
			expect(#a).to.equal(1)
			expect(#b).to.equal(1)
			expect(a[1]).to.equal(b[1])
		end)
	end)
end
