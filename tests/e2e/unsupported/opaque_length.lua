---@clavius begin
---@param s thread
---@return integer
local function f(s)
    return #s --! E-unsupported-type
end
---@clavius end
