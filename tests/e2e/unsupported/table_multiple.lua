---@class unsupported.table_multiple.P
---@field x integer
---@field q unsupported.table_multiple.Q

---@class unsupported.table_multiple.Q
---@field on boolean

---@clavius begin
---@return unsupported.table_multiple.Q
local function g()
    return { on = true }
end

local function f()
    local a, b = g(), g() --! E-unsupported-feature
end
---@clavius end
