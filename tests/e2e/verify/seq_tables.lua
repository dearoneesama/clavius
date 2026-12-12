-- Seqs of tables: aliases of elements, writes through them, swaps, calls that write an element, and
-- `==` on elements, which compares their indices. An alias keeps the index it was made with when the
-- local it was read from changes.
---@clavius begin

---@class verify.seq_tables.Unit
---@field hp integer
---@field alive boolean

--- Takes `dmg` from a unit, never below 0.
---@param u verify.seq_tables.Unit
---@param dmg integer
---@mut u
---@pre 0 <= dmg and dmg <= 1000 and 0 <= u.hp and u.hp <= 1000
---@post 0 <= u.hp and u.hp <= 1000 and u.alive == (u.hp > 0)
local function hit(u, dmg)
    u.hp = u.hp - dmg
    if u.hp < 0 then
        u.hp = 0
    end
    u.alive = u.hp > 0
end

--- Swaps two units, which keeps the multiset of units.
---@param us verify.seq_tables.Unit[]
---@param i integer
---@param j integer
---@mut us
---@pre 1 <= i and i <= #us and 1 <= j and j <= #us
---@post Seq.perm(us, old(us)) and #us == #old(us) and us[i] == old(us)[j]
local function swap(us, i, j)
    us[i], us[j] = us[j], us[i]
end

--- Hits the unit at `i` and heals the one at `j`, which is another one.
---@param us verify.seq_tables.Unit[]
---@param i integer
---@param j integer
---@mut us
---@pre 1 <= i and i <= #us and 1 <= j and j <= #us and i ~= j
---@pre forall(function(k) return implies(1 <= k and k <= #us, 0 <= us[k].hp and us[k].hp <= 1000) end)
---@post #us == #old(us) and us[j].hp == 100 and us[i].hp <= 1000
local function trade(us, i, j)
    local healed = us[j]
    hit(us[i], 10)
    healed.hp = 100
    healed.alive = true
end

--- Returns whether two indices name one unit.
---@param us verify.seq_tables.Unit[]
---@param i integer
---@param j integer
---@pre 1 <= i and i <= #us and 1 <= j and j <= #us
---@post result == (i == j)
---@return boolean
local function same(us, i, j)
    return us[i] == us[j]
end

--- Heals the unit at `i`, after an assignment to `i` and a write of the unit at the new `i`.
---@param us verify.seq_tables.Unit[]
---@param i integer
---@mut us
---@pre 2 <= i and i <= #us
---@post #us == #old(us) and us[1].hp == 0 and us[i].hp == 100
local function heal_then_reset(us, i)
    local u = us[i]
    i = 1
    us[i] = { hp = 0, alive = false }
    u.hp = 100
end

---@type verify.seq_tables.Unit[]
local us = { { hp = 5, alive = true }, { hp = 50, alive = true } }
trade(us, 1, 2)
assert(us[2].hp == 100)
swap(us, 1, 2)
assert(us[1].hp == 100 and same(us, 2, 2))
us[#us + 1] = { hp = 1, alive = true }
assert(#us == 3)
heal_then_reset(us, 2)
assert(us[1].hp == 0 and us[2].hp == 100)

---@clavius end
