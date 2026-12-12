-- with: stdlib
-- A loop that writes a Seq keeps its length, the fields of its elements that the body never writes,
-- and, when it only pushes, the elements it started with. None of them needs a written invariant.
---@clavius begin

---@class verify.frames.Cell
---@field v integer
---@field tag integer

--- Clears every value, and keeps every tag.
---@param cs verify.frames.Cell[]
---@mut cs
---@pre forall(function(k) return implies(1 <= k and k <= #cs, cs[k].tag == 1) end)
---@post #cs == #old(cs)
---@post forall(function(k) return implies(1 <= k and k <= #cs, cs[k].tag == 1) end)
local function clear(cs)
    for i = 1, #cs do
        cs[i].v = 0
    end
end

--- Appends three zeros, and keeps the elements before them.
---@param t integer[]
---@mut t
---@pre 1 <= #t and #t <= 1000
---@post t[1] == old(t)[1] and #t == #old(t) + 3
local function pad(t)
    ---@invariant #t == #old(t) + i - 1
    for i = 1, 3 do
        t[#t + 1] = 0
    end
end

--- Removes ones from the end, at most three. The condition writes the array too, so the loop keeps
--- no length.
---@param t integer[]
---@mut t
---@pre #t == 10
local function trim(t)
    local k = 0
    ---@invariant 0 <= k and k <= 3 and #t == 10 - k
    ---@decrease 3 - k
    while k < 3 and table.remove(t) == 1 do
        k = k + 1
    end
end

---@type verify.frames.Cell[]
local cs = { { v = 3, tag = 1 }, { v = 4, tag = 1 } }
clear(cs)
assert(cs[2].tag == 1 and #cs == 2)
---@type integer[]
local t = { 9 }
pad(t)
assert(t[1] == 9 and #t == 4)
---@type integer[]
local ones = { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }
trim(ones)

---@clavius end
