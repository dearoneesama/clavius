---@class ownership.alias_call.P
---@field x integer
---@field q ownership.alias_call.Q
---@field r ownership.alias_call.Q

---@class ownership.alias_call.Q
---@field on boolean

---@clavius begin

---@param p ownership.alias_call.P
---@mut p
local function reset(p)
    p.q = { on = false }
end

---@param p ownership.alias_call.P
---@mut p
local function f(p)
    local q = p.q
    reset(p) --! E-ownership
    q.on = true
end

---@clavius end
