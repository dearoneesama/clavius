-- How Structs lower. Each class that marked code uses is a RecordDecl, nested classes first. One whose
-- fields promise something has a predicate, defined by an axiom: Flag promises nothing, Box only what
-- P does. Unused is in no signature, so it isn't declared. A field read is a Field, a constructor
-- applies the class's constructor to the fields in the class's order, and a field write updates the
-- local at the path's root.

---@class elaborate.structs.Flag
---@field on boolean

---@class elaborate.structs.P
---@field x integer
---@field flag elaborate.structs.Flag

---@class elaborate.structs.Box
---@field p elaborate.structs.P

---@class elaborate.structs.Unused
---@field n integer

---@clavius begin
-- a table parameter takes its class's fact on entry as a boundary assumption, even when the class
-- promises nothing. `old(p)` is a snapshot taken on entry
---@param p elaborate.structs.P
---@param f elaborate.structs.Flag
---@mut p
---@pre p.x < 10
---@post p.x == old(p).x + 1 and p.flag.on == f.on
local function step(p, f)
    p.x = p.x + 1
    p.flag.on = f.on
end

-- a call snapshots its arguments, havocs the `---@mut` one, writes it back to its path, and assumes the
-- callee's `---@post` over the new value and the one before
---@return integer
local function use()
    ---@type elaborate.structs.P
    local q = { flag = { on = true }, x = 1 }
    ---@type elaborate.structs.Flag
    local f = { on = false }
    step(q, f)
    return q.x
end

-- a trusted callee promises the shape of the table it returns
---@unsafe
---@return elaborate.structs.P
local function load() end

-- a loop havocs the fields it writes, and keeps the rest
---@param p elaborate.structs.P
---@mut p
local function drain(p)
    local copy = load()
    ---@decrease p.x
    while p.x > 0 do
        p.x = p.x - 1
    end
    p.flag = { on = copy.flag.on }
end

-- a constructor in ghost code checks that each value fits its field, as ghost arithmetic is exact: in
-- a spec function's unit, which so justifies its axioms, and in proof code. The axioms take the value
-- as it is
--[[@spec
---@param n int53
---@return elaborate.structs.P
local function shifted(n)
    return { x = n + 1, flag = { on = true } }
end
]]

--[[@lemma
---@param p elaborate.structs.P
---@post p.x == p.x
local function same(p) end
]]

---@param n integer
local function prove(n)
    ---@proof same({ x = n - 1, flag = { on = false } })
end

---@param b elaborate.structs.Box
---@return integer
local function x_of(b)
    return b.p.x
end
---@clavius end
