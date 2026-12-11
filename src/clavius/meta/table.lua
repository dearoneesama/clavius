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

--[[@builtin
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
]]
