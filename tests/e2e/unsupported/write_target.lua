---@class unsupported.write_target.P
---@field x integer
---@field q unsupported.write_target.Q

---@class unsupported.write_target.Q
---@field on boolean

---@clavius begin
---@return unsupported.write_target.P
local function make()
    return { x = 1, q = { on = true } }
end

local function f()
    make().x = 2 --! E-unsupported-feature
end
---@clavius end
