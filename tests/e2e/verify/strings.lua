-- with: stdlib
-- Strings, specified through their bytes. Exec code calls the string functions in either form, with
-- negative indices counting from the end, and spec code reads strings through `#s`, `..`, `==` and the
-- `Str` functions.

---@class verify.strings.Named
---@field name string

---@clavius begin

--[[@spec
-- the bytes of s from 1 to n that equal c
---@param s string
---@param c Int
---@param n Int
---@return Int
---@decrease n
local function count(s, c, n)
    if n <= 0 then
        return 0
    elseif Str.byte(s, n) == c then
        return count(s, c, n - 1) + 1
    end
    return count(s, c, n - 1)
end
]]

---@param s string
---@pre #s >= 2
---@post result == Str.byte(s, 2) and 0 <= result and result <= 255
---@return integer
local function second(s)
    return s:byte(2)
end

---@param s string
---@pre #s >= 1
---@post result == Str.byte(s, #s)
---@return integer
local function last(s)
    return s:byte(-1)
end

---@param a string
---@param b string
---@post #result == #a + #b
---@post result == a .. b and Str.sub(result, 1, #a) == a
---@return string
local function join(a, b)
    return a .. b
end

---@param s string
---@post result == s
---@return string
local function whole(s)
    return string.sub(s, 1, -1)
end

---@param s string
---@pre #s >= 3
---@post #result == 3 and result == Str.sub(s, #s - 2, #s)
---@return string
local function tail3(s)
    return s:sub(-3)
end

---@param s string
---@param c integer
---@post result == count(s, c, #s) and 0 <= result and result <= #s
---@return integer
local function count_byte(s, c)
    local k = 0
    ---@invariant k == count(s, c, i - 1) and 0 <= k and k <= i - 1
    for i = 1, #s do
        if s:byte(i) == c then
            k = k + 1
        end
    end
    return k
end

---@param s string
---@post result == forall(function(i) return implies(1 <= i and i <= #s, Str.byte(s, i) == 97) end)
---@return boolean
local function all_a(s)
    ---@invariant forall(function(j) return implies(1 <= j and j < i, Str.byte(s, j) == 97) end)
    for i = 1, s:len() do
        if s:byte(i) ~= 97 then
            return false
        end
    end
    return true
end

-- functions with no content spec give fresh strings, whose bytes nothing says
---@param n integer
---@param s string
---@return string
local function label(n, s)
    local a = 'hp: ' .. n .. '/' .. 100
    local b = string.format('%d/%5s %-3x %q %.2f %q', n, s, n, s, n, n, 'unused')
    local c = ('%d'):format(n) .. s:rep(2) .. s:upper() .. string.lower(s)
    return a .. b .. c .. tostring(n) .. tostring(n > 0) .. tostring(s)
end

---@param a integer
---@param b integer
---@pre 0 <= a and a <= 255 and 0 <= b and b <= 255
---@post #result == 2 and Str.byte(result, 1) == a and Str.byte(result, 2) == b
---@return string
local function pair(a, b)
    return string.char(a, b)
end

-- an exec string's length is within the platform bound from entry on
---@param s string
---@post #s <= 9007199254740991
local function bounded(s) end

-- strings in fields and arrays
---@param ns verify.strings.Named[]
---@return string
---@pre #ns >= 1
---@post result == ns[1].name
local function first_name(ns)
    return ns[1].name
end

---@param words string[]
---@post result == Str.join(words, ' ')
---@return string
local function sentence(words)
    return table.concat(words, ' ')
end

---@param words string[]
---@post 0 <= result and result <= #words
---@return integer
local function nonempty(words)
    local n = 0
    ---@invariant 0 <= n and n <= i - 1
    for i, w in ipairs(words) do
        if #w > 0 then
            n = n + 1
        end
    end
    return n
end

local word = 'abc'
assert(#word == 3 and word:byte() == 97 and word:byte(2) == 98)
assert(word:sub(2) == 'bc' and word:sub(2, 1) == '')
assert(word .. 'd' == 'abcd' and word ~= 'abd')
assert(second(word) == 98 and last(word) == 99 and tail3('xyzabc') == 'abc')
assert(join(word, 'de') == 'abcde' and whole(word) == word)
assert(count_byte('banana', 97) >= 0 and all_a('aaa'))
assert(string.char(104, 105) == 'hi' and string.char() == '' and tostring(word) == word)
assert(pair(97, 98) == 'ab' and #label(1, word) >= 0)
---@type string[]
local words = { 'a', 'b' }
assert(sentence(words) == 'a b')
assert(table.concat(words) == 'ab')
assert(table.concat(words, '', 2, 1) == '')
---@type verify.strings.Named[]
local ns = { { name = 'x' } }
assert(first_name(ns) == 'x' and nonempty(words) >= 0)

---@clavius end
