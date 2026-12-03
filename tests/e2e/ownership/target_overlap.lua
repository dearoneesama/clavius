---@class ownership.target_overlap.P
---@field x integer
---@field q ownership.target_overlap.Q
---@field r ownership.target_overlap.Q

---@class ownership.target_overlap.Q
---@field on boolean

---@clavius begin
---@param p ownership.target_overlap.P
---@mut p
local function f(p)
    p.q, p.q.on = { on = true }, false --! E-ownership
end
---@clavius end
