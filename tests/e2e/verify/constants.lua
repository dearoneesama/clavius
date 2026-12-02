-- Top-level locals that are never assigned and whose initializers fold to a value are constants. Marked
-- code and contracts may read them, and a condition that is a constant tells which way it goes.
local LIMIT = 100
local FLOOR = -1
local ON = true
local DOUBLE = LIMIT * 2
local ENABLED = ON and DOUBLE > LIMIT

---@clavius begin
---@param n integer
---@pre n < LIMIT and n > FLOOR
---@post result <= LIMIT
---@return integer
local function bump(n)
    if ON then
        return n + 1
    end
    return n
end

---@param n integer
---@pre n >= 0 and n < DOUBLE
---@post result == n + 1
---@return integer
local function next_up(n)
    ---@type integer
    local r
    -- ENABLED is true, so this arm always runs and `r` is assigned after it
    if ENABLED then
        r = n + 1
    end
    return r
end

local x = bump(LIMIT - 1)
assert(x <= LIMIT)
assert(x > LIMIT) --! assert
local z = next_up(DOUBLE - 1)
assert(z == DOUBLE)
---@clavius end
