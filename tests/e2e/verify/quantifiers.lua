-- Quantified facts: assumed where a term matches their trigger, and proved for arbitrary values of
-- their bound variables.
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

-- two calls together mention both bound variables, so both make the trigger
---@param a integer
---@param b integer
---@pre 0 <= a and a <= b
---@pre forall(function(i, j) return implies(0 <= i and i <= j, tri(i) <= tri(j)) end)
local function ordered(a, b)
    ---@assert tri(a) <= tri(b)
end

--[[@spec
---@param i Int
---@return Int
local function f(i)
    return i + 1
end
]]

-- a callee's quantified precondition, checked at the call with its arguments
---@param n integer
---@param s integer
---@pre n >= 0 and n <= 100
---@pre forall(function(i) return implies(0 <= i and i < n, f(i) <= s) end)
local function needs(n, s) end

-- an invariant that each iteration extends by one value
---@param n integer
---@pre n >= 0 and n <= 100
---@post forall(function(i) return implies(0 <= i and i < n, f(i) <= result) end)
---@return integer
local function total(n)
    local s = 0
    local k = 0
    ---@invariant 0 <= k and k <= n and 0 <= s and s <= 101 * k
    ---@invariant forall(function(i) return implies(0 <= i and i < k, f(i) <= s) end)
    ---@decrease n - k
    while k < n do
        s = s + k + 1
        k = k + 1
    end
    needs(k, s)
    return s
end

--[[@spec
---@param i Int
---@return boolean
local function h(i)
    return i > 0 and i < 10
end
]]

-- the automatic trigger would be `h(i)`, which no term matches; `f(7)` matches the marked one, and the
-- instance's `h(7)` unfolds
---@param a integer
---@pre forall(function(i) return implies(h(i), trigger(f(i)) <= a) end)
---@post f(7) <= a
local function marked(a) end

--[[@spec
-- an upper bound that no number of unfoldings proves for every `k`
---@param n Int
---@return boolean
local function bounded_upto(n)
    return forall(function(k) return implies(0 <= k and k <= n, tri(k) <= 100 * k) end)
end
]]

-- the quantifier in `bounded_upto` triggers on `tri` at fuel 1, and the raised fuel's terms reach it
-- through `tri`'s layer axiom
---@reveal_with_fuel tri, 3
---@param n integer
---@pre n >= 0 and n <= 100
---@pre bounded_upto(n)
local function bounded(n)
    ---@assert tri(n) <= 100 * n
end

--[[@spec
-- a lower bound that no number of unfoldings proves for every `n`
---@param n Nat
---@return boolean
local function tri_big(n)
    return tri(n) >= 2 * n - 1
end
]]

-- a quantifier over a spec function by name binds its parameters with their types, so `n` here is a
-- `Nat`; the call is the trigger, which the first assert supplies
---@param k integer
---@pre k >= 0 and k <= 100
---@pre forall(tri_big)
local function big(k)
    ---@assert tri_big(k)
    ---@assert tri(k) >= 2 * k - 1
end

-- an `exists` is proved from a term that matches its trigger: the assert supplies `f(4)`
---@pre forall(function(i) return implies(i > 3, f(i) > 4) end)
local function witness()
    ---@assert f(4) > 4
    ---@assert exists(function(i) return f(i) > 4 end)
end

--[[@lemma
---@param i Int
---@pre f(i) == 4
---@post i == 3
local function lemma_four(i) end
]]

-- `choose` names a value that the `exists` promises, so a lemma can take it
---@pre exists(function(i) return f(i) == 4 end)
local function chosen()
    --[[@proof
        local w = choose(function(i) return f(i) == 4 end)
        lemma_four(w)
        assert(w == 3)
    ]]
end

--[[@lemma
-- by induction: the call is the hypothesis for n - 1
---@param n Nat
---@post tri_big(n)
---@decrease n
local function lemma_big(n)
    if n > 0 then
        lemma_big(n - 1)
    end
end

-- `generalize` runs its body for an arbitrary `n`, so the lemma's fact holds for every one
---@post forall(tri_big)
local function lemma_all_big()
    generalize(function(n)
        if n >= 0 then
            lemma_big(n)
        end
        assert(implies(n >= 0, tri_big(n)))
    end)
end
]]

-- the fact that `big` assumes, from the lemma that proves it for every value
---@param k integer
---@pre k >= 0 and k <= 100
local function big_proved(k)
    ---@proof lemma_all_big()
    ---@assert tri_big(k)
    ---@assert tri(k) >= 2 * k - 1
end

-- the same fact, from the lemma by name: its `---@post` for every `Nat`
---@param k integer
---@pre k >= 0 and k <= 100
local function big_generalized(k)
    ---@proof generalize(lemma_big)
    ---@assert tri_big(k)
    ---@assert tri(k) >= 2 * k - 1
end

---@clavius end

ordered(1, 2)
total(3)
marked(10)
bounded(5)
big(7)
witness()
chosen()
big_proved(7)
big_generalized(7)
