---@class unsupported.class_parent.Base
---@field x integer

---@class unsupported.class_parent.Kid: unsupported.class_parent.Base
--! E-unsupported-feature
---@field y integer

---@clavius begin
---@param k unsupported.class_parent.Kid
local function f(k) end
---@clavius end
