---@class unsupported.optional_field.P
---@field n integer
---@field x? integer

---@clavius begin
---@param p unsupported.optional_field.P
---@return integer
local function f(p)
    return p.n --! E-unsupported-feature
end
---@clavius end
