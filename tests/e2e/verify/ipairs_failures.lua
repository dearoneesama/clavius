-- An `ipairs` loop keeps iterating the table it was given, though the body assigns a local of its
-- path's index: `x` stays an element of `bs[j0].items`.
---@clavius begin

---@class verify.ipairs_failures.Bag
---@field items integer[]

---@param bs verify.ipairs_failures.Bag[]
---@param j0 integer
---@pre 1 <= j0 and j0 + 2 <= #bs and #bs <= 10
---@pre forall(function(k) return implies(1 <= k and k <= #bs, #bs[k].items == 2) end)
---@pre bs[j0].items[2] == 0 and bs[j0 + 1].items[2] == 5
local function f(bs, j0)
    local j = j0
    ---@invariant j == j0 + i - 1
    for i, x in ipairs(bs[j].items) do
        if i == 2 then
            assert(x == 5) --! assert
        end
        j = j + 1
    end
end

---@clavius end
