---@class ownership.call_overlap.P
---@field x integer
---@field q ownership.call_overlap.Q

---@class ownership.call_overlap.Q
---@field on boolean

---@clavius begin
---@param p ownership.call_overlap.P
---@param q ownership.call_overlap.Q
---@mut p
local function step(p, q) end

---@param p ownership.call_overlap.P
---@mut p
local function f(p)
    step(p, p.q) --! E-ownership
end
---@clavius end
