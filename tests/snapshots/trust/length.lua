-- Exec code that holds an array relies on the length bound, even with nothing else to trust.
---@clavius begin
---@type integer[]
local t = {}
t[#t + 1] = 1
---@clavius end
