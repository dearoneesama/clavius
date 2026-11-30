---@clavius begin
local c = 1 < 2
---@type integer
local x
if c then
    x = 1
end
local y = x --! E-unassigned
---@clavius end
