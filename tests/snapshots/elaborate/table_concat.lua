-- with: stdlib
-- How `table.concat` lowers. On strings, the whole Seq is `join` of its sort, and a range `i..j` is
-- `join` of that subrange when it isn't empty and `''` when it is. A given `i` and `j` are checked to be
-- within ±2^31, a range that isn't empty to be in the Seq, and a joined string assumes the length
-- bound. On integers, the result is a fresh string. `join` has axioms for the empty Seq, one element and a push.
---@clavius begin

--[[@lemma
-- a Seq of byte Seqs, declared first, shares the sort of a Seq of strings, which still has `join`
---@param a uint8[][]
---@param t string[]
---@post Str.join(t, '') == Str.join(t, '')
local function shared(a, t) end
]]

---@param t string[]
---@param u integer[]
---@param i integer
---@return string
local function join(t, u, i)
    return table.concat(t, ', ') .. table.concat(t, '', i, #t) .. table.concat(u)
end

---@clavius end
