---@meta math

-- Trusted specs for the `math` functions that verified code may call.

---
---Returns the smaller of two integers.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-math.min)
---
---@param x integer
---@param y integer
---@return integer
---@nodiscard
---@post result <= x and result <= y
---@post result == x or result == y
function math.min(x, y) end

---
---Returns the larger of two integers.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-math.max)
---
---@param x integer
---@param y integer
---@return integer
---@nodiscard
---@post result >= x and result >= y
---@post result == x or result == y
function math.max(x, y) end

---
---Returns the absolute value of `x`. The `int53` range is symmetric, so this never overflows.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-math.abs)
---
---@param x integer
---@return integer
---@nodiscard
---@post result >= 0
---@post result == x or result == -x
function math.abs(x) end
