-- with: stdlib
-- The checks on the indices of `s:byte(i)` and `s:sub(i, j)`: a byte index should name a byte, from
-- either end, and a `sub` index should fit LuaJIT's 32-bit integers.
---@clavius begin

---@param s string
---@pre #s >= 1
---@return integer
local function at_zero(s)
    return s:byte(0) --! pre
end

---@param s string
---@param i integer
---@pre i >= 1
---@return integer
local function past_end(s, i)
    return s:byte(i) --! pre
end

---@param s string
---@param i integer
---@pre i <= -1
---@return integer
local function before_start(s, i)
    return string.byte(s, i) --! pre
end

---@param s string
---@param i integer
---@pre i >= 1
---@return string
local function from(s, i)
    return s:sub(i) --! pre
end

---@param s string
---@param i integer
---@pre i <= -1
---@return string
local function between(s, i)
    return s:sub(i, -1) --! pre
end

---@param s string
---@param j integer
---@pre j <= -1
---@return string
local function upto(s, j)
    return s:sub(1, j) --! pre
end

-- the clamped range is empty, so a claim of a byte fails
local function empty()
    local word = 'abc'
    assert(#word:sub(3, 2) == 1) --! assert
end

---@clavius end
