---@class ownership.frozen_eq.Defs
---@field bonus integer

---@clavius begin
---@param a ownership.frozen_eq.Defs
---@param b ownership.frozen_eq.Defs
---@frozen a
---@return boolean
local function same(a, b)
    return a == b --! E-ownership
end
---@clavius end
