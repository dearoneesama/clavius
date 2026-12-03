-- What fails to verify with aliases and moves.

---@class verify.table_alias_failures.Item
---@field id integer
---@field count integer

---@class verify.table_alias_failures.Slot
---@field item verify.table_alias_failures.Item
---@field spare verify.table_alias_failures.Item

---@clavius begin

-- an alias sees a write through its path
---@param s verify.table_alias_failures.Slot
---@mut s
local function see(s)
    local item = s.item
    s.item.count = 5
    assert(item.count == 5)
    assert(item.count == 6) --! assert
end

-- a swap leaves each table at the other's place
---@param s verify.table_alias_failures.Slot
---@mut s
---@post s.item == old(s).item
local function swap(s) --! post
    s.item, s.spare = s.spare, s.item
end

-- a moved table leaves the other places as they were
---@param s verify.table_alias_failures.Slot
---@mut s
local function replace(s)
    ---@type verify.table_alias_failures.Item
    local fresh = { id = 3, count = 0 }
    s.item = fresh
    assert(s.item.id == 3)
    assert(s.spare.id == 3) --! assert
end

-- a `---@move` parameter in a `---@post` is the table that the caller passed, before the function
-- wrote it
---@param item verify.table_alias_failures.Item
---@move item
---@post item.count == 1
local function stamp(item) --! post
    item.count = 1
end

-- two places hold two tables, even when the tables are equal as values
---@param s verify.table_alias_failures.Slot
local function same(s)
    assert(s.item == s.item)
    assert(s.item == s.spare) --! assert
end

-- a contract compares tables by value, so it can't restate an exec `==`, which compares places
---@param s verify.table_alias_failures.Slot
---@return boolean
---@post result == (s.item ~= s.spare)
local function apart(s)
    return s.item ~= s.spare --! post
end

---@clavius end
