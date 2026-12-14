-- How strings lower. A string is a Seq of its bytes, of the sort of `uint8[]`, so `#s`, `..` and `==`
-- and the `Str` functions of the prelude are that sort's functions. A string's predicate says that
-- each byte is in `0..255`, and for an exec string that its length is within the bound. Each literal is
-- a constant whose length and bytes an axiom gives. An exec `..` assumes the bound on its result.

---@class elaborate.strings.Named
---@field name string

---@clavius begin

-- a string parameter takes its type's fact on entry
---@param a string
---@param b string
---@return string
---@post #result == #a + #b and Str.sub(result, 1, #a) == a
local function join(a, b)
    return a .. b
end

-- `==` compares the bytes, and a literal is its constant, apart from the predicates even when it
-- spells one's name
---@param n elaborate.strings.Named
---@return boolean
local function is_hi(n)
    return n.name == 'hi' or n.name == 'wf'
end

-- the elements of a Seq of strings are strings
---@param t string[]
---@pre #t >= 1
---@post Str.byte(t[1], 1) == Str.bytes(t[1])[1]
local function first(t) end

--[[@lemma
-- a ghost string's predicate leaves the bound out, and a byte that ghost code stores is checked
---@param s string
---@param x uint8
local function ghost(s, x)
    local b = Seq.push(Str.bytes(s), x + 1)
end
]]

---@clavius end
