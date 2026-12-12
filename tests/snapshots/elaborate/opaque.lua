-- How opaque values lower. Each opaque type in use is a SortDecl: its name is the type as written,
-- with each character that can't be in a name spelled by its code. An opaque parameter takes no fact
-- on entry, and a Struct with an opaque field promises nothing of it. A literal of an opaque type is
-- a constant, one for each value. A class's sort is named apart from an opaque one, so a class may
-- be named `float64`. A digit that would start a sort's name is spelled too, as in the sort of `1`.

---@class elaborate.opaque.Inventory
---@field gold integer
---@field items fun(key: thread): integer

---@class elaborate.opaque.Node
---@field next elaborate.opaque.Node

---@class float64
---@field bits integer

---@unsafe
---@param inv elaborate.opaque.Inventory
---@param key thread
---@return integer
---@post 0 <= result and result <= 100
local function count_of(inv, key)
    return inv.items(key)
end

---@clavius begin
---@param inv elaborate.opaque.Inventory
---@param keys thread[]
---@param node elaborate.opaque.Node
---@param f float64
---@param one 1
---@pre 0 <= inv.gold and inv.gold <= 1000
---@return integer
local function total(inv, keys, node, f, one)
    local half = 1.5
    local again = 1.5
    local big = 1e3
    local n = 0
    if #keys > 0 then
        n = count_of(inv, keys[1])
    end
    return inv.gold + n
end
---@clavius end
