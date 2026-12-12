---@class unsupported.generic_class.Box<T>
---@field x integer

---@clavius begin
---@param b unsupported.generic_class.Box
---@return integer
local function f(b)
    return b.x --! E-unsupported-feature
end
---@clavius end
