-- LeetCode 28. Find the Index of the First Occurrence in a String (Easy)
---@clavius begin

--[[@spec
-- needle occurs in haystack at index i
---@param haystack string
---@param needle string
---@param i Int
---@return boolean
local function occurs_at(haystack, needle, i)
    return 1 <= i and i + #needle - 1 <= #haystack and haystack:sub(i, i + #needle - 1) == needle
end
]]

-- Lua strings start at 1, so the index is 1-based, and -1 means none
---@param haystack string
---@param needle string
---@pre 1 <= #needle and #needle <= 10000 and #haystack <= 10000
---@post result == -1 or occurs_at(haystack, needle, result)
---@post forall(function(i) return implies(1 <= i and (result == -1 or i < result), not occurs_at(haystack, needle, i)) end)
---@return integer
local function str_str(haystack, needle)
    local n, m = #haystack, #needle
    ---@invariant forall(function(j) return implies(1 <= j and j < i, not occurs_at(haystack, needle, j)) end)
    for i = 1, n - m + 1 do
        if haystack:sub(i, i + m - 1) == needle then
            return i
        end
    end
    return -1
end

---@clavius end

assert(str_str('sadbutsad', 'sad') == 1)
assert(str_str('leetcode', 'leeto') == -1)
assert(str_str('hello', 'll') == 3)
assert(str_str('a', 'a') == 1)
