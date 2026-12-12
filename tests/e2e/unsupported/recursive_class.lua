---@class unsupported.recursive_class.Node
---@field n integer
---@field next unsupported.recursive_class.Node

---@clavius begin
---@param node unsupported.recursive_class.Node
---@return integer
local function f(node)
    return node.n --! E-unsupported-feature
end
---@clavius end
