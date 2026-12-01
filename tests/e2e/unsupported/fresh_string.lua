---@clavius
---@param s string
---@post #result == #s + 1 or result == s .. 1 --! E-unsupported-feature
---@return string
local function f(s)
    return s .. 1
end
