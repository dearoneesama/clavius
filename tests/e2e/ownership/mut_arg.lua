---@class ownership.mut_arg.P
---@field x integer
---@field q ownership.mut_arg.Q

---@class ownership.mut_arg.Q
---@field on boolean

---@clavius begin
---@param q ownership.mut_arg.Q
---@mut q
local function flip(q)
    q.on = not q.on
end

local function f()
    flip({ on = true }) --! E-ownership
end
---@clavius end
