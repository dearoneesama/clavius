---@clavius begin
local fmt = '%d'
local a = fmt:format(1) --! E-unsupported-feature
local b = string.format('%d %d', 1) --! E-unsupported-feature
local c = string.format('%b', 1) --! E-unsupported-feature
local d = string.format('%5.1f', 1) --! E-unsupported-feature
---@clavius end
