-- A Seq that only spec code holds relies on no length bound.
---@clavius begin

--[[@spec
---@param s integer[]
---@return Int
local function size(s)
    return #s
end
]]

---@clavius end
