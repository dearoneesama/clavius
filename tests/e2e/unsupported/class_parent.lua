---@class unsupported.class_parent.Base
---@field x integer

---@class unsupported.class_parent.Kid: unsupported.class_parent.Base
---@field y integer

---@clavius begin
---@param k unsupported.class_parent.Kid
---@return integer
local function f(k)
    return k.y --! E-unsupported-feature
end
---@clavius end
