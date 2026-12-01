-- A verified function that takes a table trusts its callers outside verification to pass one of the
-- shape of its class, and verified code trusts a trusted function's tables, those it returns and those
-- it writes, to have that shape too. Each is listed with `tables`, even where the class's fields
-- promise nothing else, and the last section says what the shape is.

---@class trust.tables.Flags
---@field on boolean

---@class trust.tables.P
---@field x integer
---@field flags trust.tables.Flags

---@clavius begin
---@unsafe
---@return trust.tables.P
local function load() end

---@unsafe
---@param f trust.tables.Flags
---@mut f
local function reset(f) end

---@param p trust.tables.P
---@mut p
local function step(p)
    local q = load()
    reset(p.flags)
    p.x = q.x
end

---@param f trust.tables.Flags
---@return boolean
local function on(f)
    return f.on
end

---@param n integer
---@return integer
local function id(n)
    return n
end
---@clavius end
