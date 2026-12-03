---@class unsupported.repeated_field.P
---@field x integer
---@field q unsupported.repeated_field.Q
---@field r unsupported.repeated_field.Q

---@class unsupported.repeated_field.Q
---@field on boolean

---@clavius begin
---@param p unsupported.repeated_field.P
---@mut p
local function f(p)
    p.x, p.x = 1, 2 --! E-unsupported-feature
end
---@clavius end
