-- A `local` without a value, which code reads only once every path has assigned it. Without a
-- `---@type`, it takes the type of its first assignment.

---@clavius begin
---@param n integer
---@pre n >= -100 and n <= 100
---@post result >= 0
---@return integer
local function abs(n)
    local r
    if n < 0 then
        r = -n
    else
        r = n
    end
    return r
end

-- a path that returns needn't assign it
---@param c boolean
---@return integer
local function pick(c)
    ---@type integer
    local r
    if c then
        r = 1
    else
        return 0
    end
    ---@type integer
    local s = r + 1
    assert(s == 3) --! assert
    return s
end

-- an `error` ends its path, and a `repeat`'s body runs at least once
---@param n integer
---@pre n >= 0 and n <= 50
---@post result > 0
---@return integer
local function next_up(n)
    ---@type integer
    local r
    if n <= 50 then
        r = n
    else
        error 'too big'
    end
    ---@type integer
    local s
    ---@decrease 1
    repeat
        s = r + 1
    until s > 0
    return s
end

-- a `while true` is left only by a `break`
---@param n integer
---@pre n >= 0 and n <= 50
---@post result == n + 1
---@return integer
local function after(n)
    local r
    ---@decrease 1
    while true do
        r = n + 1
        break
    end
    return r
end

---@clavius end
