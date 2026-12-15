-- with: stdlib
---@clavius begin
local fmt = '%d'
local a = fmt:format(1) --! E-unsupported-feature
---@clavius end
