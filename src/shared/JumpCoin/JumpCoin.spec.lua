return function()
	local JumpCoin = require(script.Parent)

	describe("JumpCoin", function()
		it("defaults should remain stable", function()
			expect(JumpCoin.DEFAULT_BONUS).to.equal(50)
			expect(JumpCoin.DEFAULT_COOLDOWN_SEC).to.equal(2)
		end)

		it("addCoins should add amount to data.Coins", function()
			local data = { Coins = 100 }
			local result = JumpCoin.addCoins(data, 50)
			expect(result).to.equal(150)
			expect(data.Coins).to.equal(150)
		end)

		it("addCoins should reject amount <= 0", function()
			local data = { Coins = 100 }
			expect(function()
				JumpCoin.addCoins(data, 0)
			end).to.throw()
		end)

		it("canGrantJumpReward should allow when cooldown passed", function()
			local lastJump = 0
			local now = 2
			expect(JumpCoin.canGrantJumpReward(lastJump, 1, now)).to.equal(true)
		end)

		it("canGrantJumpReward should block when within cooldown", function()
			local lastJump = 1
			local now = 1.5
			expect(JumpCoin.canGrantJumpReward(lastJump, 1, now)).to.equal(false)
		end)

		it("handleJump should grant coins when cooldown passed", function()
			local profile = { Data = { Coins = 100 } }
			local lastJump = 0
			local now = 2
			local newLastJump, granted = JumpCoin.handleJump(profile, lastJump, now, 1, 50)
			expect(granted).to.equal(true)
			expect(newLastJump).to.equal(2)
			expect(profile.Data.Coins).to.equal(150)
		end)

		it("handleJump should not grant when within cooldown", function()
			local profile = { Data = { Coins = 100 } }
			local lastJump = 1
			local now = 1.5
			local newLastJump, granted = JumpCoin.handleJump(profile, lastJump, now, 1, 50)
			expect(granted).to.equal(false)
			expect(newLastJump).to.equal(1)
			expect(profile.Data.Coins).to.equal(100)
		end)

		it("handleJump should grant on first jump (nil lastJumpTime)", function()
			local profile = { Data = { Coins = 0 } }
			local now = 5
			local newLastJump, granted = JumpCoin.handleJump(profile, nil, now, 1, 50)
			expect(granted).to.equal(true)
			expect(newLastJump).to.equal(5)
			expect(profile.Data.Coins).to.equal(50)
		end)
	end)
end
