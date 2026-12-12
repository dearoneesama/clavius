-- with: stdlib
-- The `table` functions on Seqs: `table.insert` and `table.remove` at the end and at a position,
-- `table.maxn`, and `table.sort` on integers, whose shipped spec says the result is sorted and a
-- permutation.
---@clavius begin

---@class verify.table_functions.Job
---@field id integer

--- Sorts a list of integers in place and returns its smallest element.
---@param t integer[]
---@mut t
---@pre #t >= 1
---@post #t == #old(t) and result == t[1]
---@post forall(function(k) return implies(1 <= k and k <= #t, result <= t[k]) end)
---@return integer
local function smallest(t)
    table.sort(t)
    return t[1]
end

--- Takes the first job off a queue, and puts a new one at its end.
---@param q verify.table_functions.Job[]
---@param id integer
---@mut q
---@pre #q >= 1
---@post #q == #old(q) and q[#q].id == id and result.id == old(q)[1].id
---@return verify.table_functions.Job
local function rotate(q, id)
    local first = table.remove(q, 1)
    table.insert(q, { id = id })
    return first
end

---@type integer[]
local t = { 3, 1, 2 }
local low = smallest(t)
assert(#t == 3 and low <= t[3])
table.insert(t, 1, 0)
assert(t[1] == 0 and #t == 4 and table.maxn(t) == 4)
local last = table.remove(t)
assert(#t == 3)
---@type verify.table_functions.Job[]
local q = { { id = 1 }, { id = 2 } }
local done = rotate(q, 3)
assert(done.id == 1 and q[2].id == 3)

---@clavius end
