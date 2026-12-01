-- The index checks of `s:byte(i)` and `s:sub(i, j)`, which Lua would otherwise answer with no value or
-- a silently clamped range.
---@clavius
---@param s string
---@return integer
local function first(s)
    return s:byte(1) --! index
end

---@clavius
---@param s string
---@return integer
local function at_zero(s)
    return string.byte(s, 0) --! index
end

---@clavius
---@param s string
---@param i integer
---@pre 1 <= i
---@return string
local function from(s, i)
    return s:sub(i) --! index
end

---@clavius
---@param s string
---@pre #s >= 2
---@return string
local function backwards(s)
    return s:sub(2, 0) --! index
end

-- a literal's bytes are known, so a wrong claim about them fails
---@clavius begin
local word = 'abc'
assert(word:sub(1, 2) == 'ab')
assert(word:byte(3) == 98) --! assert
---@clavius end
---@clavius begin
assert(#('abc' .. 'abc') == 7) --! assert
---@clavius end
---@clavius begin
assert('abc' == 'abd') --! assert
---@clavius end

---@clavius
---@param n integer
---@return string
local function code(n)
    return string.char(65, n) --! char
end

-- `..` with a number, and the other functions with no content spec, say nothing of the bytes
---@clavius begin
assert(('x' .. 1) == 'x1') --! assert
---@clavius end
---@clavius begin
assert(('ab'):upper() == 'AB') --! assert
---@clavius end

-- `-0` is the index 0, not a count from the end, so it is out of range as in Lua
---@clavius begin
local sub = ('abc'):sub(-0) --! index
---@clavius end
