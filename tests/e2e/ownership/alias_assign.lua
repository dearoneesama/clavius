---@class ownership.alias_assign.P
---@field x integer
---@field q ownership.alias_assign.Q
---@field r ownership.alias_assign.Q

---@class ownership.alias_assign.Q
---@field on boolean

---@clavius begin
---@param p ownership.alias_assign.P
---@mut p
local function f(p)
    local q = p.q
    q = p.r --! E-ownership
end
---@clavius end
