-- LeetCode 121. Best Time to Buy and Sell Stock (Easy)
---@clavius begin

---@param prices integer[]
---@pre 1 <= #prices and #prices <= 100000
---@pre forall(function(i) return implies(1 <= i and i <= #prices, 0 <= prices[i] and prices[i] <= 10000) end)
---@post 0 <= result and result <= 10000
---@post forall(function(i, j) return implies(1 <= i and i < j and j <= #prices, prices[j] - prices[i] <= result) end)
---@return integer
local function max_profit(prices)
    local low = prices[1]
    local best = 0
    ---@invariant 0 <= low and low <= 10000 and 0 <= best and best <= 10000
    ---@invariant forall(function(k) return implies(1 <= k and k < i, low <= prices[k]) end)
    ---@invariant forall(function(a, b) return implies(1 <= a and a < b and b < i, prices[b] - prices[a] <= best) end)
    for i = 2, #prices do
        local p = prices[i]
        if p - low > best then
            best = p - low
        end
        if p < low then
            low = p
        end
    end
    return best
end

---@clavius end

assert(max_profit({ 7, 1, 5, 3, 6, 4 }) == 5)
assert(max_profit({ 7, 6, 4, 3, 1 }) == 0)
assert(max_profit({ 2 }) == 0)
