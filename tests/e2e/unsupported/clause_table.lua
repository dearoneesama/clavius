---@class unsupported.clause_table.P
---@field x integer
---@field q unsupported.clause_table.Q

---@class unsupported.clause_table.Q
---@field on boolean

---@clavius begin
---@param q unsupported.clause_table.Q
---@pre q == { on = true } --! E-unsupported-feature
local function f(q) end
---@clavius end
