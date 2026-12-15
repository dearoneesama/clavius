-- with: stdlib
-- The indices of `s:byte(i)` and `s:sub(i, j)` follow Lua: a negative index counts from the end, and
-- `sub` clamps its range to the string, giving the empty string when nothing is left.
---@clavius begin

---@param s string
---@param k integer
---@pre 1 <= k and k <= #s
---@post result == Str.byte(s, #s + 1 - k)
---@return integer
local function kth_last(s, k)
    return s:byte(-k)
end

---@param s string
---@param k integer
---@pre 0 <= k and k <= #s
---@post result == Str.sub(s, #s + 1 - k, #s)
---@return string
local function last(s, k)
    if k == 0 then
        return ''
    end
    return s:sub(-k)
end

-- an index up to one past the end fits LuaJIT's 32-bit integers, since no string is longer
---@param s string
---@param i integer
---@pre 1 <= i and i <= #s + 1
---@post result == Str.sub(s, i, #s)
---@return string
local function from(s, i)
    return s:sub(i)
end

---@param s string
---@param n integer
---@pre 0 <= n and n <= 2147483647
---@post implies(n <= #s, result == Str.sub(s, 1, n))
---@post implies(n > #s, result == s)
---@return string
local function prefix(s, n)
    return s:sub(1, n)
end

local s = 'abcde'
assert(s:byte(2) == 98 and s:byte(-1) == 101 and string.byte(s, -5) == 97)

assert(s:sub(3) == 'cde' and s:sub(6) == '' and s:sub(8) == '')
assert(s:sub(-2) == 'de' and s:sub(0) == 'abcde' and s:sub(-8) == 'abcde')

assert(s:sub(2, 4) == 'bcd' and s:sub(4, 2) == '')
assert(s:sub(3, 9) == 'cde' and s:sub(7, 9) == '')
assert(s:sub(2, -2) == 'bcd' and s:sub(5, -3) == '')
assert(s:sub(-4, 3) == 'bc' and s:sub(-2, 1) == '')
assert(s:sub(-2, 9) == 'de')
assert(s:sub(-3, -2) == 'cd' and s:sub(-1, -3) == '')
assert(s:sub(0, 2) == 'ab' and s:sub(-9, 2) == 'ab')
assert(s:sub(0, 9) == 'abcde')
assert(s:sub(-9, -4) == 'ab' and s:sub(0, -7) == '')

assert(kth_last(s, 2) == 100 and last(s, 2) == 'de' and last(s, 0) == '')
assert(from(s, 6) == '' and prefix(s, 3) == 'abc' and prefix(s, 9) == 'abcde')

---@clavius end
