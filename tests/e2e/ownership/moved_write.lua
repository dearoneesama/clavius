---@class ownership.moved_write.P
---@field x integer
---@field q ownership.moved_write.Q
---@field r ownership.moved_write.Q

---@class ownership.moved_write.Q
---@field on boolean

---@clavius begin
---@param p ownership.moved_write.P
---@mut p
local function f(p)
    ---@type ownership.moved_write.Q
    local q = { on = true }
    p.q, q.on = q, false --! E-ownership
end
---@clavius end
