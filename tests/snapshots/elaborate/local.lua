-- Each local is a variable of the unit. A shadowing local is a new variable.
---@clavius begin
local x = 1
local a, b = x, true
local x = x + 1
-- a `local` without a value only declares its variable, which code reads only once it is assigned
---@type integer
local y
y = x
-- a ghost local of a declared type checks that its value fits it
---@ghost local n = y - 1
--[[@proof
    ---@type Nat
    local m = n
]]
---@clavius end
