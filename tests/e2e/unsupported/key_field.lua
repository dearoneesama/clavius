---@class unsupported.key_field.P
---@field n integer
---@field [integer] integer

---@clavius begin
---@param p unsupported.key_field.P
---@return integer
local function f(p)
    return p.n --! E-unsupported-feature
end
---@clavius end
