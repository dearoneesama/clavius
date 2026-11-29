-- Each quantifier with its trigger: automatic, of two terms, marked, by name and nested, and those of
-- `choose` and `generalize`. `implies` and `trigger` quantify over nothing, so they get no line.
---@clavius begin
--[[@spec
---@param i Int
---@return Int
local function f(i)
    return i
end

---@param i Int
---@param j Int
---@return Int
local function g(i, j)
    return i + j
end

---@param i Int
---@return boolean
local function p(i)
    return i > 0
end
]]

--[[@lemma
---@param i Int
---@post f(i) == i
local function lemma_f(i) end
]]

---@pre forall(function(i, j) return implies(i <= j, f(i) <= f(j)) end)
---@pre forall(function(i) return implies(p(i), trigger(g(i, i)) > 0) end)
---@pre forall(p)
---@pre exists(function(i) return p(i) and forall(function(j) return g(i, j) >= f(j) end) end)
local function uses()
    --[[@proof
        local w = choose(function(i) return p(i) end)
        generalize(function(i)
            lemma_f(i)
            assert(f(i) == i)
        end)
        generalize(lemma_f)
    ]]
end
---@clavius end
