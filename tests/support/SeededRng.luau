--!strict
-- Deterministic xorshift32 RNG matching the RarityMath.Rng contract.
-- Test-only: gameplay randomness always comes from the server's Random.

local SeededRng = {}

export type Rng = {
	nextNumber: () -> number,
	nextInteger: (min: number, max: number) -> number,
}

function SeededRng.new(seed: number): Rng
	-- Scramble the seed (Knuth multiplicative hash) so neighboring seeds do not
	-- start with near-identical outputs (xorshift diffuses small seeds slowly).
	local state = bit32.band(seed * 2654435761, 0xFFFFFFFF)
	if state == 0 then
		state = 0x9E3779B9
	end
	local function nextU32(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state
	end
	for _ = 1, 8 do
		nextU32()
	end
	return {
		nextNumber = function()
			return nextU32() / 4294967296
		end,
		nextInteger = function(min: number, max: number)
			return min + nextU32() % (max - min + 1)
		end,
	}
end

-- Replays a fixed list of unit values (then repeats the last one).
function SeededRng.scripted(units: { number }): Rng
	local index = 0
	local function nextUnit(): number
		index += 1
		return units[math.min(index, #units)]
	end
	return {
		nextNumber = nextUnit,
		nextInteger = function(min: number, max: number)
			return math.min(max, min + math.floor(nextUnit() * (max - min + 1)))
		end,
	}
end

return SeededRng
