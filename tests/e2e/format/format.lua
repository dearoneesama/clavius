-- with: stdlib
---@clavius begin
local b = string.format('%d %d', 1) --! E-format
local c = string.format('%b', 1) --! E-format
---@clavius end
