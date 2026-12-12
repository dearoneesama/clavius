-- Two paths through a Seq that the ownership rules need apart must have different indices. Where only
-- the solver can tell, each is a `disjoint` check.
---@clavius begin

---@class verify.seq_table_failures.Cell
---@field v integer

---@param a verify.seq_table_failures.Cell
---@param b verify.seq_table_failures.Cell
---@mut a
local function copy(a, b)
    a.v = b.v
end

-- the alias `c` would keep the old table if `j == i`
---@param cs verify.seq_table_failures.Cell[]
---@param i integer
---@param j integer
---@mut cs
---@pre 1 <= i and i <= #cs and 1 <= j and j <= #cs
local function replace(cs, i, j)
    local c = cs[i]
    cs[j] = { v = 0 } --! disjoint
    c.v = 1
end

-- `copy` would read the table it writes if `i == j`
---@param cs verify.seq_table_failures.Cell[]
---@param i integer
---@param j integer
---@mut cs
---@pre 1 <= i and i <= #cs and 1 <= j and j <= #cs
local function copy_into(cs, i, j)
    copy(cs[i], cs[j]) --! disjoint
end

-- one place would get two values if `i == j`
---@param t integer[]
---@param i integer
---@param j integer
---@mut t
---@pre 1 <= i and i <= #t and 1 <= j and j <= #t
local function two_values(t, i, j)
    t[i], t[j] = 1, 2 --! disjoint
end

-- a pop while an alias names the last element
---@param cs verify.seq_table_failures.Cell[]
---@mut cs
---@pre #cs >= 1
local function pop_alias(cs)
    local last = cs[#cs]
    cs[#cs] = nil --! disjoint
    last.v = 1
end

-- a write to a field of an element reads the element first, so its index is checked
---@param cs verify.seq_table_failures.Cell[]
---@param i integer
---@mut cs
local function write_field(cs, i)
    cs[i].v = 0 --! index
end

---@clavius end
