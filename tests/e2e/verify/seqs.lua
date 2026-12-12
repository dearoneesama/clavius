-- Seqs of numbers and booleans: lengths, reads, writes, the push and pop idioms, and specs written with
-- the `Seq` functions, whose `==` compares elements.
---@clavius begin

---@class verify.seqs.Bag
---@field items integer[]
---@field count integer

--- Returns the first element.
---@param t integer[]
---@pre #t >= 1
---@post result == t[1]
---@return integer
local function first(t)
    return t[1]
end

--- Adds `v` at the end. Every element stays non-negative.
---@param b verify.seqs.Bag
---@param v integer
---@mut b
---@pre v >= 0
---@pre forall(function(k) return implies(1 <= k and k <= #b.items, b.items[k] >= 0) end)
---@post #b.items == #old(b).items + 1 and b.items[#b.items] == v
---@post forall(function(k) return implies(1 <= k and k <= #b.items, b.items[k] >= 0) end)
local function add(b, v)
    b.items[#b.items + 1] = v
    b.count = #b.items
end

--- Drops the last element.
---@param t boolean[]
---@mut t
---@pre #t >= 1
---@post #t == #old(t) - 1
local function drop(t)
    t[#t] = nil
end

--- Appends `v`.
---@param t integer[]
---@param v integer
---@mut t
---@post t == Seq.push(old(t), v) and Seq.last(t) == v and Seq.drop_last(t) == old(t)
local function push(t, v)
    t[#t + 1] = v
end

--- Drops the last element.
---@param t integer[]
---@mut t
---@pre #t >= 1
---@post t == Seq.drop_last(old(t)) and t == Seq.sub(old(t), 1, #old(t) - 1)
local function pop(t)
    t[#t] = nil
end

--- Swaps two elements, which keeps the multiset of elements.
---@param t integer[]
---@param i integer
---@param j integer
---@mut t
---@pre 1 <= i and i <= #t and 1 <= j and j <= #t
---@post Seq.perm(t, old(t)) and #t == #old(t)
---@post t[i] == old(t)[j] and t[j] == old(t)[i]
local function swap(t, i, j)
    local x = t[i]
    t[i] = t[j]
    t[j] = x
end

--- A permutation of a permutation is one.
---@param a integer[]
---@param b integer[]
---@param c integer[]
---@pre Seq.perm(a, b) and Seq.perm(b, c)
---@post Seq.perm(a, c) and Seq.concat(a, {}) == a and Seq.concat(a, { 1, 2 }) == Seq.push(Seq.push(a, 1), 2)
local function transitive(a, b, c) end

--- Returns the sum of the positive elements below a cap.
---@param t integer[]
---@post 0 <= result and result <= 1000
---@return integer
local function capped_sum(t)
    local s = 0
    ---@invariant 0 <= s and s <= 1000
    for i = 1, #t do
        local x = t[i]
        if x > 0 and x <= 1000 and s <= 1000 - x then
            s = s + x
        end
    end
    return s
end

---@type integer[]
local u = { 3, 1, 4 }
assert(#u == 3 and first(u) == 3)
u[2] = 5
assert(u[2] == 5 and u[3] == 4)
---@type verify.seqs.Bag
local bag = { items = { 1 }, count = 1 }
add(bag, 2)
assert(#bag.items == 2 and bag.items[2] == 2)
---@type boolean[]
local flags = { true, false }
drop(flags)
assert(#flags == 1)
assert(capped_sum(u) <= 1000)
push(u, 7)
---@ghost local before = u
swap(u, 1, 4)
pop(u)
assert(#u == 3 and u[1] == 7)
---@assert Seq.count(before, 7) == 1 and #before == 4

---@clavius end
