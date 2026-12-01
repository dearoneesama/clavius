-- LeetCode 58. Length of Last Word (Easy)
---@clavius begin

-- s holds letters and spaces (byte 32), with at least one letter. Scanning from the end, skip the
-- trailing spaces, then count the letters up to the space before them or the start.
---@param s string
---@pre 1 <= #s and #s <= 10000
---@pre exists(function(k) return 1 <= k and k <= #s and s:byte(k) ~= 32 end)
---@post 1 <= result
---@post exists(function(e) return result <= e and e <= #s and s:byte(e) ~= 32 and (e == result or s:byte(e - result) == 32) and forall(function(k) return implies(e < k and k <= #s, s:byte(k) == 32) end) and forall(function(k) return implies(e - result < k and k <= e, s:byte(k) ~= 32) end) end)
---@return integer
local function length_of_last_word(s)
    local e = #s
    ---@invariant 1 <= e and e <= #s
    ---@invariant forall(function(k) return implies(e < k and k <= #s, s:byte(k) == 32) end)
    ---@invariant exists(function(k) return 1 <= k and k <= e and s:byte(k) ~= 32 end)
    ---@decrease e
    while s:byte(e) == 32 do
        e = e - 1
    end
    local i = e
    ---@invariant 1 <= i and i <= e and s:byte(e) ~= 32
    ---@invariant forall(function(k) return implies(i <= k and k <= e, s:byte(k) ~= 32) end)
    ---@decrease i
    while i > 1 and s:byte(i - 1) ~= 32 do
        i = i - 1
    end
    return e - i + 1
end

---@clavius end

assert(length_of_last_word 'Hello World' == 5)
assert(length_of_last_word '   fly me   to   the moon  ' == 4)
assert(length_of_last_word 'luffy is still joyboy' == 6)
assert(length_of_last_word 'a' == 1)
