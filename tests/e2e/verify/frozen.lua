-- Read-only data shared at many places: level data of a `---@frozen` class, and the definitions that a
-- game record keeps in a `---@frozen` field.

---@class verify.frozen.Level
---@frozen
---@field width integer
---@field tiles integer[]

---@class verify.frozen.Defs
---@field bonus integer

---@class verify.frozen.Game
---@field level verify.frozen.Level
---@field defs verify.frozen.Defs
---@field score integer
---@frozen defs

---@clavius begin

-- `level` and `defs` are shared, not moved, so the caller also keeps them
---@param defs verify.frozen.Defs
---@param level verify.frozen.Level
---@frozen defs
---@return verify.frozen.Game
---@post result.score == 0 and result.defs.bonus == defs.bonus and result.level.width == level.width
local function start(defs, level)
    return { level = level, defs = defs, score = 0 }
end

-- writing the record leaves what it shares as it was
---@param g verify.frozen.Game
---@mut g
---@pre 0 <= g.score and g.score <= 1000 and 0 <= g.defs.bonus and g.defs.bonus <= 10
---@post g.score == old(g).score + old(g).defs.bonus and g.defs.bonus == old(g).defs.bonus
local function score(g)
    g.score = g.score + g.defs.bonus
end

---@param g verify.frozen.Game
---@param defs verify.frozen.Defs
---@mut g
---@pre 0 <= defs.bonus and defs.bonus <= 10 and 0 <= g.score and g.score <= 1000
---@post g.score == old(g).score + defs.bonus
local function add_bonus(g, defs)
    g.score = g.score + defs.bonus
end

-- a frozen argument may share a table with a `---@mut` one
---@param g verify.frozen.Game
---@mut g
---@pre 0 <= g.defs.bonus and g.defs.bonus <= 10 and 0 <= g.score and g.score <= 1000
---@post g.score == old(g).score + old(g).defs.bonus
local function bonus_round(g)
    add_bonus(g, g.defs)
end

---@param g verify.frozen.Game
---@return verify.frozen.Defs
---@frozen result
---@post result.bonus == g.defs.bonus
local function defs_of(g)
    return g.defs
end

-- a frozen value goes to a frozen local, and a local that names a frozen table is an alias of it
---@param g verify.frozen.Game
---@pre #g.level.tiles >= 1 and 0 <= g.defs.bonus and g.defs.bonus <= 10
---@pre -1000 <= g.level.tiles[1] and g.level.tiles[1] <= 1000
---@return integer
---@post result == g.level.tiles[1] + g.defs.bonus
local function first_tile(g)
    ---@frozen
    local defs = defs_of(g)
    local tiles = g.level.tiles
    return tiles[1] + defs.bonus
end

---@clavius end
