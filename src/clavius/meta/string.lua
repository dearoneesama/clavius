---@meta string

-- Trusted specs for the `string` functions that verified code may call.

---
---Returns its length.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.len)
---
---@param s string
---@return integer
---@nodiscard
---@post result == #s
function string.len(s) end

---
---Returns the internal numeric code of the character `s[1]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.byte)
---
---@param s string
---@return integer
---@nodiscard
---@pre #s >= 1
---@post result == Str.byte(s, 1)
function string.byte(s) end

---
---Returns the internal numeric code of the character `s[i]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.byte)
---
---@param s string
---@param i integer
---@return integer
---@nodiscard
---@pre (1 <= i and i <= #s) or (-#s <= i and i <= -1)
---@post implies(i >= 1, result == Str.byte(s, i))
---@post implies(i <= -1, result == Str.byte(s, #s + 1 + i))
function string.byte(s, i) end

---
---Returns the substring of the string that starts at `i` and continues until its end.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.sub)
---
---@param s string
---@param i integer
---@return string
---@nodiscard
---@pre -2147483648 <= i and i <= 2147483647
---@post implies(i >= 1, (i <= #s + 1 and result == Str.sub(s, i, #s)) or (i > #s + 1 and #result == 0))
---@post implies(-#s <= i and i <= -1, result == Str.sub(s, #s + 1 + i, #s))
---@post implies(i == 0 or i < -#s, result == s)
function string.sub(s, i) end

---
---Returns the substring of the string that starts at `i` and continues until `j`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.sub)
---
---@param s string
---@param i integer
---@param j integer
---@return string
---@nodiscard
---@pre -2147483648 <= i and i <= 2147483647
---@pre -2147483648 <= j and j <= 2147483647
---@post implies(i >= 1 and 0 <= j and j <= #s, (i <= j + 1 and result == Str.sub(s, i, j)) or (i > j + 1 and #result == 0))
---@post implies(i >= 1 and j > #s, (i <= #s + 1 and result == Str.sub(s, i, #s)) or (i > #s + 1 and #result == 0))
---@post implies(i >= 1 and j <= -1, (i <= #s + 2 + j and result == Str.sub(s, i, #s + 1 + j)) or (i > #s + 2 + j and #result == 0))
---@post implies(-#s <= i and i <= -1 and 0 <= j and j <= #s, (#s + i <= j and result == Str.sub(s, #s + 1 + i, j)) or (#s + i > j and #result == 0))
---@post implies(-#s <= i and i <= -1 and j > #s, result == Str.sub(s, #s + 1 + i, #s))
---@post implies(-#s <= i and i <= -1 and j <= -1, (i <= j + 1 and result == Str.sub(s, #s + 1 + i, #s + 1 + j)) or (i > j + 1 and #result == 0))
---@post implies((i == 0 or i < -#s) and 0 <= j and j <= #s, result == Str.sub(s, 1, j))
---@post implies((i == 0 or i < -#s) and j > #s, result == s)
---@post implies((i == 0 or i < -#s) and j <= -1, (j >= -#s - 1 and result == Str.sub(s, 1, #s + 1 + j)) or (j < -#s - 1 and #result == 0))
function string.sub(s, i, j) end

---
---Returns a string that is the concatenation of `n` copies of the string `s`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.rep)
---
---@param s string
---@param n integer
---@return string
---@nodiscard
function string.rep(s, n) end

---
---Returns a copy of this string with all lowercase letters changed to uppercase.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.upper)
---
---@param s string
---@return string
---@nodiscard
---@post #result == #s
function string.upper(s) end

---
---Returns a copy of this string with all uppercase letters changed to lowercase.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.lower)
---
---@param s string
---@return string
---@nodiscard
---@post #result == #s
function string.lower(s) end

---
---Returns a string with length equal to the number of arguments, in which each character has the
---internal numeric code equal to its corresponding argument.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.char)
---
---@param ... integer
---@return string
---@nodiscard
function string.char(...) end

---
---Returns a formatted version of its variable number of arguments following the description given
---in its first argument.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-string.format)
---
---@param formatstring string
---@param ... integer|boolean|string
---@return string
---@nodiscard
function string.format(formatstring, ...) end
