-- LeetCode 1979. Find Greatest Common Divisor of Array (Easy)
---@clavius begin

--[[@spec
-- Euclid's algorithm
---@param a Nat
---@param b Nat
---@return Nat
---@decrease b
local function gcd(a, b)
    if b == 0 then
        return a
    end
    return gcd(b, a % b)
end
]]

---@param a integer
---@param b integer
---@pre 0 <= a and a <= 1000 and 0 <= b and b <= 1000
---@post result == gcd(a, b) and 0 <= result and result <= 1000
---@decrease b
---@return integer
local function gcd_exec(a, b)
    if b == 0 then
        return a
    end
    return gcd_exec(b, a % b)
end

---@param nums integer[]
---@pre 2 <= #nums and #nums <= 1000
---@pre forall(function(k) return implies(1 <= k and k <= #nums, 1 <= nums[k] and nums[k] <= 1000) end)
-- result is the gcd of the largest and the smallest number
---@post exists(function(i, j) return 1 <= i and i <= #nums and 1 <= j and j <= #nums and result == gcd(nums[j], nums[i]) and forall(function(k) return implies(1 <= k and k <= #nums, nums[i] <= nums[k] and nums[k] <= nums[j]) end) end)
---@return integer
local function find_gcd(nums)
    local lo, hi = nums[1], nums[1]
    ---@invariant 1 <= lo and lo <= hi and hi <= 1000
    ---@invariant exists(function(i) return 1 <= i and i < k and nums[i] == lo end)
    ---@invariant exists(function(j) return 1 <= j and j < k and nums[j] == hi end)
    ---@invariant forall(function(i) return implies(1 <= i and i < k, lo <= nums[i] and nums[i] <= hi) end)
    for k = 2, #nums do
        lo = math.min(lo, nums[k])
        hi = math.max(hi, nums[k])
    end
    return gcd_exec(hi, lo)
end

---@clavius end

assert(find_gcd { 2, 5, 6, 9, 10 } == 2)
assert(find_gcd { 7, 5, 6, 8, 3 } == 1)
assert(find_gcd { 3, 3 } == 3)
