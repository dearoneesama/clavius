-- with: stdlib
-- A position of `table.insert` or `table.remove` is checked, and so is that `table.remove(t)` has an
-- element to remove.
---@clavius begin

---@param t integer[]
---@param i integer
---@mut t
local function insert_at(t, i)
    table.insert(t, i, 0) --! index
end

---@param t integer[]
---@param i integer
---@mut t
local function remove_at(t, i)
    local x = table.remove(t, i) --! index
end

---@param t integer[]
---@mut t
local function empty(t)
    local x = table.remove(t) --! index
end

---@clavius end
