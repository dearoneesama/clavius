-- Records with fields, built by constructors, lent to callees and written through `---@mut`.

---@class verify.structs.Vec
---@field x integer
---@field y integer

---@class verify.structs.Body
---@field pos verify.structs.Vec
---@field vel verify.structs.Vec
---@field alive boolean

--[[@spec
---@param v verify.structs.Vec
---@return boolean
local function small(v)
    return -1000 <= v.x and v.x <= 1000 and -1000 <= v.y and v.y <= 1000
end

-- ghost code builds tables too
---@param v verify.structs.Vec
---@return verify.structs.Vec
local function swapped(v)
    return { x = v.y, y = v.x }
end
]]

--[[@lemma
---@param v verify.structs.Vec
---@pre small(v)
---@post small(swapped(v))
local function swap_small(v) end
]]

---@clavius begin
-- a constructor takes its class from the return type, and each nested one from its field's
---@param x integer
---@param y integer
---@pre -1000 <= x and x <= 1000 and -1000 <= y and y <= 1000
---@return verify.structs.Body
---@post result.pos.x == x and result.pos.y == y and small(result.vel) and result.alive
local function spawn(x, y)
    return { pos = { x = x, y = y }, vel = { x = 0, y = 0 }, alive = true }
end

-- a `---@mut` parameter's `---@post` says what changed and what stayed, with `old` for its value on entry
---@param b verify.structs.Body
---@mut b
---@pre small(b.pos) and small(b.vel)
---@post b.pos.x == old(b).pos.x + old(b).vel.x and b.pos.y == old(b).pos.y + old(b).vel.y
---@post b.vel == old(b).vel and b.alive == old(b).alive
local function move(b)
    b.pos.x = b.pos.x + b.vel.x
    b.pos.y = b.pos.y + b.vel.y
end

-- a parameter without `---@mut` is read only, and a `---@mut` one is passed on to a callee that writes it
---@param b verify.structs.Body
---@param v verify.structs.Vec
---@mut b
---@pre small(b.pos) and small(v)
---@post b.pos.x == old(b).pos.x + v.x and b.pos.y == old(b).pos.y + v.y
---@post b.vel == v and b.alive == old(b).alive
local function push(b, v)
    b.vel = { x = v.x, y = v.y }
    move(b)
end

-- a loop havocs only the fields it writes, so its invariant needn't say that the others stay
---@param b verify.structs.Body
---@param n integer
---@mut b
---@pre small(b.pos) and 0 <= n and n <= 100 and b.pos.x + n <= 1000
---@post b.pos.x == old(b).pos.x + n and b.pos.y == old(b).pos.y
---@post b.vel == old(b).vel and b.alive == old(b).alive
local function walk(b, n)
    ---@invariant b.pos.x == old(b).pos.x + i - 1
    for i = 1, n do
        b.pos.x = b.pos.x + 1
    end
end

-- a loop that calls a function with `---@mut` havocs all of what it passes
---@param b verify.structs.Body
---@param n integer
---@mut b
---@pre small(b.pos) and b.vel.x == 1 and b.vel.y == 0 and 0 <= n and n <= 100 and b.pos.x + n <= 1000
---@post b.pos.x == old(b).pos.x + n and b.alive == old(b).alive
local function drift(b, n)
    ---@invariant b.pos.x == old(b).pos.x + i - 1 and b.pos.y == old(b).pos.y
    ---@invariant b.vel.x == 1 and b.vel.y == 0 and b.alive == old(b).alive
    for i = 1, n do
        move(b)
    end
end

-- a `local` of a class without a value is assigned on every path before it is read
---@param far boolean
---@return integer
local function start(far)
    ---@type verify.structs.Body
    local b
    if far then
        b = spawn(500, 0)
    else
        b = spawn(0, 0)
    end
    ---@type verify.structs.Vec
    local v = { x = 1, y = 0 }
    push(b, v)
    walk(b, 10)
    drift(b, 5)
    -- a constructor in proof code checks that each value fits its field
    ---@proof swap_small({ x = b.pos.x - 500, y = 0 })
    assert(b.alive)
    return b.pos.x
end
---@clavius end

assert(start(true) == 516)
assert(start(false) == 16)
