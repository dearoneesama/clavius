-- A verified function that takes a table trusts its callers outside verification to pass one of the
-- shape of its class, and verified code trusts a trusted function's tables, those it returns and those
-- it writes, to have that shape too. A trusted function that is lent a table, as `peek` and
-- `host.length` are, is trusted to write none and keep none. Each is listed with `tables`, even where
-- the class's fields promise nothing else, and the last section says what is trusted. A trusted
-- function given a table by `---@move`, as `keep` is, may do anything with it, so verified code
-- relies on nothing about that table.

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

---@unsafe
---@param f trust.tables.Flags
---@return boolean
local function peek(f)
    return f.on
end

---@unsafe
---@param f trust.tables.Flags
---@move f
local function keep(f) end

---@return integer
local function drive()
    local v = host.spawn()
    host.nudge(v)
    local n = host.length(v)
    ---@type trust.tables.Flags
    local f = { on = true }
    if peek(f) then
        n = 0
    end
    keep(f)
    return n
end
---@clavius end
