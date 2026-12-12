-- What fails to verify with frozen tables.

---@class verify.frozen_failures.Defs
---@field bonus integer

---@class verify.frozen_failures.Game
---@field defs verify.frozen_failures.Defs
---@field score integer
---@frozen defs

---@unsafe
---@param g verify.frozen_failures.Game
---@mut g
local function reload(g) end

---@clavius begin

-- nothing writes a frozen table, but a `---@mut` callee may put another one in the frozen field, so
-- its value is arbitrary after the call as the rest of the record is
---@param g verify.frozen_failures.Game
---@mut g
---@post g.defs.bonus == old(g).defs.bonus
local function restart(g) --! post
    reload(g)
end

---@clavius end
