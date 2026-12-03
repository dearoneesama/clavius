---@class ownership.borrowed_eq.P
---@field x integer
---@field q ownership.borrowed_eq.Q
---@field r ownership.borrowed_eq.Q

---@class ownership.borrowed_eq.Q
---@field on boolean

---@clavius begin
---@param a ownership.borrowed_eq.Q
---@param b ownership.borrowed_eq.Q
---@return boolean
local function same(a, b)
    return a == b --! E-ownership
end
---@clavius end
