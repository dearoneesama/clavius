---@class ownership.borrowed_store.P
---@field x integer
---@field q ownership.borrowed_store.Q

---@class ownership.borrowed_store.Q
---@field on boolean

---@clavius begin
---@param p ownership.borrowed_store.P
---@param q ownership.borrowed_store.Q
---@mut p
local function f(p, q)
    p.q = q --! E-ownership
end
---@clavius end
