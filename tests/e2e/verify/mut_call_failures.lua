-- A call that writes a `---@mut` argument changes the caller's places, yet Lua has already read every
-- operand and argument to its left. So `q.x + g(q)` adds the `q.x` from before `g` ran. The call
-- writes its argument back after assuming the callee's posts, so its other arguments, such as the
-- `q.x` of `bump(q, q.x)`, are the values at the call too.

---@class verify.mut_call_failures.P
---@field x integer

---@class verify.mut_call_failures.R
---@field a integer
---@field b integer

---@clavius begin
---@param p verify.mut_call_failures.P
---@param n integer
---@mut p
---@pre n < 100 and n > -100
---@post p.x == n + 1
local function bump(p, n)
    p.x = n + 1
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 50 and q.x > -50
---@post q.x == old(q).x + 1
local function same_call(q)
    bump(q, q.x)
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 50 and q.x > -50
---@post q.x == old(q).x + 2
local function same_call_wrong(q) --! post
    bump(q, q.x)
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 50 and q.x >= 0
---@post q.x == old(q).x + 1
---@post result == 0
---@return integer
local function g(q)
    q.x = q.x + 1
    return 0
end

---@param a integer
---@param c integer
---@pre a < 100 and a > -100 and c < 100 and c > -100
---@post result == a - c
---@return integer
local function sub(a, c)
    return a - c
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x
---@return integer
local function operand(q)
    return q.x + g(q)
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x + 1
---@return integer
local function operand_wrong(q)
    return q.x + g(q) --! post
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x
---@return integer
local function argument(q)
    return sub(q.x, g(q))
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result * 2 <= old(q).x and old(q).x < result * 2 + 2
---@return integer
local function floordiv(q)
    return math.floor(q.x / (g(q) + 2))
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x % 2
---@return integer
local function mod(q)
    return q.x % (g(q) + 2)
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x
---@return integer
local function local_values(q)
    local a, c = q.x, g(q)
    return a + c
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x
---@return integer
local function assigned_values(q)
    local a = 0
    local c = 0
    a, c = q.x, g(q)
    return a + c
end

---@param q verify.mut_call_failures.P
---@mut q
---@pre q.x < 40 and q.x >= 0
---@post result == old(q).x
---@return integer
local function constructor(q)
    ---@type verify.mut_call_failures.R
    local r = { a = q.x, b = g(q) }
    return r.a + r.b
end
---@clavius end
