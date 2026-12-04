---@meta host

host = {}

---@extern
---@param hp integer
---@param dmg integer
---@pre 0 <= hp and 0 <= dmg
---@post 0 <= result and result <= hp
---@return integer
function host.damage(hp, dmg) end

---@extern
---@param n integer
---@pre implies(n < 0, n > -10)
---@return integer
function host.clamp(n) end
