-- LeetCode 709. To Lower Case (Easy)
---@clavius begin

--[[@spec
-- the byte c with A-Z (65..90) moved to a-z (97..122)
---@param c Int
---@return Int
local function lower(c)
    if 65 <= c and c <= 90 then
        return c + 32
    end
    return c
end
]]

---@param s string
---@pre #s <= 100
---@post #result == #s
---@post forall(function(k) return implies(1 <= k and k <= #s, result:byte(k) == lower(s:byte(k))) end)
---@return string
local function to_lower_case(s)
    local out = ''
    ---@invariant #out == i - 1
    ---@invariant forall(function(k) return implies(1 <= k and k < i, out:byte(k) == lower(s:byte(k))) end)
    for i = 1, #s do
        local c = s:byte(i)
        if 65 <= c and c <= 90 then
            c = c + 32
        end
        out = out .. string.char(c)
    end
    return out
end

---@clavius end

assert(to_lower_case 'Hello' == 'hello')
assert(to_lower_case 'here' == 'here')
assert(to_lower_case 'LOVELY' == 'lovely')
assert(to_lower_case '' == '')
