---@class ownership.path_move.P
---@field x integer
---@field q ownership.path_move.Q
---@field r ownership.path_move.Q

---@class ownership.path_move.Q
---@field on boolean

---@clavius begin

---@param p ownership.path_move.P
---@mut p
local function f(p)
    p.r = p.q --! E-ownership
end

-- `c` is still used after the first move, so its `q` would be in two places until then
---@param p ownership.path_move.P
---@mut p
local function g(p)
    ---@type ownership.path_move.P
    local c = { x = 1, q = { on = true }, r = { on = true } }
    p.q = c.q --! E-ownership
    p.r = c.r
end

---@clavius end
