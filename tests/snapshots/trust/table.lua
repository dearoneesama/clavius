-- with: stdlib
-- A built-in `table` function relies on nothing replacing it, as a shipped spec does.
---@clavius begin
---@type integer[]
local t = {}
table.insert(t, 1)
---@clavius end
