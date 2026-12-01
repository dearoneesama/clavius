-- LeetCode 1480. Running Sum of 1d Array (Easy)
---@clavius begin

--[[@spec
---@param nums integer[]
---@param k Nat
---@return Int
---@decrease k
local function prefix(nums, k)
    if k == 0 then
        return 0
    end
    return prefix(nums, k - 1) + nums[k]
end
]]

---@param nums integer[]
---@pre 1 <= #nums and #nums <= 1000
---@pre forall(function(i) return implies(1 <= i and i <= #nums, -1000000 <= nums[i] and nums[i] <= 1000000) end)
---@post #result == #nums
---@post forall(function(i) return implies(1 <= i and i <= #nums, result[i] == prefix(nums, i)) end)
---@return integer[]
local function running_sum(nums)
    ---@type integer[]
    local out = {}
    local s = 0
    ---@invariant #out == i - 1 and s == prefix(nums, i - 1)
    ---@invariant -1000000 * (i - 1) <= s and s <= 1000000 * (i - 1)
    ---@invariant forall(function(k) return implies(1 <= k and k < i, out[k] == prefix(nums, k)) end)
    for i = 1, #nums do
        s = s + nums[i]
        out[#out + 1] = s
    end
    return out
end

---@clavius end

local r = running_sum { 1, 2, 3, 4 }
assert(#r == 4 and r[1] == 1 and r[2] == 3 and r[3] == 6 and r[4] == 10)
r = running_sum { 3, 1, 2, 10, 1 }
assert(r[5] == 17)
