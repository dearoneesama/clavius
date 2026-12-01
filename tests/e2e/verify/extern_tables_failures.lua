-- Host functions on a class that their `---@meta` file declares: a table one returns has its class's
-- shape, one written through `---@mut` is arbitrary but for the posts, and one lent stays as it was.

---@clavius begin
---@return integer
local function drive()
    local v = host.spawn()
    host.nudge(v)
    assert(v.x == 1)
    local n = host.read(v)
    assert(n == 1 and v.x == 1)
    -- a loop that passes `v` as `---@mut` havocs it at its head
    ---@invariant 1 <= v.x and v.x <= 5
    ---@decrease 5 - v.x
    while v.x < 5 do
        host.nudge(v)
    end
    assert(v.x == 5)
    assert(v.x == 6) --! assert
    return n
end
---@clavius end
