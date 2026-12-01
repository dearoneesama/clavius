-- What fails to verify with Structs.

---@class verify.struct_failures.Vec
---@field x integer
---@field y integer

---@clavius begin
-- a field holds an `int53`, so arithmetic on it is range checked
---@param v verify.struct_failures.Vec
---@mut v
---@post v.x == old(v).x + 1
local function bump(v)
    v.x = v.x + 1 --! range
end

-- a `---@mut` argument is arbitrary after the call but for what the callee's `---@post` says, which
-- leaves out `y`
---@param v verify.struct_failures.Vec
---@mut v
---@pre v.x < 10
---@post v.y == old(v).y
local function bump_twice(v) --! post
    bump(v)
    bump(v)
end

-- a constructor in ghost code checks each value against its field's type, as ghost arithmetic is exact
--[[@spec
---@param v verify.struct_failures.Vec
---@return verify.struct_failures.Vec
local function shifted(v)
    return { x = v.x + 1, y = v.y } --! range
end
]]

---@param v verify.struct_failures.Vec
---@pre v.x > 0
local function need(v) end

local function too_early()
    ---@type verify.struct_failures.Vec
    local v = { x = 0, y = 0 }
    need(v) --! pre
end

-- a constructor's fields are known, and a field write changes only its field
local function use()
    ---@type verify.struct_failures.Vec
    local v = { x = 0, y = 0 }
    v.x = 1
    need(v)
    assert(v.y == 0)
    assert(v.y == 1) --! assert
end
---@clavius end
