---@class ownership.frozen_store.Defs
---@field bonus integer

---@class ownership.frozen_store.Game
---@field defs ownership.frozen_store.Defs

---@clavius begin
---@param defs ownership.frozen_store.Defs
---@param g ownership.frozen_store.Game
---@frozen defs
---@mut g
local function f(defs, g)
    g.defs = defs --! E-ownership
end
---@clavius end
