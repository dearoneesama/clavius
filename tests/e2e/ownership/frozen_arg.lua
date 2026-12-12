---@class ownership.frozen_arg.Defs
---@field bonus integer

---@clavius begin

---@param defs ownership.frozen_arg.Defs
---@frozen defs
local function keep(defs) end

---@param defs ownership.frozen_arg.Defs
local function f(defs)
    keep(defs) --! E-ownership
end

---@clavius end
