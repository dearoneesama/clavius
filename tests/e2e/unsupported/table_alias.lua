---@class unsupported.table_alias.P
---@field x integer
---@field q unsupported.table_alias.Q

---@class unsupported.table_alias.Q
---@field on boolean

---@clavius begin
---@param p unsupported.table_alias.P
local function f(p)
    ---@type unsupported.table_alias.Q
    local q = { on = true }
    q = p.q --! E-unsupported-feature
end
---@clavius end
