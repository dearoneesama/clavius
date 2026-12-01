---@class ownership.param_assign.P
---@field x integer
---@field q ownership.param_assign.Q

---@class ownership.param_assign.Q
---@field on boolean

---@clavius begin
---@param q ownership.param_assign.Q
---@mut q
local function f(q)
    q = { on = true } --! E-ownership
end
---@clavius end
