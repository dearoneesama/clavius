---@meta

-- Declares the prelude's functions on strings.

--[[@spec
--- Holds the prelude's functions on strings. A string's elements are its bytes.
Str = {}

--- Returns the number of bytes of `s`.
---@param s string
---@return Int
function Str.len(s) end

--- Returns the byte of `s` at index `i`, which should be in `s`.
---@param s string
---@param i integer
---@return uint8
function Str.byte(s, i) end

--- Returns the bytes of `s` from index `i` to index `j`, both included.
---@param s string
---@param i integer
---@param j integer
---@return string
function Str.sub(s, i, j) end

--- Returns the bytes of `s`.
---@param s string
---@return uint8[]
function Str.bytes(s) end

--- Returns the strings of `t` with `sep` between each two.
---@param t string[]
---@param sep string
---@return string
function Str.join(t, sep) end
]]
