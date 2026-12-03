-- Aliases, moves and `---@move` parameters: names for the table at a path, and tables that change
-- places.

---@class verify.table_aliases.Item
---@field id integer
---@field count integer

---@class verify.table_aliases.Slot
---@field item verify.table_aliases.Item
---@field spare verify.table_aliases.Item

---@class verify.table_aliases.Bag
---@field left verify.table_aliases.Slot
---@field right verify.table_aliases.Slot

---@clavius begin

-- an alias names the table at its path: a write through it is a write to the path, and a read of it
-- sees the writes through the path
---@param b verify.table_aliases.Bag
---@mut b
---@pre b.left.item.count < 100
---@post b.left.item.count == old(b).left.item.count + 2
---@post b.right == old(b).right and b.left.spare == old(b).left.spare
local function add_two(b)
    local slot = b.left
    local item = slot.item
    item.count = item.count + 1
    b.left.item.count = b.left.item.count + 1
    assert(item.count == slot.item.count)
end

-- an invariant can read an alias, which a loop that writes through it keeps naming the same table
---@param b verify.table_aliases.Bag
---@param n integer
---@mut b
---@pre 0 <= n and n <= 100 and b.right.item.count == 0
---@post b.right.item.count == n
local function fill(b, n)
    local item = b.right.item
    local i = 0
    ---@invariant 0 <= i and i <= n and item.count == i
    ---@decrease n - i
    while i < n do
        item.count = item.count + 1
        i = i + 1
    end
end

-- an assignment of several targets swaps two tables
---@param s verify.table_aliases.Slot
---@mut s
---@post s.item == old(s).spare and s.spare == old(s).item
local function swap(s)
    s.item, s.spare = s.spare, s.item
end

-- a `---@move` parameter's table is the function's own, so it can be stored
---@param id integer
---@param item verify.table_aliases.Item
---@return verify.table_aliases.Slot
---@move item
---@post result.item == item and result.spare.id == id and result.spare.count == 0
local function wrap(id, item)
    return { item = item, spare = { id = id, count = 0 } }
end

-- a field's table moves out when the same assignment replaces the field, and a local's when the local
-- isn't used afterwards
---@param b verify.table_aliases.Bag
---@mut b
---@post b.left.item.id == 1 and b.right.item == old(b).left.item and b.right.spare.id == 5
local function shuffle(b)
    ---@type verify.table_aliases.Item
    local fresh = { id = 1, count = 0 }
    ---@type verify.table_aliases.Item
    local taken = { id = 0, count = 0 }
    taken, b.left.item = b.left.item, fresh
    b.right = wrap(5, taken)
end

-- exec `==` on tables compares places
---@param b verify.table_aliases.Bag
---@return boolean
---@post result
local function distinct(b)
    local left = b.left
    return left == b.left and left ~= b.right and left.item ~= left.spare
end

---@clavius end

---@param id integer
---@return verify.table_aliases.Item
local function item(id)
    return { id = id, count = 0 }
end

local bag = { left = { item = item(1), spare = item(2) }, right = { item = item(3), spare = item(4) } }
add_two(bag)
fill(bag, 3)
swap(bag.left)
shuffle(bag)
assert(bag.left.item.id == 1 and bag.right.item.id == 2 and bag.right.spare.id == 5)
assert(distinct(bag))
