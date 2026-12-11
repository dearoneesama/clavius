-- How `ipairs` loops lower. A loop reads its Seq's length once and runs its counter from 1 to it under
-- a guard, with the counter's range and the Seq's length as generated invariants. A number element goes
-- into its variable in each iteration, and a table element is an alias of the element at the counter.
-- The indices in the Seq's path keep the values they had when the loop started, and a temporary Seq goes
-- into a variable of its own. Ghost code has no `for_bound`.

---@class elaborate.ipairs.P
---@field x integer

---@clavius begin

---@return integer[]
local function make()
    return { 1, 2 }
end

-- x is read from t in each iteration
---@param t integer[]
---@return integer
local function count(t)
    local s = 0
    ---@invariant s == i - 1
    for i, x in ipairs(t) do
        s = s + 1
    end
    return s
end

-- p reads qs[k][i], with k as it was when the loop started; the loop writes qs, so its length is
-- restated
---@param qs elaborate.ipairs.P[][]
---@param k integer
---@mut qs
---@pre 1 <= k and k <= #qs
local function reset(qs, k)
    ---@invariant #qs == #old(qs)
    for _, p in ipairs(qs[k]) do
        p.x = 0
        k = 1
    end
end

-- the Seq that make returns goes into a variable
---@return integer
local function last()
    local s = 0
    for _, x in ipairs(make()) do
        s = x
    end
    return s
end

---@param t integer[]
local function ghost(t)
    --[[@proof
        for i in ipairs(t) do
        end
    ]]
end

---@clavius end
