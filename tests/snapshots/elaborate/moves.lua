-- How moves and assignments of several targets lower. A table moves as a value: its new place takes
-- the value of its old one, which the statement replaces or nothing reads again. An assignment of
-- several targets evaluates every value into a temporary, then updates each target's place. They are
-- distinct places, and none is inside another, so the updates' order doesn't matter.

---@class elaborate.moves.Q
---@field on boolean

---@class elaborate.moves.P
---@field x integer
---@field q elaborate.moves.Q
---@field r elaborate.moves.Q

---@clavius begin
---@param a elaborate.moves.P
---@mut a
local function swap(a)
    a.q, a.r = a.r, a.q
end

---@param a elaborate.moves.P
---@return boolean
---@mut a
local function take(a)
    ---@type elaborate.moves.Q
    local t = { on = true }
    ---@type elaborate.moves.Q
    local x = { on = false }
    x, a.q = a.q, t
    x.on = not x.on
    a.x, a.r.on = 1, x.on
    return a.q.on
end
---@clavius end
