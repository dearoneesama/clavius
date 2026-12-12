-- with: stdlib
---@class ownership.alias_table_call.Item
---@field n integer

---@clavius begin
---@param items ownership.alias_table_call.Item[]
---@param i integer
---@mut items
---@pre 1 <= i and i <= #items
local function f(items, i)
    local it = items[i]
    table.insert(items, 1, { n = 0 }) --! E-ownership
    it.n = 1
end
---@clavius end
