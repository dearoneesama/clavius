---@class unsupported.table_store.P
---@field x integer
---@field q unsupported.table_store.Q

---@class unsupported.table_store.Q
---@field on boolean

---@clavius begin
---@param p unsupported.table_store.P
---@mut p
local function f(p)
    ---@type unsupported.table_store.Q
    local r = { on = true }
    p.q = r --! E-unsupported-feature
end
---@clavius end
