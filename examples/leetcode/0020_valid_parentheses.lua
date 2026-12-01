-- LeetCode 20. Valid Parentheses (Easy)
---@clavius begin

--- The opening bracket that closes with c, or 0 when c opens one.
---@param c integer
---@pre c == 40 or c == 41 or c == 91 or c == 93 or c == 123 or c == 125
---@post result == 0 or result == 40 or result == 91 or result == 123
---@post (result == 0) == (c == 40 or c == 91 or c == 123)
---@return integer
local function opener_of(c)
    if c == 41 then -- )
        return 40
    elseif c == 93 then -- ]
        return 91
    elseif c == 125 then -- }
        return 123
    end
    return 0
end

---@param s string
---@pre #s <= 10000
---@pre forall(function(k) return implies(1 <= k and k <= #s, s:byte(k) == 40 or s:byte(k) == 41 or s:byte(k) == 91 or s:byte(k) == 93 or s:byte(k) == 123 or s:byte(k) == 125) end)
---@post not result or #s % 2 == 0
---@return boolean
local function is_valid(s)
    ---@type integer[]
    local stack = {}
    ---@invariant #stack <= i - 1 and (i - 1 + #stack) % 2 == 0
    ---@invariant forall(function(k) return implies(1 <= k and k <= #stack, stack[k] == 40 or stack[k] == 91 or stack[k] == 123) end)
    for i = 1, #s do
        local c = s:byte(i)
        local want = opener_of(c)
        if want == 0 then
            stack[#stack + 1] = c
        elseif #stack == 0 or stack[#stack] ~= want then
            return false
        else
            stack[#stack] = nil
        end
    end
    return #stack == 0
end

---@clavius end

assert(is_valid '()')
assert(is_valid '()[]{}')
assert(not is_valid '(]')
assert(is_valid '([])')
assert(not is_valid '([)]')
assert(not is_valid '(')
