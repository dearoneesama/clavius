-- with: stdlib
-- How the built-in functions on strings lower. `string.char` pushes its bytes onto the empty string, each
-- checked to be a byte. `tostring` on a string is that string. `string.format`, `tostring` on an
-- integer or boolean and `..` with an integer give a fresh string, arbitrary but for an exec string's
-- fact. Each relies on the library function that nothing replaced.
---@clavius begin

---@param n integer
---@return string
local function show(n)
    return string.char(n, 65) .. tostring('s') .. string.format('%d', n) .. tostring(true) .. ('#' .. n)
end

---@clavius end
