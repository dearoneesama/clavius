-- A quantifier whose bound variable no spec function call mentions without arithmetic over it
---@clavius begin
--[[@spec
---@param i Int
---@return Int
local function f(i)
    return i
end
]]
---@assert forall(function(i) return implies(i > 0, f(i - 1) < f(i + 1)) end) --! E-trigger
---@clavius end
