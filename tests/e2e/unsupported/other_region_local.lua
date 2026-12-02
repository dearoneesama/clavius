---@clavius begin
local x = 1
x = 2
---@clavius end
---@clavius begin
local y = x --! E-unsupported-feature
---@clavius end
