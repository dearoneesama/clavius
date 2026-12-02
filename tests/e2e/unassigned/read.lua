---@clavius begin
---@param c boolean
---@return integer
local function f(c)
    ---@type integer
    local x
    if c then
        x = 1
    end
    return x --! E-unassigned
end
---@clavius end
