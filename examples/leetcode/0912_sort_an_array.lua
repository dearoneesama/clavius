-- LeetCode 912. Sort an Array (Medium)
---@clavius begin

-- insertion sort by adjacent swaps, so each step keeps nums a permutation of what it was
---@param nums integer[]
---@mut nums
---@pre 1 <= #nums and #nums <= 1000
---@post #nums == #old(nums) and Seq.perm(nums, old(nums))
---@post forall(function(i, j) return implies(1 <= i and i <= j and j <= #nums, nums[i] <= nums[j]) end)
local function sort_array(nums)
    ---@invariant #nums == #old(nums) and Seq.perm(nums, old(nums))
    ---@invariant forall(function(a, b) return implies(1 <= a and a <= b and b < i, nums[a] <= nums[b]) end)
    for i = 2, #nums do
        local j = i
        -- nums[1..i] is sorted but for nums[j], which moves down past every larger element
        ---@invariant 1 <= j and j <= i and #nums == #old(nums) and Seq.perm(nums, old(nums))
        ---@invariant forall(function(a, b) return implies(1 <= a and a <= b and b <= i and a ~= j and b ~= j, nums[a] <= nums[b]) end)
        ---@invariant forall(function(b) return implies(j < b and b <= i, nums[j] <= nums[b]) end)
        ---@invariant forall(function(a, b) return implies(1 <= a and a < j and j < b and b <= i, nums[a] <= nums[b]) end)
        ---@decrease j
        while j > 1 and nums[j - 1] > nums[j] do
            nums[j - 1], nums[j] = nums[j], nums[j - 1]
            j = j - 1
        end
    end
end

---@clavius end

local t = { 5, 2, 3, 1 }
sort_array(t)
assert(t[1] == 1 and t[2] == 2 and t[3] == 3 and t[4] == 5)
t = { 5, 1, 1, 2, 0, 0 }
sort_array(t)
assert(table.concat(t, ',') == '0,0,1,1,2,5')
t = { 7 }
sort_array(t)
assert(t[1] == 7)
