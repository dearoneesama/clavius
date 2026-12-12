-- `for i, v in ipairs(t)` loops: the length of `t` is fixed in the body, which the loop's generated
-- invariant states, and a table element is an alias of `t[i]`.
---@clavius begin

---@class verify.ipairs.Mob
---@field hp integer

--- Returns the sum of a list of small numbers.
---@param t integer[]
---@pre #t <= 1000
---@pre forall(function(k) return implies(1 <= k and k <= #t, 0 <= t[k] and t[k] <= 100) end)
---@post 0 <= result and result <= 100 * #t
---@return integer
local function sum(t)
    local s = 0
    ---@invariant 0 <= s and s <= 100 * (i - 1)
    for i, x in ipairs(t) do
        s = s + x
    end
    return s
end

--- Heals every mob but the one at `k`, which gives its hit points.
---@param ms verify.ipairs.Mob[]
---@param k integer
---@mut ms
---@pre 1 <= k and k <= #ms
---@pre forall(function(j) return implies(1 <= j and j <= #ms, 0 <= ms[j].hp and ms[j].hp <= 1000) end)
---@post #ms == #old(ms)
local function share(ms, k)
    local giver = ms[k]
    ---@invariant ms[k].hp == old(ms)[k].hp
    ---@invariant forall(function(j) return implies(i <= j and j <= #ms, ms[j].hp == old(ms)[j].hp) end)
    for i, m in ipairs(ms) do
        if i ~= k then
            m.hp = m.hp + giver.hp
        end
    end
    giver.hp = 0
end

---@return integer[]
local function three()
    return { 1, 2, 3 }
end

--- Returns a copy of what `three` gives, a temporary Seq.
---@return integer[]
local function copy()
    ---@type integer[]
    local out = {}
    for _, x in ipairs(three()) do
        out[#out + 1] = x
    end
    return out
end

---@type integer[]
local t = { 1, 2, 3 }
assert(sum(t) <= 300)
---@type verify.ipairs.Mob[]
local ms = { { hp = 7 }, { hp = 1 } }
share(ms, 1)
assert(#ms == 2)
local c = copy()

---@clavius end
