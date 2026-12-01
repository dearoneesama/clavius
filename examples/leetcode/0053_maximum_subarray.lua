-- LeetCode 53. Maximum Subarray (Medium)
---@clavius begin

--[[@spec
-- nums[i] + ... + nums[j], or 0 when j < i
---@param nums integer[]
---@param i Int
---@param j Int
---@return Int
---@decrease j - i + 1
local function sum(nums, i, j)
    if j < i then
        return 0
    end
    return sum(nums, i, j - 1) + nums[j]
end
]]

---@param nums integer[]
---@pre 1 <= #nums and #nums <= 100000
---@pre forall(function(k) return implies(1 <= k and k <= #nums, -10000 <= nums[k] and nums[k] <= 10000) end)
---@post forall(function(i, j) return implies(1 <= i and i <= j and j <= #nums, sum(nums, i, j) <= result) end)
---@post exists(function(i, j) return 1 <= i and i <= j and j <= #nums and sum(nums, i, j) == result end)
---@return integer
local function max_sub_array(nums)
    local best = nums[1]
    local current = nums[1]
    ---@invariant -10000 * (k - 1) <= current and current <= 10000 * (k - 1)
    ---@invariant -10000 <= best and best <= 10000 * (k - 1)
    ---@invariant forall(function(i) return implies(1 <= i and i < k, sum(nums, i, k - 1) <= current) end)
    ---@invariant exists(function(i) return 1 <= i and i < k and sum(nums, i, k - 1) == current end)
    ---@invariant forall(function(i, j) return implies(1 <= i and i <= j and j < k, sum(nums, i, j) <= best) end)
    ---@invariant exists(function(i, j) return 1 <= i and i <= j and j < k and sum(nums, i, j) == best end)
    for k = 2, #nums do
        current = math.max(nums[k], current + nums[k])
        best = math.max(best, current)
    end
    return best
end

---@clavius end

assert(max_sub_array { -2, 1, -3, 4, -1, 2, 1, -5, 4 } == 6)
assert(max_sub_array { 1 } == 1)
assert(max_sub_array { 5, 4, -1, 7, 8 } == 23)
assert(max_sub_array { -3, -1, -2 } == -1)
