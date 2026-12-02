-- A local that an assignment targets is not constant, and neither is a library alias read as a value.
local x = 1
x = 2
local abs = math.abs
---@clavius begin
local y = x --! E-unsupported-feature
local g = abs --! E-unsupported-feature
---@clavius end
