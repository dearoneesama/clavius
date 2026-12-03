-- How aliases lower. An alias declares no variable: a read of it reads the place at its path, and a
-- write through it updates the local at the path's root. So it sees every write to that place, and a
-- loop that writes through it havocs the root's place.

---@class elaborate.aliases.Q
---@field on boolean

---@class elaborate.aliases.P
---@field x integer
---@field q elaborate.aliases.Q

---@clavius begin

---@param q elaborate.aliases.Q
---@mut q
local function flip(q)
    q.on = not q.on
end

---@param p elaborate.aliases.P
---@return boolean
---@mut p
local function f(p)
    -- no variable: q reads p.q
    local q = p.q
    q.on = true
    p.q.on = false
    flip(q)
    -- no variable: r reads p.q too
    local r = q
    ---@decrease p.x
    while p.x > 0 do
        r.on = not r.on
        p.x = p.x - 1
    end
    return q.on
end

---@clavius end
