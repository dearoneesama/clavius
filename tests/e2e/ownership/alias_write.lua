---@class ownership.alias_write.P
---@field x integer
---@field q ownership.alias_write.Q
---@field r ownership.alias_write.Q

---@class ownership.alias_write.Q
---@field on boolean

---@clavius begin
---@param p ownership.alias_write.P
---@mut p
local function f(p)
    local q = p.q
    p.q = { on = true } --! E-ownership
    q.on = false
end
---@clavius end
