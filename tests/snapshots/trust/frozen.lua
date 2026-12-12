-- A verified function that takes a frozen table may keep it, so its callers outside verification are
-- trusted never to write it, and verified code trusts that of the frozen tables that a trusted
-- function returns or writes into a `---@mut` parameter. A frozen table is one of a `---@frozen`
-- parameter, value or field, or a value of a `---@frozen` class. Each function is listed with
-- `frozen`. A verified function's frozen value, and a trusted function's frozen parameter, need no
-- such trust.

---@class trust.frozen.Defs
---@field bonus integer

---@class trust.frozen.Game
---@field defs trust.frozen.Defs
---@field score integer
---@frozen defs

---@class trust.frozen.Level
---@frozen
---@field width integer

---@class trust.frozen.Stage
---@field level trust.frozen.Level

---@clavius begin

---@unsafe
---@return trust.frozen.Defs
---@frozen result
local function load() end

---@unsafe
---@param defs trust.frozen.Defs
---@frozen defs
local function show(defs) end

---@unsafe
---@param game trust.frozen.Game
---@mut game
local function reload(game) end

---@param defs trust.frozen.Defs
---@frozen defs
---@return trust.frozen.Game
local function start(defs)
    show(defs)
    return { defs = defs, score = 0 }
end

---@param game trust.frozen.Game
---@mut game
local function restart(game)
    reload(game)
end

---@param g trust.frozen.Game
---@return trust.frozen.Defs
---@frozen result
local function defs_of(g)
    return g.defs
end

---@return trust.frozen.Game
local function restart()
    return start(load())
end

---@param g trust.frozen.Game
---@return integer
local function score(g)
    return g.score
end

---@param level trust.frozen.Level
---@return integer
local function width(level)
    return level.width
end

---@param stage trust.frozen.Stage
---@return integer
local function stage_width(stage)
    return stage.level.width
end

---@param levels trust.frozen.Level[]
---@return integer
local function count(levels)
    return #levels
end

---@unsafe
---@return trust.frozen.Level
local function next_level() end

---@return integer
local function play()
    return width(next_level())
end

---@clavius end
