-- An array that a caller outside verification passes is dense, and every array that exec code holds is
-- no longer than the platform allows.
---@clavius begin
---@param t integer[]
---@pre #t >= 1
---@return integer
local function first(t)
    return t[1]
end
---@clavius end
