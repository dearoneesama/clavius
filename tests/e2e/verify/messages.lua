-- The message of `assert` and the arguments of `error` may be any expression. Lua evaluates them
-- before the call, so their own checks must hold, and `assert`'s condition is read before them.

---@class verify.messages.Counter
---@field n integer

---@clavius begin

---@param n integer
---@pre 0 <= n and n <= 100
local function check(n)
    assert(n <= 100, 'n is ' .. n)
    if n > 100 then
        error('n is ' .. n .. ', above 100', 2)
    end
end

---@param c verify.messages.Counter
---@mut c
---@pre c.n < 100
---@post c.n == old(c).n + 1
---@return integer
local function bump(c)
    c.n = c.n + 1
    return c.n
end

-- the condition is read before the message bumps `c`
---@param c verify.messages.Counter
---@mut c
---@pre c.n == 0
---@post c.n == 1
local function check_then_bump(c)
    assert(c.n == 0, bump(c))
end

-- a message's own check fails
---@param n integer
local function unbounded(n)
    assert(n == n, n + 1) --! range
end

check(7)
---@type verify.messages.Counter
local c = { n = 0 }
check_then_bump(c)
assert(c.n == 1)

---@clavius end
