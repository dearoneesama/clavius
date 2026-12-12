-- The invariants that Clavius generates for each loop: a counter's range, with whole steps for a
-- literal step other than 1 and both directions for a step that isn't a literal, the length of an
-- `ipairs` loop's Seq, and the frames of the Seqs that a loop writes.

---@class invariants.loops.Q
---@field on boolean

---@class invariants.loops.P
---@field x integer
---@field q invariants.loops.Q

---@class invariants.loops.S
---@field ps invariants.loops.P[]

-- unmarked code gets none
local function u()
    for i = 1, 3 do
    end
end

---@clavius begin

---@param s invariants.loops.S
---@param t integer[]
---@param n integer
---@param m integer
---@param step integer
---@mut s
---@mut t
local function f(s, t, n, m, step)
    -- whole steps; the length, `q` and the elements from `i` on
    for i = 1, n, 3 do
        s.ps[i].x = 0
    end
    -- the bound variable isn't the counter's name; the elements up to `k`
    for k = n, 1, -1 do
        t[k] = 0
    end
    -- a limit that isn't a literal
    for i = n, m, -2 do
    end
    -- both directions
    for i = 1, n, step do
    end
    -- the counter's range and the length; `x` and the elements from `i` on
    for i, p in ipairs(s.ps) do
        p.q.on = true
    end
    -- the elements on entry
    for i = 1, 2 do
        t[#t + 1] = i
    end
    -- the length that pushes and pops give: one less, none, two more, and two more each two steps
    for i = 1, 2 do
        t[#t] = nil
    end
    for i = 1, 2 do
        t[#t + 1] = i
        t[#t] = nil
    end
    for i = 1, 2 do
        t[#t + 1] = i
        t[#t + 1] = i
    end
    for i = 1, n, 2 do
        t[#t + 1] = i
        t[#t + 1] = i
    end
    -- the elements on entry that are left
    ---@decrease #t
    while #t > 0 do
        t[#t] = nil
    end
end

-- the bound variable isn't the Seq's name
---@param k integer[]
---@mut k
local function g(k)
    for i = 1, #k do
        k[i] = 0
    end
end

---@return integer[]
local function three()
    return { 1, 2, 3 }
end

-- a temporary Seq, which a call gives
local function h()
    for i, x in ipairs(three()) do
    end
end

---@clavius end
