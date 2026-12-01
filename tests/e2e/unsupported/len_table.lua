---@clavius
---@param s string
---@return integer
local function f(s)
    return #s + #s:byte(1) --! E-unsupported-feature
end
