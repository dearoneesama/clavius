---@class ownership.use_after_move.P
---@field x integer
---@field q ownership.use_after_move.Q
---@field r ownership.use_after_move.Q

---@class ownership.use_after_move.Q
---@field on boolean

---@clavius begin
---@param p ownership.use_after_move.P
---@mut p
local function f(p)
    ---@type ownership.use_after_move.Q
    local q = { on = true }
    p.q = q --! E-ownership
    q.on = false
end
---@clavius end
