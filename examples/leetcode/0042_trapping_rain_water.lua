-- LeetCode 42. Trapping Rain Water (Hard)
---@clavius begin

--[[@spec
-- the highest of height[1..k], or 0 when k == 0
---@param h integer[]
---@param k Nat
---@return Int
---@decrease k
local function max_left(h, k)
    if k == 0 then
        return 0
    end
    local m = max_left(h, k - 1)
    if h[k] > m then
        return h[k]
    end
    return m
end

-- the highest of height[k..#h], or 0 when k > #h
---@param h integer[]
---@param k Int
---@return Int
---@decrease #h + 1 - k
local function max_right(h, k)
    if k > #h then
        return 0
    end
    local m = max_right(h, k + 1)
    if h[k] > m then
        return h[k]
    end
    return m
end

-- the water above bar k
---@param h integer[]
---@param k Int
---@return Int
local function water_at(h, k)
    local l, r = max_left(h, k), max_right(h, k)
    if l < r then
        return l - h[k]
    end
    return r - h[k]
end

-- the water above bars i..j
---@param h integer[]
---@param i Int
---@param j Int
---@return Int
---@decrease j - i + 1
local function water(h, i, j)
    if j < i then
        return 0
    end
    return water(h, i, j - 1) + water_at(h, j)
end
]]

---@param height integer[]
---@pre #height <= 20000
---@pre forall(function(k) return implies(1 <= k and k <= #height, 0 <= height[k] and height[k] <= 100000) end)
---@post result == water(height, 1, #height)
---@return integer
local function trap(height)
    local lo, hi = 1, #height
    local left_max, right_max = 0, 0
    local total = 0
    ---@invariant 1 <= lo and hi <= #height and lo <= hi + 1
    ---@invariant left_max == max_left(height, lo - 1) and right_max == max_right(height, hi + 1)
    ---@invariant total == water(height, 1, lo - 1) + water(height, hi + 1, #height)
    ---@invariant 0 <= total and total <= 100000 * (lo - 1 + #height - hi)
    ---@invariant lo > hi or left_max <= max_right(height, hi) and right_max <= max_left(height, lo)
    ---@decrease hi - lo + 1
    while lo < hi do
        if height[lo] < height[hi] then
            left_max = math.max(left_max, height[lo])
            total = total + left_max - height[lo]
            lo = lo + 1
        else
            right_max = math.max(right_max, height[hi])
            total = total + right_max - height[hi]
            hi = hi - 1
        end
    end
    return total
end

---@clavius end

assert(trap { 0, 1, 0, 2, 1, 0, 1, 3, 2, 1, 2, 1 } == 6)
assert(trap { 4, 2, 0, 3, 2, 5 } == 9)
assert(trap {} == 0)
