---@class ownership.frozen_write.Defs
---@field bonus integer

---@clavius begin
---@param defs ownership.frozen_write.Defs
---@frozen defs
local function f(defs)
    defs.bonus = 0 --! E-ownership
end
---@clavius end
