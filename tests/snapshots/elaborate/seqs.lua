-- How Seqs lower. A Seq of elements of sort E is a sort `Seq$E` with functions and their axioms, one
-- set per sort: Seqs of `int53`, `Int` and `Nat` share one. Each type's predicate holds the facts of
-- its elements, and for an exec value the platform's bound on its length too; a ghost value's
-- predicate, `$gwf`, leaves the bound out. A class with a Seq field has both. A read or plain write of
-- an element checks its index in exec code. A push appends and assumes the bound on the new length, and
-- a pop checks that the Seq has an element and drops the last one. The `Seq` functions of the prelude
-- are the sort's functions.

---@class elaborate.seqs.Bag
---@field items integer[]

---@clavius begin

-- a Seq parameter takes its type's fact on entry as a boundary assumption: its length is within the
-- bound, and each element an `int53`
---@param t integer[]
---@param i integer
---@mut t
---@pre 1 <= i and i <= #t
local function step(t, i)
    t[i] = t[i] + 1
    t[#t + 1] = t[1]
    t[#t] = nil
end

-- a constructor pushes its items onto the empty Seq in order
---@param b elaborate.seqs.Bag
---@return integer
local function count(b)
    ---@type boolean[]
    local flags = { true, false }
    return #b.items + #flags
end

-- how `Seq` functions are lowered to the sort's functions.
---@param a integer[]
---@param b integer[]
---@param i integer
---@post (a == Seq.concat(b, {})) == Seq.perm(a, b)
---@post Seq.count(Seq.push(a, 1), 1) >= 1
---@post Seq.update(a, i, 2) ~= Seq.sub(b, 1, i)
---@post Seq.last(a) == Seq.last(Seq.drop_last(b))
local function specs(a, b, i) end

-- a lemma's Seq parameter has its elements' facts but no length bound
--[[@lemma
---@param t Nat[]
---@param b elaborate.seqs.Bag
---@post #t >= 0
local function sized(t, b) end
]]

---@clavius end
