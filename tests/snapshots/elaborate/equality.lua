-- How exec code compares tables. Each table is at one place, so `==` is true exactly when both sides
-- are at the same path, and the comparison lowers to that constant. The operands are still evaluated,
-- for what their calls do. Ghost code and contracts compare tables by value instead, so `alike`
-- stays a comparison of the two fields' values.

---@class elaborate.equality.Q
---@field on boolean

---@class elaborate.equality.P
---@field q elaborate.equality.Q
---@field r elaborate.equality.Q

---@clavius begin
---@param q elaborate.equality.Q
---@return elaborate.equality.Q
---@mut q
local function bump(q)
    q.on = not q.on
    return { on = q.on }
end

---@param a elaborate.equality.P
---@param m elaborate.equality.P
---@return boolean
---@post result == (a == a)
---@mut m
local function f(a, m)
    local p = a.q
    local same = p == a.q
    local differ = a.q ~= a.r
    ---@ghost local alike = a.q == a.r
    local other = m.q == a.q
    local fresh = bump(m.q) == m.q
    return same and differ and not other and not fresh
end
---@clavius end
