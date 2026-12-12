-- Values of types that Clavius doesn't verify, held and passed on: an inventory whose item counts
-- come from a function, and the item keys that verified code passes to the trusted function that
-- calls it.

---@class verify.opaque.Inventory
---@field gold integer
---@field count fun(key: thread): integer

---@unsafe
---@param inv verify.opaque.Inventory
---@param key thread
---@param rate float64
---@return integer
---@post 0 <= result and result <= 1000000
local function count_of(inv, key, rate)
    return math.floor(inv.count(key) * rate)
end

---@clavius begin

---@param inv verify.opaque.Inventory
---@param key thread
---@param cost integer
---@pre 0 <= cost and cost <= 100 and 0 <= inv.gold and inv.gold <= 1000000
---@return boolean
local function can_afford(inv, key, cost)
    -- a literal of such a type is a value of it
    local rate = 1.5
    return inv.gold + count_of(inv, key, rate) >= cost
end

-- an array may hold such values
---@param keys thread[]
---@param key thread
---@mut keys
---@move key
---@pre #keys < 1000
---@post #keys == #old(keys) + 1
local function remember(keys, key)
    keys[#keys + 1] = key
end

---@clavius end
