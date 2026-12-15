---@meta table

-- Trusted specs for the `table` functions that verified code may call.

---
---Sorts the elements of an array of integers in place, from `list[1]` to `list[#list]`, in increasing
---order.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.sort)
---
---@param list integer[]
---@mut list
---@post #list == #old(list) and Seq.perm(list, old(list))
---@post forall(function(i, j) return implies(1 <= i and i < j and j <= #list, list[i] <= list[j]) end)
function table.sort(list) end

---
---Inserts `value` at the end of `list`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.insert)
---
---@generic T
---@param list T[]
---@param value T
---@mut list
---@move value
---@post list == Seq.push(old(list), value)
function table.insert(list, value) end

---
---Inserts `value` at position `pos` in `list`, shifting the elements from `pos` on up by one.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.insert)
---
---@generic T
---@param list T[]
---@param pos integer
---@param value T
---@mut list
---@move value
---@pre 1 <= pos and pos <= #list + 1
---@post list == Seq.concat(Seq.push(Seq.sub(old(list), 1, pos - 1), value), Seq.sub(old(list), pos, #old(list)))
function table.insert(list, pos, value) end

---
---Removes and returns the last element of `list`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.remove)
---
---@generic T
---@param list T[]
---@return T
---@mut list
---@pre #list >= 1
---@post result == old(list)[#old(list)] and list == Seq.sub(old(list), 1, #old(list) - 1)
function table.remove(list) end

---
---Removes and returns the element at position `pos` in `list`, shifting the elements after it down by
---one.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.remove)
---
---@generic T
---@param list T[]
---@param pos integer
---@return T
---@mut list
---@pre 1 <= pos and pos <= #list
---@post result == old(list)[pos]
---@post list == Seq.concat(Seq.sub(old(list), 1, pos - 1), Seq.sub(old(list), pos + 1, #old(list)))
function table.remove(list, pos) end

---
---Returns the largest positive index of `list`, which is `#list` for a Seq.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.maxn)
---
---@generic T
---@param list T[]
---@return integer
---@nodiscard
---@post result == #list
function table.maxn(list) end

---
---Given a list where all elements are strings or integers, returns the string
---`list[1]..list[2] ··· list[#list]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.concat)
---
---@param list string[]
---@return string
---@nodiscard
---@post result == Str.join(list, '')
function table.concat(list) end

---
---Given a list where all elements are strings or integers, returns the string
---`list[1]..sep..list[2] ··· sep..list[#list]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.concat)
---
---@param list string[]
---@param sep string
---@return string
---@nodiscard
---@post result == Str.join(list, sep)
function table.concat(list, sep) end

---
---Given a list where all elements are strings or integers, returns the string
---`list[i]..sep..list[i+1] ··· sep..list[#list]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.concat)
---
---@param list string[]
---@param sep string
---@param i integer
---@return string
---@nodiscard
---@pre -2147483648 <= i and i <= 2147483647
---@pre implies(i <= #list, 1 <= i)
---@post (i <= #list and result == Str.join(Seq.sub(list, i, #list), sep)) or (i > #list and #result == 0)
function table.concat(list, sep, i) end

---
---Given a list where all elements are strings or integers, returns the string
---`list[i]..sep..list[i+1] ··· sep..list[j]`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-table.concat)
---
---@param list string[]
---@param sep string
---@param i integer
---@param j integer
---@return string
---@nodiscard
---@pre -2147483648 <= i and i <= 2147483647
---@pre -2147483648 <= j and j <= 2147483647
---@pre implies(i <= j, 1 <= i and j <= #list)
---@post (i <= j and result == Str.join(Seq.sub(list, i, j), sep)) or (i > j and #result == 0)
function table.concat(list, sep, i, j) end
