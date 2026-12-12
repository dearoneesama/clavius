-- Each read and plain write of an element checks its index, and a pop that its Seq has an element. A
-- push changes the length, a write the elements, and Seqs of one length needn't be permutations.
---@clavius begin

---@param t integer[]
---@param i integer
---@return integer
local function at(t, i)
    return t[i] --! index
end

---@param t integer[]
---@mut t
local function write_past_end(t)
    -- `#t + 2` may also pass 2^53, since the length's bound is 2^53 - 1
    t[#t + 2] = 0 --! index range
end

---@param t integer[]
---@mut t
local function pop_empty(t)
    t[#t] = nil --! index
end

---@param t integer[]
---@mut t
---@post #t == #old(t)
local function push_changes_length(t) --! post
    t[#t + 1] = 0
end

---@param t integer[]
---@param i integer
---@mut t
---@pre 1 <= i and i <= #t
---@post t == old(t)
local function write_changes_elements(t, i) --! post
    t[i] = 0
end

---@param a integer[]
---@param b integer[]
---@pre #a == #b
---@post Seq.perm(a, b)
local function same_length_is_not_permutation(a, b) end --! post

---@clavius end
