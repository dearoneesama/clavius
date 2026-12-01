---@class ownership.borrowed_return.P
---@field x integer
---@field q ownership.borrowed_return.Q

---@class ownership.borrowed_return.Q
---@field on boolean

---@clavius begin
---@param p ownership.borrowed_return.P
---@return ownership.borrowed_return.Q
local function f(p)
    return p.q --! E-ownership
end
---@clavius end
