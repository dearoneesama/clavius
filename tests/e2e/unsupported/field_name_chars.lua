---@class unsupported.field_name_chars.P
---@field n integer
---@field my-x integer

---@clavius begin
---@param p unsupported.field_name_chars.P
---@return integer
local function f(p)
    return p.n --! E-unsupported-feature
end
---@clavius end
