-- LeetCode 622. Design Circular Queue (Medium)
---@clavius begin

-- a ring buffer: the queue holds `count` values from `items[head]` on, wrapping past the end of `items`
---@class CircularQueue
---@field items integer[]
---@field head integer
---@field count integer

--[[@spec
---@param q CircularQueue
---@return boolean
local function ok(q)
    return 1 <= #q.items and #q.items <= 1000 and 1 <= q.head and q.head <= #q.items and 0 <= q.count and q.count <= #q.items
end
]]

--[[@spec
-- the index in `items` of the queue's `k`-th value, counting from 1
---@param q CircularQueue
---@param k Int
---@return Int
local function slot(q, k)
    if q.head + k - 1 > #q.items then
        return q.head + k - 1 - #q.items
    end
    return q.head + k - 1
end
]]

---@param k integer
---@pre 1 <= k and k <= 1000
---@post ok(result) and #result.items == k and result.count == 0
---@return CircularQueue
local function new_queue(k)
    ---@type integer[]
    local items = {}
    ---@invariant #items == i - 1
    for i = 1, k do
        items[#items + 1] = 0
    end
    return { items = items, head = 1, count = 0 }
end

---@param q CircularQueue
---@param value integer
---@mut q
---@pre ok(q)
---@post ok(q) and #q.items == #old(q).items and q.head == old(q).head
---@post result == (old(q).count < #q.items)
---@post implies(not result, q.count == old(q).count)
---@post implies(result, q.count == old(q).count + 1 and q.items[slot(q, q.count)] == value)
---@post forall(function(j) return implies(1 <= j and j <= old(q).count, q.items[slot(q, j)] == old(q).items[slot(old(q), j)]) end)
---@return boolean
local function en_queue(q, value)
    if q.count == #q.items then
        return false
    end
    q.count = q.count + 1
    local i = q.head + q.count - 1
    if i > #q.items then
        i = i - #q.items
    end
    q.items[i] = value
    return true
end

---@param q CircularQueue
---@mut q
---@pre ok(q)
---@post ok(q) and #q.items == #old(q).items
---@post result == (old(q).count > 0)
---@post implies(not result, q.count == old(q).count and q.head == old(q).head)
---@post implies(result, q.count == old(q).count - 1)
---@post forall(function(j) return implies(result and 1 <= j and j <= q.count, q.items[slot(q, j)] == old(q).items[slot(old(q), j + 1)]) end)
---@return boolean
local function de_queue(q)
    if q.count == 0 then
        return false
    end
    q.count = q.count - 1
    if q.head == #q.items then
        q.head = 1
    else
        q.head = q.head + 1
    end
    return true
end

---@param q CircularQueue
---@pre ok(q)
---@post implies(q.count == 0, result == -1)
---@post implies(q.count > 0, result == q.items[q.head])
---@return integer
local function front(q)
    if q.count == 0 then
        return -1
    end
    return q.items[q.head]
end

---@param q CircularQueue
---@pre ok(q)
---@post implies(q.count == 0, result == -1)
---@post implies(q.count > 0, result == q.items[slot(q, q.count)])
---@return integer
local function rear(q)
    if q.count == 0 then
        return -1
    end
    local i = q.head + q.count - 1
    if i > #q.items then
        i = i - #q.items
    end
    return q.items[i]
end

---@param q CircularQueue
---@post result == (q.count == 0)
---@return boolean
local function is_empty(q)
    return q.count == 0
end

---@param q CircularQueue
---@post result == (q.count == #q.items)
---@return boolean
local function is_full(q)
    return q.count == #q.items
end

---@clavius end

local q = new_queue(3)
assert(en_queue(q, 1))
assert(en_queue(q, 2))
assert(en_queue(q, 3))
assert(not en_queue(q, 4))
assert(rear(q) == 3)
assert(is_full(q))
assert(de_queue(q))
assert(en_queue(q, 4))
assert(rear(q) == 4)
assert(front(q) == 2)
assert(de_queue(q) and de_queue(q) and de_queue(q))
assert(is_empty(q) and not de_queue(q))
assert(front(q) == -1 and rear(q) == -1)
