---@class unsupported.table_eq.P
---@field x integer
---@field q unsupported.table_eq.Q

---@class unsupported.table_eq.Q
---@field on boolean

---@clavius begin
---@param a unsupported.table_eq.Q
---@param b unsupported.table_eq.Q
---@return boolean
local function same(a, b)
    return a == b --! E-unsupported-feature
end
---@clavius end
