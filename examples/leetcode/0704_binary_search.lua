-- LeetCode 704. Binary Search (Easy)
---@clavius begin

---@param nums integer[]
---@param target integer
---@pre 1 <= #nums and #nums <= 10000
---@pre forall(function(i, j) return implies(1 <= i and i < j and j <= #nums, nums[i] < nums[j]) end)
---@post result == -1 or (1 <= result and result <= #nums and nums[result] == target)
---@post result ~= -1 or forall(function(i) return implies(1 <= i and i <= #nums, nums[i] ~= target) end)
---@return integer
local function search(nums, target)
    local lo = 1
    local hi = #nums
    ---@invariant 1 <= lo and lo <= hi + 1 and hi <= #nums
    ---@invariant forall(function(i) return implies(1 <= i and i < lo, nums[i] < target) end)
    ---@invariant forall(function(i) return implies(hi < i and i <= #nums, nums[i] > target) end)
    ---@decrease hi - lo + 1
    while lo <= hi do
        local mid = lo + math.floor((hi - lo) / 2)
        if nums[mid] == target then
            return mid
        elseif nums[mid] < target then
            lo = mid + 1
        else
            hi = mid - 1
        end
    end
    return -1
end

---@clavius end

assert(search({ -1, 0, 3, 5, 9, 12 }, 9) == 5)
assert(search({ -1, 0, 3, 5, 9, 12 }, 2) == -1)
assert(search({ 5 }, 5) == 1)
assert(search({ 5 }, -5) == -1)
