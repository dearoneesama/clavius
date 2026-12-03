---@class ownership.moved_twice.P
---@field x integer
---@field q ownership.moved_twice.Q
---@field r ownership.moved_twice.Q

---@class ownership.moved_twice.Q
---@field on boolean

---@clavius begin
---@param p ownership.moved_twice.P
---@mut p
local function f(p)
    ---@type ownership.moved_twice.Q
    local q = { on = true }
    p.q, p.r = q, q --! E-ownership
end
---@clavius end
