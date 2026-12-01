---@class unsupported.field_multiple.P
---@field x integer
---@field q unsupported.field_multiple.Q

---@class unsupported.field_multiple.Q
---@field on boolean

---@clavius begin
---@param p unsupported.field_multiple.P
---@mut p
local function f(p)
    p.x, p.q.on = 1, true --! E-unsupported-feature E-unsupported-feature
end
---@clavius end
