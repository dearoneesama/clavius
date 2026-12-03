---@class ownership.target_call.P
---@field x integer
---@field q ownership.target_call.Q
---@field r ownership.target_call.Q

---@class ownership.target_call.Q
---@field on boolean

---@clavius begin

---@param p ownership.target_call.P
---@return boolean
---@mut p
local function reset(p)
    p.q = { on = false }
    return true
end

---@param p ownership.target_call.P
---@mut p
local function f(p)
    p.q.on = reset(p) --! E-ownership
end

---@clavius end
