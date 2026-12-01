---@class ownership.borrowed_write.P
---@field x integer
---@field q ownership.borrowed_write.Q

---@class ownership.borrowed_write.Q
---@field on boolean

---@clavius begin
---@param p ownership.borrowed_write.P
local function f(p)
    p.x = 1 --! E-ownership
end
---@clavius end
