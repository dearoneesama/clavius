---@clavius begin
---@class P
---@field x integer

---@param p P
---@param k integer
local function f(p, k)
    local y = p[k] --! E-unsupported-feature
end
---@clavius end
