-- Quantified facts that may fail, or that the solver can't use.
---@clavius begin

--[[@spec
---@param n Nat
---@return Nat
---@decrease n
local function tri(n)
    if n == 0 then
        return 0
    end
    return tri(n - 1) + n
end
]]

-- a bound variable ranges over every integer, and `tri(-1)` is unspecified
local function unguarded()
    ---@assert forall(function(n) return implies(n >= 0, tri(n + 1) == tri(n) + n + 1) end)
    ---@assert forall(function(n) return tri(n + 1) == tri(n) + n + 1 end) --! assert
end

--[[@spec
---@param i Int
---@return boolean
local function h(i)
    return i > 0 and i < 10
end

---@param i Int
---@return Int
local function r(i)
    return i
end
]]

-- the trigger is `h(i)`, the first of two equal calls, and no `h` term appears; `trigger(r(i))` would
-- pick the other
---@param a integer
---@pre forall(function(i) return implies(h(i), r(i) <= a) end)
---@post r(7) <= a
local function never_fires(a) end --! post

--[[@spec
---@param i Int
---@return Int
local function f(i)
    return i + 1
end
]]

-- no term `f(t)` is around for the trigger to match, so no witness is found
---@pre forall(function(i) return implies(i > 3, f(i) > 4) end)
local function no_witness()
    ---@assert exists(function(i) return f(i) > 4 end) --! assert
end

-- no value satisfies the condition, so `choose` promises nothing about its value
local function nothing_chosen()
    --[[@proof
        local w = choose(function(i) return f(i) == f(i) + 1 end)
        assert(w == 0) --! assert
    ]]
end

-- without the lemma call, the claim isn't proved for an arbitrary `n`
--[[@lemma
---@post forall(function(n) return implies(n >= 0, tri(n) >= 2 * n - 1) end)
local function lemma_unproved()
    generalize(function(n)
        assert(implies(n >= 0, tri(n) >= 2 * n - 1)) --! assert
    end)
end
]]
---@clavius end
