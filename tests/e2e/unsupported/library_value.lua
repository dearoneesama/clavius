-- with: stdlib
-- a library or host function may only be called
---@clavius begin
local f = math.max --! E-unsupported-feature
---@clavius end
