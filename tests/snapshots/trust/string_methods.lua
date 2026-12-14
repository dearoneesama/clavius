-- with: stdlib
-- A method call on a string goes through the string metatable, which nothing outside verification
-- replaces either.
---@clavius begin
local s = 'abc'
local n = s:len() + string.len(s)
---@clavius end
