-- Spec and lemma blocks outside a region, the forms a spec function's body takes, and a lemma with an
-- `integer` parameter.

-- an `if` with an `else` is an `Ite`, and a `do` block is what it holds
--[[@spec
---@param n Int
---@return Int
local function sign(n)
    if n > 0 then
        return 1
    else
        do
            return 0
        end
    end
end
]]

-- a `local` is a `Let` around the rest of its block, and each `elseif` is one more `Ite`
--[[@spec
---@param n Int
---@return Int
local function clamp(n)
    local lo = 0
    if n < lo then
        return lo
    elseif n > 10 then
        local hi = 10
        return hi
    else
        local m = n
        return m
    end
end
]]

-- a spec function's parameter types are what it asks of its arguments: the caller's unit checks each
-- argument, and the definition axiom holds only for well-typed ones
--[[@spec
---@param n Nat
---@return Int
local function pred(n)
    return n - 1
end

---@param n Int
---@return Int
local function pred_abs(n)
    if n < 0 then
        return pred(-n)
    end
    return pred(n)
end

---@param n Nat
---@return Int
local function pred_nat(n)
    return pred(n)
end
]]

-- with no parameters, the definition axiom is no quantifier, which would bind nothing
--[[@spec
---@return Int
local function ten()
    return 10
end
]]

-- a call with an `Int` checks that it fits the `integer`
--[[@lemma
---@param k integer
---@post sign(k) >= 0
local function nonneg(k) end
]]

---@clavius begin
---@ghost local g = 2
---@assert ten() == 10
---@proof nonneg(g)
---@clavius end
