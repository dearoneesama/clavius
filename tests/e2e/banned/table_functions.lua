-- with: stdlib
-- The deprecated `table` functions are banned, as `#t`, `ipairs` and `pairs` do their work.
---@clavius begin
---@param t integer[]
---@mut t
local function f(t)
    local n = table.getn(t) --! E-banned-call
    table.foreachi(t, 1) --! E-banned-call
    table.foreach(t, 1) --! E-banned-call
    table.move(t, 1, 1, 2) --! E-banned-call
    local m = table.maxn(t)
end
---@clavius end
