-- with: stdlib
-- A built-in function called as a method, as `('%d'):format(n)`, goes through the string metatable
-- too.
---@clavius begin
local s = ('%d'):format(1)
---@clavius end
