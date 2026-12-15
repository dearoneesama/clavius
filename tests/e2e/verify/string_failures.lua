-- with: stdlib
-- The checks of the string functions besides their indices: `s:byte()` on a string that may be empty,
-- the bytes of `string.char` and the range of `table.concat`. A literal's bytes are known, and a fresh
-- string's aren't.
---@clavius begin

---@param s string
---@return integer
local function first(s)
    return s:byte(1) --! pre
end

-- a literal's bytes are known, so a wrong claim about them fails
local function literal_byte()
    local word = 'abc'
    assert(word:sub(1, 2) == 'ab')
    assert(word:byte(3) == 98) --! assert
end

local function literal_length()
    assert(#('abc' .. 'abc') == 7) --! assert
end

local function literal_bytes()
    assert('abc' == 'abd') --! assert
end

---@param n integer
---@return string
local function code(n)
    return string.char(65, n) --! byte
end

-- `..` with a number, and the other functions with no content spec, say nothing of the bytes
local function fresh_concat()
    assert(('x' .. 1) == 'x1') --! assert
end

local function fresh_upper()
    assert(('ab'):upper() == 'AB') --! assert
end

---@param t string[]
---@return string
local function three(t)
    return table.concat(t, ',', 1, 3) --! index
end

-- ghost code that stores a byte checks that it is one
---@param s string
local function ghost(s)
    ---@ghost local b = Seq.push(Str.bytes(s), 300)
    --! byte
end

---@clavius end
