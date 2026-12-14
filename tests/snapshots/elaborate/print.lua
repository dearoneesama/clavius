-- with: stdlib
-- How `print` lowers: its arguments, then the assumption that nothing replaced it. What it writes is
-- nothing that verified code reads.
---@clavius begin

---@param n integer
local function show(n)
    print(n + 1, 'n', true)
end

---@clavius end
