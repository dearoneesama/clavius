-- Marked terms that don't mention every bound variable
---@clavius begin
--[[@spec
---@param i Int
---@return Int
local function f(i)
    return i
end
]]
---@assert forall(function(i, j) return implies(i <= j, trigger(f(i)) <= f(j)) end) --! E-trigger
---@clavius end
